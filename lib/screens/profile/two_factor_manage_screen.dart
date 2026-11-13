import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';

class TwoFactorManageScreen extends StatefulWidget {
  const TwoFactorManageScreen({super.key});

  @override
  State<TwoFactorManageScreen> createState() => _TwoFactorManageScreenState();
}

class _TwoFactorManageScreenState extends State<TwoFactorManageScreen> {
  bool _isLoading = true;
  bool _twoFactorEnabled = false;
  int _remainingRecoveryCodes = 0;

  // Setup mode state (when 2FA is OFF)
  String? _secret;
  String? _qrUrl;
  List<String> _setupRecoveryCodes = [];
  final _verifyCodeController = TextEditingController();
  bool _isConfirming = false;
  String? _setupError;
  bool _copiedSecret = false;

  // Manage mode state (when 2FA is ON)
  List<String> _newlyGeneratedCodes = [];
  final _regenPasswordController = TextEditingController();
  final _disablePasswordController = TextEditingController();
  bool _isRegenerating = false;
  bool _isDisabling = false;
  String? _manageError;

  @override
  void initState() {
    super.initState();
    _fetchStatus();
  }

  @override
  void dispose() {
    _verifyCodeController.dispose();
    _regenPasswordController.dispose();
    _disablePasswordController.dispose();
    super.dispose();
  }

  String _formatSecret(String? secret) {
    if (secret == null) return '';
    final clean = secret.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    final chunks = <String>[];
    for (int i = 0; i < clean.length; i += 4) {
      chunks.add(clean.substring(i, (i + 4 <= clean.length) ? i + 4 : clean.length));
    }
    return chunks.join(' ');
  }

  Future<void> _fetchStatus() async {
    setState(() => _isLoading = true);
    try {
      final res = await ApiService.get('/profile/2fa');
      final data = res is Map<String, dynamic> ? res : <String, dynamic>{};
      if (mounted) {
        final enabled = data['enabled'] == true;
        setState(() {
          _twoFactorEnabled = enabled;
          _remainingRecoveryCodes = (data['remaining_recovery_codes'] as num?)?.toInt() ?? 0;
          _isLoading = false;
        });
        if (!enabled) {
          _startSetup();
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load 2FA status: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _startSetup() async {
    setState(() {
      _setupError = null;
      _verifyCodeController.clear();
      _copiedSecret = false;
    });

    try {
      final res = await ApiService.post('/profile/2fa/setup');
      final data = res is Map<String, dynamic> ? res : <String, dynamic>{};
      if (mounted) {
        setState(() {
          _secret = data['secret'] as String?;
          _qrUrl = data['qr_url'] as String?;
          final codes = data['recovery_codes'] as List<dynamic>?;
          _setupRecoveryCodes = codes?.map((c) => c.toString()).toList() ?? [];
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _setupError = e.toString();
        });
      }
    }
  }

  Future<void> _confirmSetup() async {
    final code = _verifyCodeController.text.trim();
    if (code.isEmpty) {
      setState(() => _setupError = context.tr('auth.error'));
      return;
    }

    setState(() {
      _isConfirming = true;
      _setupError = null;
    });

    try {
      await ApiService.post('/profile/2fa/confirm', body: {'code': code});
      if (!mounted) return;
      await Provider.of<AuthProvider>(context, listen: false).refreshUser();
      setState(() {
        _isConfirming = false;
        _twoFactorEnabled = true;
        _newlyGeneratedCodes = List.from(_setupRecoveryCodes);
        _remainingRecoveryCodes = _setupRecoveryCodes.length;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isConfirming = false;
          _setupError = e.toString();
        });
      }
    }
  }

  Future<void> _regenerateCodes() async {
    final password = _regenPasswordController.text.trim();
    if (password.isEmpty) {
      setState(() => _manageError = context.tr('auth.ph_current_pw'));
      return;
    }

    setState(() {
      _isRegenerating = true;
      _manageError = null;
    });

    try {
      final res = await ApiService.post('/profile/2fa/regenerate-codes', body: {'password': password});
      final data = res is Map<String, dynamic> ? res : <String, dynamic>{};
      final codes = data['recovery_codes'] as List<dynamic>?;
      if (mounted) {
        _regenPasswordController.clear();
        setState(() {
          _isRegenerating = false;
          _newlyGeneratedCodes = codes?.map((c) => c.toString()).toList() ?? [];
          _remainingRecoveryCodes = (data['remaining_recovery_codes'] as num?)?.toInt() ?? _newlyGeneratedCodes.length;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isRegenerating = false;
          _manageError = e.toString();
        });
      }
    }
  }

  Future<void> _disable2FA() async {
    final password = _disablePasswordController.text.trim();
    if (password.isEmpty) {
      setState(() => _manageError = context.tr('auth.ph_current_pw'));
      return;
    }

    setState(() {
      _isDisabling = true;
      _manageError = null;
    });

    try {
      await ApiService.post('/profile/2fa/disable', body: {'password': password});
      if (!mounted) return;
      await Provider.of<AuthProvider>(context, listen: false).refreshUser();
      _disablePasswordController.clear();
      setState(() {
        _isDisabling = false;
        _twoFactorEnabled = false;
        _newlyGeneratedCodes.clear();
      });
      _startSetup();
    } catch (e) {
      if (mounted) {
        setState(() {
          _isDisabling = false;
          _manageError = e.toString();
        });
      }
    }
  }

  void _copyAllCodes(List<String> codes) {
    if (codes.isEmpty) return;
    Clipboard.setData(ClipboardData(text: codes.join('\n')));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('common.copied'))),
    );
    Future.delayed(const Duration(seconds: 3), () {
    });
  }

  void _copySecretKey() {
    if (_secret == null) return;
    Clipboard.setData(ClipboardData(text: _secret!));
    setState(() => _copiedSecret = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('common.copied'))),
    );
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) setState(() => _copiedSecret = false);
    });
  }

  Widget _buildCard({
    required Widget child,
    required bool isDark,
    Border? border,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: padding,
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: border ??
            Border.all(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
        boxShadow: isDark
            ? []
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: child,
    );
  }

  // View when 2FA is OFF: Activate 2FA (matching two_factor_setup.php)
  Widget _buildSetupView(bool isDark, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_setupError != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF451A1A) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _setupError!,
                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),

        // Card 1: Step 1 - Scan QR or Copy Manual Setup Secret Key
        _buildCard(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('auth.2fa_step1_title'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),

              // QR Code in white square
              Center(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFCBD5E1)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: _qrUrl != null
                      ? Image.network(
                          _qrUrl!,
                          width: 200,
                          height: 200,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const SizedBox(
                            width: 200,
                            height: 200,
                            child: Center(child: Icon(Icons.qr_code_2, size: 80, color: Colors.grey)),
                          ),
                        )
                      : const SizedBox(
                          width: 200,
                          height: 200,
                          child: Center(child: CircularProgressIndicator()),
                        ),
                ),
              ),
              const SizedBox(height: 16),

              // Monospace Secret Key Container with Copy Button
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: SelectableText(
                            _formatSecret(_secret),
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                              color: theme.primaryColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                          ),
                          onPressed: _copySecretKey,
                          child: Text(context.tr('common.copy')),
                        ),
                      ],
                    ),
                    if (_copiedSecret) ...[
                      const SizedBox(height: 6),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          context.tr('common.copied'),
                          style: const TextStyle(fontSize: 12, color: Color(0xFF10B981), fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        // Card 2: Step 2 - Backup Recovery Codes
        if (_setupRecoveryCodes.isNotEmpty)
          _buildCard(
            isDark: isDark,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('auth.2fa_step2_title'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _copyAllCodes(_setupRecoveryCodes),
                      child: Text(
                        context.tr('common.copy'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 3.2,
                    ),
                    itemCount: _setupRecoveryCodes.length,
                    itemBuilder: (ctx, i) {
                      return Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          _setupRecoveryCodes[i],
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

        // Card 3: Step 3 - Enter 6-digit code
        _buildCard(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('auth.2fa_step3_title'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Center(
                child: SizedBox(
                  width: 220,
                  child: TextFormField(
                    controller: _verifyCodeController,
                    maxLength: 6,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 24, letterSpacing: 8, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      hintText: '000000',
                      counterText: '',
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    onChanged: (val) {
                      if (val.length == 6) {
                        _confirmSetup();
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                height: 46,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _isConfirming ? null : _confirmSetup,
                  child: _isConfirming
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : Text(
                          context.tr('common.activate'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // View when 2FA is ON: Manage 2FA (matching two_factor_manage.php)
  Widget _buildManageView(bool isDark, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_manageError != null)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            margin: const EdgeInsets.only(bottom: 18),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF451A1A) : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA)),
            ),
            child: Row(
              children: [
                const Icon(Icons.error_outline, color: Color(0xFFDC2626), size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _manageError!,
                    style: const TextStyle(color: Color(0xFFDC2626), fontSize: 13, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ),

        // Highlight Card: Newly Generated Backup Codes
        if (_newlyGeneratedCodes.isNotEmpty)
          _buildCard(
            isDark: isDark,
            border: Border.all(color: theme.primaryColor, width: 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        context.tr('auth.2fa_step2_title'),
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    TextButton(
                      onPressed: () => _copyAllCodes(_newlyGeneratedCodes),
                      child: Text(
                        context.tr('common.copy'),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                  ),
                  child: GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                      childAspectRatio: 3.2,
                    ),
                    itemCount: _newlyGeneratedCodes.length,
                    itemBuilder: (ctx, i) {
                      return Container(
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          _newlyGeneratedCodes[i],
                          style: const TextStyle(fontFamily: 'monospace', fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

        // Card 1: Status & Backup Codes
        _buildCard(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 2FA Active Banner
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF064E3B) : const Color(0xFFD1FAE5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF10B981)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline, color: Color(0xFF065F46), size: 18),
                    const SizedBox(width: 8),
                    Text(
                      context.tr('auth.2fa_status_active_banner'),
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Unused codes count
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: Text(
                  context.tr('auth.2fa_unused_codes_count').replaceFirst(':count', '$_remainingRecoveryCodes'),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 16),

              // Password to Regenerate Codes
              Text(
                context.tr('auth.lbl_current_pw'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _regenPasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: context.tr('auth.ph_current_pw'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 14),

              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _isRegenerating ? null : _regenerateCodes,
                  child: _isRegenerating
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(context.tr('auth.2fa_btn_regen_codes')),
                ),
              ),
            ],
          ),
        ),

        // Card 2: Disable 2FA
        _buildCard(
          isDark: isDark,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                context.tr('auth.2fa_disable_title'),
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Color(0xFFDC2626)),
              ),
              const SizedBox(height: 14),

              Text(
                context.tr('auth.lbl_current_pw'),
                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              TextFormField(
                controller: _disablePasswordController,
                obscureText: true,
                decoration: InputDecoration(
                  hintText: context.tr('auth.ph_current_pw'),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
              ),
              const SizedBox(height: 14),

              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: _isDisabling ? null : _disable2FA,
                  child: _isDisabling
                      ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : Text(context.tr('auth.2fa_disable_title')),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _twoFactorEnabled
              ? context.tr('common.2fa')
              : context.tr('auth.2fa_setup_heading'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              _twoFactorEnabled
                  ? context.tr('common.back')
                  : context.tr('common.cancel'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.primaryColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16.0),
                  child: _twoFactorEnabled
                      ? _buildManageView(isDark, theme)
                      : _buildSetupView(isDark, theme),
                ),
              ),
            ),
    );
  }
}
