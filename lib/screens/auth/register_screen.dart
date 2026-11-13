import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/api_service.dart';
import '../../services/captcha_service.dart';
import '../../services/storage_service.dart';
import '../../widgets/language_selector_sheet.dart';
import '../../widgets/legal_helper.dart';
import '../home/home_screen.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nicknameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  final _captchaController = TextEditingController();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreeTerms = false;
  bool _isSubmitting = false;
  String? _error;

  // CAPTCHA State
  CaptchaChallenge? _captchaChallenge;
  bool _isLoadingCaptcha = true;

  // Real-time Nickname Availability State
  Timer? _nicknameDebounceTimer;
  bool _isCheckingNickname = false;
  bool? _isNicknameAvailable;
  String? _nicknameMessage;

  // Real-time Password Validation State
  static const List<String> _commonPasswords = [
    'password', 'password1', 'password12', 'password123', '12345678', '123456789',
    '1234567890', 'qwertyui', 'qwertyuiop', 'admin123', 'admin1234', 'administrator',
    'welcome1', 'welcome123', 'letmein1', 'iloveyou', 'sunshine', 'princess',
    'football', 'monkey12', 'pass1234', 'secret123'
  ];

  @override
  void initState() {
    super.initState();
    _loadCaptcha();
    _nicknameController.addListener(_onNicknameChanged);
    _passwordController.addListener(() => setState(() {}));
    _confirmPasswordController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _nicknameDebounceTimer?.cancel();
    _nicknameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _captchaController.dispose();
    super.dispose();
  }

  Future<void> _loadCaptcha() async {
    setState(() {
      _isLoadingCaptcha = true;
      _captchaController.clear();
    });
    try {
      final challenge = await CaptchaService.fetchCaptcha();
      if (!mounted) return;
      setState(() {
        _captchaChallenge = challenge;
        _isLoadingCaptcha = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoadingCaptcha = false;
      });
    }
  }

  void _onNicknameChanged() {
    final val = _nicknameController.text.trim();
    _nicknameDebounceTimer?.cancel();

    if (val.length < 3) {
      if (_isNicknameAvailable != null || _isCheckingNickname) {
        setState(() {
          _isNicknameAvailable = null;
          _isCheckingNickname = false;
          _nicknameMessage = null;
        });
      }
      return;
    }

    setState(() {
      _isCheckingNickname = true;
    });

    _nicknameDebounceTimer = Timer(const Duration(milliseconds: 350), () async {
      try {
        final res = await ApiService.get('auth/check-nickname', query: {'nickname': val});
        if (!mounted || _nicknameController.text.trim() != val) return;
        final data = res is Map<String, dynamic> ? (res['data'] ?? res) : null;
        final available = data is Map ? (data['available'] == true) : false;
        final msg = data is Map ? data['message']?.toString() : null;

        setState(() {
          _isCheckingNickname = false;
          _isNicknameAvailable = available;
          _nicknameMessage = msg;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _isCheckingNickname = false;
        });
      }
    });
  }

  String? _validatePassword(String pw, String nickname) {
    if (pw.isEmpty) return null;
    if (pw.length < 8) {
      return context.tr('auth.val_pass_min');
    }
    if (pw.length > 128) {
      return context.tr('auth.val_pass_max');
    }
    if (nickname.length >= 3 && pw.toLowerCase().contains(nickname.toLowerCase())) {
      return context.tr('auth.val_pass_contains_nick');
    }
    if (_commonPasswords.contains(pw.toLowerCase())) {
      return context.tr('auth.val_pass_common');
    }
    return null;
  }

  Future<void> _submit() async {
    final nickname = _nicknameController.text.trim();
    final password = _passwordController.text;
    final confirmPassword = _confirmPasswordController.text;
    final captcha = _captchaController.text.trim();

    // 1. Nickname check
    if (nickname.isEmpty) {
      setState(() => _error = context.tr('auth.label_nickname'));
      return;
    }
    if (nickname.length < 3) {
      setState(() => _error = context.tr('auth.val_nick_min'));
      return;
    }
    if (_isNicknameAvailable == false) {
      setState(() => _error = _nicknameMessage ?? context.tr('auth.nickname_taken', {'name': nickname}));
      return;
    }

    // 2. Password check
    final passErr = _validatePassword(password, nickname);
    if (passErr != null) {
      setState(() => _error = passErr);
      return;
    }
    if (password != confirmPassword) {
      setState(() => _error = context.tr('auth.passwords_no_match'));
      return;
    }

    // 3. CAPTCHA check
    if (captcha.isEmpty) {
      setState(() => _error = context.tr('auth.placeholder_captcha_code'));
      return;
    }

    // 4. Terms agreement check
    if (!_agreeTerms) {
      setState(() => _error = context.tr('auth.terms_required'));
      return;
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);

    try {
      final result = await auth.register(
        nickname: nickname,
        password: password,
        captchaToken: _captchaChallenge?.token ?? '',
        captchaCode: captcha,
      );

      if (!mounted) return;

      if (result.isSuccess && auth.isAuthenticated) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
        );
      } else {
        setState(() {
          _error = result.errorMessage ?? 'Registration failed.';
          _isSubmitting = false;
        });
        _loadCaptcha();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _isSubmitting = false;
      });
      _loadCaptcha();
    }
  }

  void _showServerSettings(BuildContext context) {
    final controller = TextEditingController(text: ApiConfig.baseUrl);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.dns, size: 20),
            SizedBox(width: 8),
            Text('Backend Server Settings', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Choose backend server or enter custom IP address for local testing:',
                style: TextStyle(fontSize: 12.5, color: Colors.grey),
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.cloud_done_outlined, color: Colors.green),
                title: const Text('deeds.at (Production)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text(ApiConfig.defaultProductionUrl, style: TextStyle(fontSize: 11)),
                onTap: () => controller.text = ApiConfig.defaultProductionUrl,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.wifi, color: Colors.indigo),
                title: const Text('Local Dev LAN (WiFi)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text(ApiConfig.defaultLocalLanUrl, style: TextStyle(fontSize: 11)),
                onTap: () => controller.text = ApiConfig.defaultLocalLanUrl,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: const Icon(Icons.phone_android, color: Colors.orange),
                title: const Text('Android Emulator (10.0.2.2)', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                subtitle: const Text(ApiConfig.defaultEmulatorUrl, style: TextStyle(fontSize: 11)),
                onTap: () => controller.text = ApiConfig.defaultEmulatorUrl,
              ),
              const Divider(height: 20),
              TextField(
                controller: controller,
                decoration: const InputDecoration(
                  labelText: 'API Base URL',
                  hintText: 'https://deeds.at/api',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
                style: const TextStyle(fontSize: 12.5),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            onPressed: () async {
              final newUrl = controller.text.trim();
              if (newUrl.isNotEmpty) {
                final messenger = ScaffoldMessenger.of(context);
                ApiConfig.baseUrl = newUrl;
                await StorageService.saveApiBaseUrl(ApiConfig.baseUrl);
                if (ctx.mounted) Navigator.pop(ctx);
                messenger.showSnackBar(
                  SnackBar(content: Text('Server set to: ${ApiConfig.baseUrl}')),
                );
              }
            },
            child: const Text('Save & Reconnect'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final isGerman = Localizations.localeOf(context).languageCode == 'de';

    final pw = _passwordController.text;
    final confirmPw = _confirmPasswordController.text;
    final nick = _nicknameController.text.trim();
    final passErr = _validatePassword(pw, nick);
    final isPwValid = pw.isNotEmpty && passErr == null;
    final isConfirmValid = confirmPw.isNotEmpty && confirmPw == pw && isPwValid;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0B1120) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.asset(
                'assets/icon.png',
                width: 24,
                height: 24,
                fit: BoxFit.contain,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              'deeds',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ],
        ),
        elevation: 0,
        centerTitle: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.dns_outlined),
            tooltip: 'Configure Backend Server',
            onPressed: () => _showServerSettings(context),
          ),
          IconButton(
            icon: const Icon(Icons.language),
            tooltip: context.tr('nav.change_lang'),
            onPressed: () => LanguageSelectorSheet.show(context),
          ),
          IconButton(
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            tooltip: context.tr('nav.toggle_theme'),
            onPressed: () => themeProvider.toggleTheme(),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 24.0),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Card: card card-auth matching PWA join.php
                  Card(
                    elevation: 1.5,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                      ),
                    ),
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 28.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Card Title: <h1 class="card-title"><?= __('auth.register_heading', 'Create Account') ?></h1>
                          Text(
                            context.tr('auth.register_heading'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 20),

                          // Error Banner: <div class="alert alert-error">
                          if (_error != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: isDark ? const Color(0xFF451A1A) : const Color(0xFFFEF2F2),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFCA5A5),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text('⚠', style: TextStyle(color: Color(0xFFDC2626), fontSize: 16)),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _error!,
                                      style: TextStyle(
                                        color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],

                          // Nickname Field
                          Text(
                            context.tr('auth.label_nickname'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.grey[200] : const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _nicknameController,
                            maxLength: 20,
                            autofocus: true,
                            decoration: InputDecoration(
                              counterText: '',
                              hintText: context.tr('auth.label_nickname'),
                              prefixIcon: const Icon(Icons.person_outline, size: 20),
                              suffixIcon: _buildNicknameStatusIcon(isDark),
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(
                                  color: _getNicknameBorderColor(isDark),
                                  width: _isNicknameAvailable != null ? 1.5 : 1.0,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: BorderSide(
                                  color: _getNicknameBorderColor(isDark, isFocused: true),
                                  width: 2.0,
                                ),
                              ),
                            ),
                          ),
                          if (_nicknameMessage != null && _isNicknameAvailable == false) ...[
                            const SizedBox(height: 4),
                            Text(
                              _nicknameMessage!,
                              style: const TextStyle(fontSize: 11.5, color: Color(0xFFEF4444)),
                            ),
                          ],
                          const SizedBox(height: 16),

                          // Password & Confirm Field
                          Text(
                            context.tr('auth.label_password_confirm'),
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.grey[200] : const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 6),
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final isNarrow = constraints.maxWidth < 360;
                              final passField = TextField(
                                controller: _passwordController,
                                obscureText: _obscurePassword,
                                maxLength: 128,
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: context.tr('auth.label_password'),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                                  suffixIcon: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (pw.isNotEmpty)
                                        Icon(
                                          isPwValid ? Icons.check_circle : Icons.cancel,
                                          size: 16,
                                          color: isPwValid ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                        ),
                                      IconButton(
                                        icon: Icon(
                                          _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                          size: 18,
                                        ),
                                        onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                      ),
                                    ],
                                  ),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: pw.isEmpty
                                          ? (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1))
                                          : (isPwValid ? const Color(0xFF10B981) : const Color(0xFFEF4444)),
                                      width: pw.isEmpty ? 1.0 : 1.5,
                                    ),
                                  ),
                                ),
                              );

                              final confirmField = TextField(
                                controller: _confirmPasswordController,
                                obscureText: _obscureConfirmPassword,
                                maxLength: 128,
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: context.tr('auth.label_confirm_password'),
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
                                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                                  suffixIcon: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (confirmPw.isNotEmpty)
                                        Icon(
                                          isConfirmValid ? Icons.check_circle : Icons.cancel,
                                          size: 16,
                                          color: isConfirmValid ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                                        ),
                                      IconButton(
                                        icon: Icon(
                                          _obscureConfirmPassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                          size: 18,
                                        ),
                                        onPressed: () => setState(() => _obscureConfirmPassword = !_obscureConfirmPassword),
                                      ),
                                    ],
                                  ),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(10),
                                    borderSide: BorderSide(
                                      color: confirmPw.isEmpty
                                          ? (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1))
                                          : (isConfirmValid ? const Color(0xFF10B981) : const Color(0xFFEF4444)),
                                      width: confirmPw.isEmpty ? 1.0 : 1.5,
                                    ),
                                  ),
                                ),
                              );

                              if (isNarrow) {
                                return Column(
                                  children: [
                                    passField,
                                    const SizedBox(height: 10),
                                    confirmField,
                                  ],
                                );
                              }

                              return Row(
                                children: [
                                  Expanded(child: passField),
                                  const SizedBox(width: 8),
                                  Expanded(child: confirmField),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 16),

                          // Bot Defense CAPTCHA Container (matching join.php lines 167-187)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text('🛡️', style: TextStyle(fontSize: 14)),
                                        const SizedBox(width: 6),
                                        Text(
                                          context.tr('auth.label_captcha'),
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                            color: isDark ? Colors.grey[200] : const Color(0xFF1E293B),
                                          ),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      context.tr('auth.captcha_case_insensitive'),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: isDark ? Colors.grey[400] : const Color(0xFF64748B),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                LayoutBuilder(
                                  builder: (context, captchaConstraints) {
                                    final isNarrow = captchaConstraints.maxWidth < 330;
                                    if (isNarrow) {
                                      return Column(
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(child: _buildCaptchaSvgBox(isDark)),
                                              const SizedBox(width: 8),
                                              _buildCaptchaRefreshButton(isDark),
                                            ],
                                          ),
                                          const SizedBox(height: 8),
                                          _buildCaptchaInputField(isDark),
                                        ],
                                      );
                                    }
                                    return Row(
                                      children: [
                                        SizedBox(
                                          width: 152,
                                          child: _buildCaptchaSvgBox(isDark),
                                        ),
                                        const SizedBox(width: 6),
                                        _buildCaptchaRefreshButton(isDark),
                                        const SizedBox(width: 8),
                                        Expanded(child: _buildCaptchaInputField(isDark)),
                                      ],
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Legal Agreement Checkbox (matching join.php lines 189-195)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Checkbox(
                                value: _agreeTerms,
                                onChanged: (v) => setState(() => _agreeTerms = v ?? false),
                              ),
                              Expanded(
                                child: Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(
                                      isGerman ? 'Ich stimme den ' : 'I agree to the ',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: isDark ? Colors.grey[300] : const Color(0xFF1E293B),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => LegalHelper.openLegalPage(
                                        context,
                                        context.tr('legal.terms_title'),
                                        '/legal/terms',
                                      ),
                                      child: Text(
                                        context.tr('legal.terms_title'),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          decoration: TextDecoration.underline,
                                          color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                                          decorationColor: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      isGerman ? ' und der ' : ' and ',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: isDark ? Colors.grey[300] : const Color(0xFF1E293B),
                                      ),
                                    ),
                                    GestureDetector(
                                      onTap: () => LegalHelper.openLegalPage(
                                        context,
                                        context.tr('legal.privacy_title'),
                                        '/legal/privacy',
                                      ),
                                      child: Text(
                                        context.tr('legal.privacy_title'),
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.bold,
                                          decoration: TextDecoration.underline,
                                          color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                                          decorationColor: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                                        ),
                                      ),
                                    ),
                                    Text(
                                      isGerman ? ' zu.' : '.',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        color: isDark ? Colors.grey[300] : const Color(0xFF1E293B),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          // Submit Button: Join (matching join.php line 198)
                          ElevatedButton(
                            onPressed: _isSubmitting ? null : _submit,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            child: _isSubmitting
                                ? const SizedBox(
                                    height: 20,
                                    width: 20,
                                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                  )
                                : Text(
                                    context.tr('nav.register'),
                                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                                  ),
                          ),
                          const SizedBox(height: 18),

                          // Already have an account? Log In Link
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                context.tr('auth.already_have_account'),
                                style: TextStyle(
                                  fontSize: 13,
                                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                                ),
                              ),
                              const SizedBox(width: 6),
                              GestureDetector(
                                onTap: () {
                                  if (Navigator.canPop(context)) {
                                    Navigator.pop(context);
                                  } else {
                                    Navigator.pushReplacement(
                                      context,
                                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                                    );
                                  }
                                },
                                child: Text(
                                  context.tr('nav.login'),
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    decoration: TextDecoration.underline,
                                    color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                                    decorationColor: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget? _buildNicknameStatusIcon(bool isDark) {
    if (_isCheckingNickname) {
      return const Padding(
        padding: EdgeInsets.all(12.0),
        child: SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    if (_isNicknameAvailable == true) {
      return const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 20);
    }
    if (_isNicknameAvailable == false) {
      return const Icon(Icons.cancel, color: Color(0xFFEF4444), size: 20);
    }
    return null;
  }

  Color _getNicknameBorderColor(bool isDark, {bool isFocused = false}) {
    if (_isNicknameAvailable == true) {
      return const Color(0xFF10B981);
    }
    if (_isNicknameAvailable == false) {
      return const Color(0xFFEF4444);
    }
    if (isFocused) {
      return Theme.of(context).primaryColor;
    }
    return isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
  }

  Widget _buildCaptchaSvgBox(bool isDark) {
    return Container(
      height: 48,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
        ),
      ),
      child: _isLoadingCaptcha
          ? const Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : (_captchaChallenge != null && _captchaChallenge!.svg.isNotEmpty)
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SvgPicture.string(
                    _captchaChallenge!.svg,
                    fit: BoxFit.contain,
                  ),
                )
              : Center(
                  child: TextButton(
                    onPressed: _loadCaptcha,
                    child: Text(
                      context.tr('auth.captcha_tap_to_load'),
                      style: const TextStyle(fontSize: 11),
                    ),
                  ),
                ),
    );
  }

  Widget _buildCaptchaRefreshButton(bool isDark) {
    return SizedBox(
      height: 48,
      width: 48,
      child: IconButton(
        icon: const Icon(Icons.refresh, size: 21),
        tooltip: context.tr('auth.captcha_refresh'),
        onPressed: _isLoadingCaptcha ? null : _loadCaptcha,
        style: IconButton.styleFrom(
          backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCaptchaInputField(bool isDark) {
    return SizedBox(
      height: 48,
      child: TextField(
        controller: _captchaController,
        textCapitalization: TextCapitalization.characters,
        textAlign: TextAlign.center,
        maxLength: 6,
        style: const TextStyle(
          fontFamily: 'monospace',
          fontSize: 14.5,
          fontWeight: FontWeight.bold,
          letterSpacing: 2.0,
        ),
        decoration: InputDecoration(
          counterText: '',
          hintText: context.tr('auth.placeholder_captcha_code'),
          hintStyle: TextStyle(
            fontSize: 11.5,
            letterSpacing: 0.5,
            color: isDark ? Colors.grey[500] : Colors.grey[400],
          ),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: Theme.of(context).primaryColor,
              width: 2.0,
            ),
          ),
        ),
      ),
    );
  }

}
