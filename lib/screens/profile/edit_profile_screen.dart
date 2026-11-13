import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/country.dart';
import '../../models/user.dart';
import '../../providers/auth_provider.dart';
import '../../providers/locale_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/api_service.dart';
import '../../services/profile_service.dart';
import '../../widgets/language_selector_sheet.dart';
import '../../widgets/legal_helper.dart';
import '../auth/login_screen.dart';
import 'two_factor_manage_screen.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _pwFormKey = GlobalKey<FormState>();
  final _picker = ImagePicker();

  late final TextEditingController _nicknameController;
  late final TextEditingController _postcodeController;
  final _currentPwController = TextEditingController();
  final _newPwController = TextEditingController();
  final _confirmPwController = TextEditingController();

  String? _selectedCountryCode;
  String _selectedTheme = 'light';
  bool _isSavingProfile = false;
  bool _isSavingPassword = false;
  bool _isUploadingPhoto = false;
  bool _isExporting = false;
  int? _remainingRecoveryCodes;
  bool _twoFactorEnabled = false;

  // Real-time Nickname Availability State (matching PWA edit_profile.php)
  Timer? _nicknameDebounceTimer;
  bool _isCheckingNickname = false;
  bool? _isNicknameAvailable;
  String? _nicknameMessage;

  // Dynamic Country Options (loaded from /api/countries with deeds.at Austria priority)
  List<CountryOption> _countryOptions = CountryOption.all;

  @override
  void initState() {
    super.initState();
    final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
    _nicknameController = TextEditingController(text: user?.nickname ?? '');
    final matched = CountryOption.find(user?.country);
    _selectedCountryCode = matched?.code;
    _postcodeController = TextEditingController(text: user?.postcode ?? '');
    _twoFactorEnabled = user?.twoFactorEnabled ?? false;
    _selectedTheme = user?.theme ?? 'light';
    _fetch2FAStatus();
    _loadCountryOptions();
    _nicknameController.addListener(_onNicknameChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_nicknameController.text.trim().length >= 3) {
        _checkNicknameAvailability();
      }
    });
  }

  @override
  void dispose() {
    _nicknameDebounceTimer?.cancel();
    _nicknameController.removeListener(_onNicknameChanged);
    _nicknameController.dispose();
    _postcodeController.dispose();
    _currentPwController.dispose();
    _newPwController.dispose();
    _confirmPwController.dispose();
    super.dispose();
  }

  Future<void> _fetch2FAStatus() async {
    try {
      final res = await ApiService.get('/profile/2fa');
      if (res is Map<String, dynamic> && mounted) {
        setState(() {
          _twoFactorEnabled = res['enabled'] == true;
          _remainingRecoveryCodes = res['remaining_recovery_codes'] is int
              ? res['remaining_recovery_codes'] as int
              : null;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadCountryOptions() async {
    final list = await ProfileService.fetchCountries();
    if (mounted) {
      setState(() {
        _countryOptions = list;
        final user = Provider.of<AuthProvider>(context, listen: false).currentUser;
        if (user?.country != null && user!.country.isNotEmpty) {
          final matched = CountryOption.find(user.country);
          if (matched != null && !_countryOptions.any((c) => c.code == matched.code)) {
            _countryOptions = [matched, ..._countryOptions];
          }
        }
      });
    }
  }

  Future<void> _pickAndUploadPhoto(ImageSource source) async {
    try {
      final picked = await _picker.pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
      if (picked == null) return;

      setState(() => _isUploadingPhoto = true);
      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      await Provider.of<AuthProvider>(context, listen: false)
          .updateProfilePhoto(bytes, picked.name);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile photo updated successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update photo: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  Future<void> _deletePhoto() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('profile.lbl_remove_photo')),
        content: Text('${context.tr('profile.lbl_remove_photo')}?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              context.tr('dashboard.btn_remove'),
              style: const TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _isUploadingPhoto = true);
      try {
        await Provider.of<AuthProvider>(context, listen: false).deleteProfilePhoto();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(context.tr('profile.lbl_remove_photo'))),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to remove photo: $e'), backgroundColor: Colors.red),
          );
        }
      } finally {
        if (mounted) setState(() => _isUploadingPhoto = false);
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    if (_isNicknameAvailable == false) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_nicknameMessage ?? context.tr('auth.nickname_taken', {'name': _nicknameController.text.trim()})),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isSavingProfile = true);
    try {
      final locProvider = Provider.of<LocaleProvider>(context, listen: false);
      final currentLang = locProvider.languageCode;
      await Provider.of<AuthProvider>(context, listen: false).updateProfile(
        nickname: _nicknameController.text.trim(),
        country: _selectedCountryCode ?? '',
        postcode: _postcodeController.text.trim(),
        theme: _selectedTheme,
        language: currentLang,
      );

      if (mounted) {
        final isDe = Localizations.localeOf(context).languageCode == 'de';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(isDe ? 'Profil erfolgreich aktualisiert.' : 'Profile updated successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save profile: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingProfile = false);
    }
  }

  Future<void> _changePassword() async {
    if (!_pwFormKey.currentState!.validate()) return;

    setState(() => _isSavingPassword = true);
    try {
      await ProfileService.changePassword(
        currentPassword: _currentPwController.text,
        newPassword: _newPwController.text,
      );
      _currentPwController.clear();
      _newPwController.clear();
      _confirmPwController.clear();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('common.save'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSavingPassword = false);
    }
  }

  Future<void> _exportAllUploads() async {
    setState(() => _isExporting = true);
    try {
      final savedPath = await ProfileService.exportAllUploads();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export saved to $savedPath')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  void _showPhotoOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr('profile.lbl_photo'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text(context.tr('upload.btn_choose_files')),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: Text(context.tr('upload.btn_camera')),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndUploadPhoto(ImageSource.camera);
                },
              ),
              if (Provider.of<AuthProvider>(context, listen: false).currentUser?.avatarUrl != null)
                ListTile(
                  leading: const Icon(Icons.delete, color: Colors.redAccent),
                  title: Text(
                    context.tr('profile.lbl_remove_photo'),
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _deletePhoto();
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showDeleteAccountConfirmation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        title: Text(
          context.tr('profile.danger_heading'),
          style: const TextStyle(
            color: Color(0xFFDC2626),
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          context.tr('profile.danger_sub'),
          style: const TextStyle(fontSize: 14, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              context.tr('common.delete'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        final success = await auth.deleteAccount();
        if (!mounted) return;
        if (success) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const LoginScreen()),
            (route) => false,
          );
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                context.tr('profile.account_deleted_feedback'),
              ),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('${context.tr('common.error')}: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Widget _buildCard({
    required Widget child,
    required bool isDark,
    EdgeInsetsGeometry padding = const EdgeInsets.all(20),
    Border? border,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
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

  Widget _buildSubSectionBox({
    required Widget child,
    required bool isDark,
  }) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: child,
    );
  }

  Widget _buildFieldLabel(String label, {bool isDark = false, String? optionalTag}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6.0),
      child: Row(
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
            ),
          ),
          if (optionalTag != null) ...[
            const SizedBox(width: 6),
            Text(
              optionalTag,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLetterAvatar(User user, bool isDark, ThemeData theme) {
    final initial = user.nickname.isNotEmpty ? user.nickname[0].toUpperCase() : 'U';
    return Center(
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 28,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white : theme.primaryColor,
        ),
      ),
    );
  }

  Widget _buildThemeChoices(bool isDark, ThemeData theme) {
    return Row(
      children: [
        Expanded(
          child: _buildThemeCard(
            title: context.tr('header.theme_light'),
            value: 'light',
            isSelected: _selectedTheme == 'light',
            isDark: isDark,
            theme: theme,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildThemeCard(
            title: context.tr('header.theme_dark'),
            value: 'dark',
            isSelected: _selectedTheme == 'dark',
            isDark: isDark,
            theme: theme,
          ),
        ),
      ],
    );
  }

  Widget _buildThemeCard({
    required String title,
    required String value,
    required bool isSelected,
    required bool isDark,
    required ThemeData theme,
  }) {
    return InkWell(
      onTap: () {
        setState(() => _selectedTheme = value);
        Provider.of<ThemeProvider>(context, listen: false).setTheme(
          value == 'dark' ? ThemeMode.dark : ThemeMode.light,
        );
      },
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? (isDark ? const Color(0xFF1E3A8A).withValues(alpha: 0.25) : theme.primaryColor.withValues(alpha: 0.08))
              : (isDark ? const Color(0xFF1E293B) : Colors.white),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? theme.primaryColor : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: TextStyle(
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                color: isSelected
                    ? (isDark ? const Color(0xFF93C5FD) : theme.primaryColor)
                    : (isDark ? Colors.white : Colors.black87),
              ),
            ),
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? theme.primaryColor : (isDark ? Colors.grey[500] : Colors.grey[400]),
              size: 20,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLanguageChoiceBox(bool isDark, ThemeData theme) {
    return Consumer<LocaleProvider>(
      builder: (ctx, locProvider, _) {
        final current = locProvider.currentLanguage;
        return InkWell(
          onTap: () => LanguageSelectorSheet.show(context),
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              children: [
                Text(current.flag, style: const TextStyle(fontSize: 22)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${current.name} (${current.label})',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(Icons.keyboard_arrow_down, color: isDark ? Colors.grey[400] : Colors.grey[600]),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildSafetyBanner(bool isDark, ThemeData theme) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
          style: BorderStyle.solid,
        ),
      ),
      child: RichText(
        text: TextSpan(
          style: TextStyle(
            fontSize: 13,
            color: isDark ? Colors.grey[400] : Colors.grey[700],
            height: 1.4,
          ),
          children: [
            TextSpan(text: '${context.tr('messages.safety_warning')} '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: InkWell(
                onTap: () => LegalHelper.showTerms(context),
                child: Text(
                  '${context.tr('legal.terms_title')} →',
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                    decorationColor: isDark ? const Color(0xFF818CF8) : const Color(0xFF4F46E5),
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfileCard(User user, bool isDark, ThemeData theme) {
    return _buildCard(
      isDark: isDark,
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Card Header
            Text(
              context.tr('nav.profile'),
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              context.tr('profile.info_sub'),
              style: TextStyle(
                fontSize: 13,
                color: isDark ? Colors.grey[400] : Colors.grey[600],
              ),
            ),
            const SizedBox(height: 16),
            const Divider(height: 1),
            const SizedBox(height: 16),

            // Profile Photo Section
            Row(
              children: [
                Stack(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isDark ? const Color(0xFF334155) : theme.primaryColor.withValues(alpha: 0.15),
                        border: Border.all(
                          color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1),
                          width: 2,
                        ),
                      ),
                      child: ClipOval(
                        child: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                            ? Image.network(
                                user.avatarUrl!,
                                width: 72,
                                height: 72,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => _buildLetterAvatar(user, isDark, theme),
                              )
                            : _buildLetterAvatar(user, isDark, theme),
                      ),
                    ),
                    if (_isUploadingPhoto)
                      Positioned.fill(
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black45,
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: _isUploadingPhoto ? null : _showPhotoOptions,
                        child: Text(context.tr('profile.btn_choose_photo')),
                      ),
                      if (user.avatarUrl != null && user.avatarUrl!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        InkWell(
                          onTap: _isUploadingPhoto ? null : _deletePhoto,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.delete_outline, size: 16, color: Colors.red),
                                const SizedBox(width: 4),
                                Text(
                                  context.tr('profile.lbl_remove_photo'),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.red,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Nickname (with real-time availability check matching PWA edit_profile.php)
            _buildFieldLabel(context.tr('auth.label_nickname'), isDark: isDark),
            TextFormField(
              controller: _nicknameController,
              maxLength: 20,
              decoration: InputDecoration(
                hintText: context.tr('auth.label_nickname'),
                counterText: '',
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                suffixIcon: _buildNicknameStatusIcon(isDark),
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
              validator: (v) {
                final nick = v?.trim() ?? '';
                if (nick.isEmpty) {
                  return context.tr('auth.label_nickname');
                }
                if (nick.length < 3) {
                  return context.tr('auth.val_nick_min');
                }
                if (_isNicknameAvailable == false) {
                  return _nicknameMessage ?? context.tr('auth.nickname_taken', {'name': nick});
                }
                return null;
              },
            ),
            if (_nicknameMessage != null && _isNicknameAvailable == false) ...[
              const SizedBox(height: 4),
              Text(
                _nicknameMessage!,
                style: const TextStyle(fontSize: 11.5, color: Color(0xFFEF4444)),
              ),
            ],

            // Location Sub-section
            _buildSubSectionBox(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildFieldLabel(
                    context.tr('profile.location_title'),
                    isDark: isDark,
                    optionalTag: context.tr('common.optional'),
                  ),
                  const SizedBox(height: 10),
                  _buildFieldLabel(context.tr('profile.lbl_country'), isDark: isDark),
                  DropdownButtonFormField<String?>(
                    key: ValueKey('country_${_selectedCountryCode}_${_countryOptions.length}'),
                    initialValue: (_selectedCountryCode != null && _countryOptions.any((c) => c.code == _selectedCountryCode)) ? _selectedCountryCode : null,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    ),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text('— ${context.tr('common.select')} —'),
                      ),
                      ..._countryOptions.map((c) => DropdownMenuItem<String?>(
                        value: c.code,
                        child: Text('${c.flag}  ${c.localizedName(context)}'),
                      )),
                    ],
                    onChanged: (val) {
                      setState(() {
                        _selectedCountryCode = val;
                      });
                    },
                  ),
                  const SizedBox(height: 14),
                  _buildFieldLabel(context.tr('profile.lbl_postcode'), isDark: isDark),
                  TextFormField(
                    controller: _postcodeController,
                    maxLength: 10,
                    inputFormatters: [
                      LengthLimitingTextInputFormatter(10),
                    ],
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      counterText: '',
                    ),
                  ),
                ],
              ),
            ),

            // Theme Sub-section
            _buildSubSectionBox(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildFieldLabel(context.tr('profile.theme_pref_title'), isDark: isDark),
                  const SizedBox(height: 10),
                  _buildThemeChoices(isDark, theme),
                ],
              ),
            ),

            // Language Sub-section
            _buildSubSectionBox(
              isDark: isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildFieldLabel(context.tr('profile.lang_pref_title'), isDark: isDark),
                  const SizedBox(height: 10),
                  _buildLanguageChoiceBox(isDark, theme),
                ],
              ),
            ),

            // Safety Warning Banner
            _buildSafetyBanner(isDark, theme),

            const SizedBox(height: 20),
            Align(
              alignment: Alignment.centerLeft,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _isSavingProfile ? null : _saveProfile,
                child: _isSavingProfile
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : Text(
                        context.tr('common.save'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPasswordCard(bool isDark, ThemeData theme) {
    return _buildCard(
      isDark: isDark,
      child: Form(
        key: _pwFormKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              context.tr('profile.pw_title'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildFieldLabel(context.tr('auth.lbl_current_pw'), isDark: isDark),
            TextFormField(
              controller: _currentPwController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: context.tr('auth.ph_current_pw'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              validator: (v) => (v == null || v.isEmpty) ? context.tr('auth.ph_current_pw') : null,
            ),
            const SizedBox(height: 14),
            _buildFieldLabel(context.tr('auth.label_password_confirm'), isDark: isDark),
            TextFormField(
              controller: _newPwController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: context.tr('auth.label_password'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              validator: (v) => (v == null || v.length < 8) ? context.tr('auth.placeholder_password_8') : null,
            ),
            const SizedBox(height: 10),
            TextFormField(
              controller: _confirmPwController,
              obscureText: true,
              decoration: InputDecoration(
                hintText: context.tr('auth.label_confirm_password'),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              ),
              validator: (v) {
                if (v != _newPwController.text) return context.tr('auth.passwords_no_match');
                return null;
              },
            ),
            const SizedBox(height: 16),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: _isSavingPassword ? null : _changePassword,
                child: _isSavingPassword
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(context.tr('common.save')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _build2FACard(bool isDark, ThemeData theme) {
    return _buildCard(
      isDark: isDark,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    context.tr('common.2fa'),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _twoFactorEnabled
                          ? (isDark ? const Color(0xFF064E3B) : const Color(0xFFD1FAE5))
                          : (isDark ? const Color(0xFF334155) : const Color(0xFFF1F5F9)),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: _twoFactorEnabled
                            ? const Color(0xFF10B981)
                            : (isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1)),
                      ),
                    ),
                    child: Text(
                      _twoFactorEnabled
                          ? context.tr('dashboard.badge_2fa_active')
                          : context.tr('dashboard.badge_2fa_off'),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: _twoFactorEnabled
                            ? const Color(0xFF065F46)
                            : (isDark ? Colors.grey[300] : Colors.grey[700]),
                      ),
                    ),
                  ),
                ],
              ),
              if (!_twoFactorEnabled)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TwoFactorManageScreen()),
                    );
                    _fetch2FAStatus();
                  },
                  child: Text(context.tr('common.activate')),
                ),
            ],
          ),
          if (_twoFactorEnabled) ...[
            const SizedBox(height: 12),
            if (_remainingRecoveryCodes != null)
              Text(
                '${context.tr('profile.backup_codes_lbl')} $_remainingRecoveryCodes ${context.tr('profile.remaining_tag')}',
                style: TextStyle(
                  fontSize: 13,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () async {
                  await Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const TwoFactorManageScreen()),
                  );
                  _fetch2FAStatus();
                },
                child: Text(context.tr('dashboard.btn_manage_2fa')),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildExportCard(bool isDark, ThemeData theme) {
    return _buildCard(
      isDark: isDark,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              context.tr('profile.export_heading'),
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: _isExporting ? null : _exportAllUploads,
            child: _isExporting
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(context.tr('common.download')),
          ),
        ],
      ),
    );
  }

  Widget _buildDangerZoneCard(bool isDark) {
    return Container(
      margin: const EdgeInsets.only(bottom: 24),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2D1515) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? const Color(0xFF7F1D1D) : const Color(0xFFFECACA),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.tr('profile.danger_heading'),
            style: const TextStyle(
              color: Color(0xFFDC2626),
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            context.tr('profile.danger_sub'),
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.grey[400] : Colors.grey[600],
            ),
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: _showDeleteAccountConfirmation,
              child: Text(
                context.tr('common.delete'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<AuthProvider>(context).currentUser;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('No active profile')));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('profile.edit_page_title')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              context.tr('common.view'),
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: theme.primaryColor,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildProfileCard(user, isDark, theme),
                _buildPasswordCard(isDark, theme),
                _build2FACard(isDark, theme),
                _buildExportCard(isDark, theme),
                if (user.nickname.toLowerCase() != 'admin')
                  _buildDangerZoneCard(isDark),
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
      ),
    );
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

    _nicknameDebounceTimer = Timer(const Duration(milliseconds: 350), _checkNicknameAvailability);
  }

  Future<void> _checkNicknameAvailability() async {
    final val = _nicknameController.text.trim();
    if (val.length < 3) return;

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
      return IconButton(
        icon: const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 20),
        tooltip: _nicknameMessage ?? context.tr('auth.nickname_available'),
        onPressed: _checkNicknameAvailability,
      );
    }
    if (_isNicknameAvailable == false) {
      return IconButton(
        icon: const Icon(Icons.cancel, color: Color(0xFFEF4444), size: 20),
        tooltip: _nicknameMessage ?? context.tr('auth.nickname_taken', {'name': _nicknameController.text.trim()}),
        onPressed: _checkNicknameAvailability,
      );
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

}
