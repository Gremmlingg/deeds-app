import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/storage_service.dart';
import '../../widgets/language_selector_sheet.dart';
import '../../widgets/legal_helper.dart';
import '../home/home_screen.dart';
import 'register_screen.dart';
import 'two_factor_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nicknameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _twoFactorCodeController = TextEditingController();

  bool _obscurePassword = true;
  bool _isSubmitting = false;
  String? _error;

  @override
  void dispose() {
    _nicknameController.dispose();
    _passwordController.dispose();
    _twoFactorCodeController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    final auth = Provider.of<AuthProvider>(context, listen: false);
    final nickname = _nicknameController.text.trim();
    final password = _passwordController.text;
    final twoFactorCode = _twoFactorCodeController.text.trim();

    final result = await auth.login(
      nickname,
      password,
      twoFactorCode: twoFactorCode.isNotEmpty ? twoFactorCode : null,
    );

    if (!mounted) return;

    setState(() => _isSubmitting = false);

    if (result.isSuccess) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } else if (result.isTwoFactorRequired && result.twoFactorToken != null) {
      // 2FA required and code was either missing or invalid
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TwoFactorScreen(
            twoFactorToken: result.twoFactorToken!,
            nickname: _nicknameController.text.trim(),
          ),
        ),
      );
    } else {
      setState(() {
        _error = result.errorMessage ?? context.tr('auth.error');
      });
    }
  }

  void _showServerSettings(BuildContext context) {
    final currentUrl = ApiConfig.baseUrl;
    final controller = TextEditingController(text: currentUrl);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.dns_outlined, color: Color(0xFF6366F1)),
            SizedBox(width: 8),
            Text('API Server Configuration', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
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
    final theme = Theme.of(context);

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
                  // Card: card card-auth matching PWA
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
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Card Header: <h1 class="card-title"><?= __('nav.login', 'Log In') ?></h1>
                            Text(
                              context.tr('nav.login'),
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 20),

                            // Error alert banner (matching PWA .alert.alert-error)
                            if (_error != null) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                margin: const EdgeInsets.only(bottom: 18),
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF450A0A) : const Color(0xFFFEE2E2),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFCA5A5),
                                  ),
                                ),
                                child: Text(
                                  _error!,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFFB91C1C),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],

                            // Field 1: Nickname (matching PWA form-group & form-label)
                            Text(
                              context.tr('auth.label_nickname'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.grey[200] : const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _nicknameController,
                              autofocus: true,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                hintText: context.tr('auth.label_nickname'),
                                hintStyle: TextStyle(fontSize: 13, color: isDark ? Colors.grey[500] : Colors.grey[400]),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.trim().isEmpty) {
                                  return context.tr('auth.label_nickname');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),

                            // Field 2: Password (matching PWA form-group & form-label)
                            Text(
                              context.tr('auth.label_password'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.grey[200] : const Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.next,
                              decoration: InputDecoration(
                                hintText: context.tr('auth.label_password'),
                                hintStyle: TextStyle(fontSize: 13, color: isDark ? Colors.grey[500] : Colors.grey[400]),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                                    size: 19,
                                  ),
                                  onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                                ),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                              ),
                              validator: (v) {
                                if (v == null || v.isEmpty) {
                                  return context.tr('auth.label_password');
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 18),

                            // Field 3: 2FA Code (Optional, matching PWA login.php label with inline optional span)
                            Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(
                                    text: context.tr('common.2fa'),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.grey[200] : const Color(0xFF1E293B),
                                    ),
                                  ),
                                  const TextSpan(text: ' '),
                                  TextSpan(
                                    text: context.tr('common.optional'),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.normal,
                                      color: isDark ? Colors.grey[400] : const Color(0xFF64748B),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 6),
                            TextFormField(
                              controller: _twoFactorCodeController,
                              textInputAction: TextInputAction.done,
                              keyboardType: TextInputType.text,
                              style: const TextStyle(letterSpacing: 0.5),
                              decoration: InputDecoration(
                                hintText: context.tr('auth.placeholder_2fa_code'),
                                hintStyle: TextStyle(fontSize: 13, letterSpacing: 0, color: isDark ? Colors.grey[500] : Colors.grey[400]),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                  ),
                                ),
                              ),
                              onFieldSubmitted: (_) => _submit(),
                            ),
                            const SizedBox(height: 22),

                            // Submit Button: btn btn-primary btn-block
                            SizedBox(
                              height: 46,
                              child: FilledButton(
                                onPressed: _isSubmitting ? null : _submit,
                                style: FilledButton.styleFrom(
                                  backgroundColor: theme.primaryColor,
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
                                        context.tr('nav.login'),
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 24),

                            // Bottom Link inside Auth Card: No account? Join (matching PWA login.php)
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  context.tr('auth.no_account_yet'),
                                  style: TextStyle(
                                    fontSize: 14,
                                    color: isDark ? Colors.grey[400] : const Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                InkWell(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(builder: (_) => const RegisterScreen()),
                                    );
                                  },
                                  child: Text(
                                    context.tr('nav.register'),
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                                      decoration: TextDecoration.underline,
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
                  ),
                  const SizedBox(height: 20),

                  // Footer Legal Links: Terms of Use • Privacy Policy • Imprint
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      InkWell(
                        onTap: () => LegalHelper.openLegalPage(
                          context,
                          context.tr('legal.terms_title'),
                          '/legal/terms',
                        ),
                        child: Text(
                          context.tr('legal.terms_title'),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0),
                        child: Text(
                          '•',
                          style: TextStyle(color: isDark ? Colors.grey[600] : Colors.grey[400]),
                        ),
                      ),
                      InkWell(
                        onTap: () => LegalHelper.openLegalPage(
                          context,
                          context.tr('legal.privacy_title'),
                          '/legal/privacy',
                        ),
                        child: Text(
                          context.tr('legal.privacy_title'),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6.0),
                        child: Text(
                          '•',
                          style: TextStyle(color: isDark ? Colors.grey[600] : Colors.grey[400]),
                        ),
                      ),
                      InkWell(
                        onTap: () => LegalHelper.openLegalPage(
                          context,
                          context.tr('legal.imprint_title'),
                          '/legal/imprint',
                        ),
                        child: Text(
                          context.tr('legal.imprint_title'),
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '© 2026 deeds',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11,
                      color: isDark ? Colors.grey[600] : Colors.grey[400],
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
}
