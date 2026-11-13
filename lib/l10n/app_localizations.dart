import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

class AppLanguage {
  final String code;
  final String name;
  final String label;
  final String flag;

  const AppLanguage({
    required this.code,
    required this.name,
    required this.label,
    required this.flag,
  });
}

class AppLocalizations {
  final Locale locale;
  Map<String, String> _localizedStrings = {};

  AppLocalizations(this.locale);

  static const List<AppLanguage> supportedLanguages = [
    AppLanguage(code: 'en', name: 'English', label: 'EN', flag: '🇬🇧'),
    AppLanguage(code: 'de', name: 'Deutsch', label: 'DE', flag: '🇩🇪'),
    AppLanguage(code: 'de-at', name: 'Österreichisch', label: 'AT', flag: '🇦🇹'),
    AppLanguage(code: 'de-ch', name: 'Schweizerisch', label: 'CH', flag: '🇨🇭'),
    AppLanguage(code: 'it', name: 'Italiano', label: 'IT', flag: '🇮🇹'),
    AppLanguage(code: 'fr', name: 'Français', label: 'FR', flag: '🇫🇷'),
    AppLanguage(code: 'hr', name: 'Hrvatski', label: 'HR', flag: '🇭🇷'),
    AppLanguage(code: 'cn', name: '中国人', label: 'CN', flag: '🇨🇳'),
    AppLanguage(code: 'si', name: 'Slovenia', label: 'SI', flag: '🇸🇮'),
    AppLanguage(code: 'ba', name: 'Bosnia', label: 'BA', flag: '🇧🇦'),
  ];

  static const List<Locale> supportedLocales = [
    Locale('en'),
    Locale('de'),
    Locale('it'),
    Locale('fr'),
    Locale('hr'),
    Locale('zh', 'CN'),
    Locale('zh'),
    Locale('bs', 'BA'),
    Locale('bs'),
    Locale('sl', 'SI'),
    Locale('sl'),
  ];

  static bool rawKeysEnabled = false;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static Map<String, String> _fallbackStrings = {};
  static final Map<String, Map<String, String>> _cachedLanguages = {};

  /// Normalizes any Locale or language string into backend code ('cn', 'jp', 'de-at', etc.)
  static String normalizeLangCode(Locale loc) {
    final lang = loc.languageCode.toLowerCase();
    final country = loc.countryCode?.toLowerCase();
    if (lang == 'zh' || lang == 'cn') {
      return 'cn';
    }
    if (lang == 'ja' || lang == 'jp') {
      return 'jp';
    }
    if (lang == 'bs' || lang == 'ba') {
      return 'ba';
    }
    if (lang == 'sl' || lang == 'si') {
      return 'si';
    }
    if (country != null && country.isNotEmpty) {
      return '$lang-$country';
    }
    return lang;
  }

  static Future<void> preload(String langCode) async {
    try {
      if (langCode == 'ja' || langCode == 'ja-jp') langCode = 'jp';
      if (langCode == 'zh' || langCode == 'zh-cn') langCode = 'cn';
      if (langCode == 'bs' || langCode == 'bs-ba') langCode = 'ba';
      if (langCode == 'sl' || langCode == 'sl-si') langCode = 'si';
      
      final jsonString = await rootBundle.loadString('assets/i18n/$langCode.json');
      final Map<String, dynamic> jsonMap = json.decode(jsonString);
      _cachedLanguages[langCode] = jsonMap.map((key, value) => MapEntry(key, value.toString()));
      if (langCode == 'en') {
        _fallbackStrings = Map.from(_cachedLanguages['en']!);
      }
    } catch (_) {}
  }

  Future<bool> load() async {
    // 1. Preload English baseline dictionary as fallback
    if (_fallbackStrings.isEmpty) {
      try {
        final enString = await rootBundle.loadString('assets/i18n/en.json');
        final Map<String, dynamic> enMap = json.decode(enString);
        _fallbackStrings = enMap.map((key, value) => MapEntry(key, value.toString()));
      } catch (_) {}
    }

    final langCode = normalizeLangCode(locale);

    if (langCode == 'none') {
      _localizedStrings = {};
      return true;
    }

    // 2. Check in-memory cache
    if (_cachedLanguages.containsKey(langCode) && _cachedLanguages[langCode]!.isNotEmpty) {
      _localizedStrings = Map.from(_cachedLanguages[langCode]!);
      _fetchRemoteTranslations(langCode);
      return true;
    }

    // 3. Try loading from persistent disk cache
    try {
      final diskCache = await StorageService.getCachedTranslations(langCode);
      if (diskCache != null && diskCache.isNotEmpty) {
        _localizedStrings = Map.from(diskCache);
        _cachedLanguages[langCode] = Map.from(diskCache);
        _fetchRemoteTranslations(langCode);
        return true;
      }
    } catch (_) {}

    // 4. Try loading bundled asset file
    try {
      final jsonString = await rootBundle.loadString('assets/i18n/$langCode.json');
      final Map<String, dynamic> jsonMap = json.decode(jsonString);
      _localizedStrings = jsonMap.map((key, value) => MapEntry(key, value.toString()));
      _cachedLanguages[langCode] = Map.from(_localizedStrings);
      _fetchRemoteTranslations(langCode);
      return true;
    } catch (_) {}

    // 5. Dynamic Over-The-Air fetch: download live translations from API
    final fetched = await _fetchRemoteTranslationsSync(langCode);
    if (fetched && _localizedStrings.isNotEmpty) {
      return true;
    }

    // 6. Regional dialect fallback (e.g. de-at -> de)
    if (langCode.contains('-')) {
      final baseLang = langCode.split('-').first;
      if (_cachedLanguages.containsKey(baseLang) && _cachedLanguages[baseLang]!.isNotEmpty) {
        _localizedStrings = Map.from(_cachedLanguages[baseLang]!);
        return true;
      }
      try {
        final diskBase = await StorageService.getCachedTranslations(baseLang);
        if (diskBase != null && diskBase.isNotEmpty) {
          _localizedStrings = Map.from(diskBase);
          _cachedLanguages[baseLang] = Map.from(diskBase);
          return true;
        }
      } catch (_) {}
      try {
        final jsonString = await rootBundle.loadString('assets/i18n/$baseLang.json');
        final Map<String, dynamic> jsonMap = json.decode(jsonString);
        _localizedStrings = jsonMap.map((k, v) => MapEntry(k, v.toString()));
        _cachedLanguages[baseLang] = Map.from(_localizedStrings);
        return true;
      } catch (_) {}
    }

    // 7. Fallback to English
    _localizedStrings = Map.from(_fallbackStrings);
    return true;
  }

  static bool enableRemoteSync = true;

  Future<bool> _fetchRemoteTranslationsSync(String langCode) async {
    if (!enableRemoteSync ||
        Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return false;
    }
    try {
      final res = await ApiService.get('translations', query: {'lang': langCode}).timeout(const Duration(seconds: 4));
      if (res is Map<String, dynamic> && res.containsKey('translations')) {
        final rawMap = res['translations'];
        if (rawMap is Map) {
          final cleanMap = <String, String>{};
          rawMap.forEach((k, v) {
            if (v != null && v.toString().isNotEmpty) {
              cleanMap[k.toString()] = v.toString();
            }
          });
          if (cleanMap.isNotEmpty) {
            _localizedStrings = Map.from(cleanMap);
            _cachedLanguages[langCode] = Map.from(cleanMap);
            await StorageService.saveCachedTranslations(langCode, cleanMap);
            return true;
          }
        }
      }
    } catch (_) {}
    return false;
  }

  void _fetchRemoteTranslations(String langCode) async {
    if (!enableRemoteSync ||
        Platform.environment.containsKey('FLUTTER_TEST') ||
        WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      return;
    }
    try {
      final res = await ApiService.get('translations', query: {'lang': langCode}).timeout(const Duration(seconds: 4));
      if (res is Map<String, dynamic> && res.containsKey('translations')) {
        final Map<String, dynamic> map = res['translations'];
        final cleanMap = <String, String>{};
        map.forEach((k, v) {
          if (v != null && v.toString().isNotEmpty) {
            cleanMap[k] = v.toString();
            _localizedStrings[k] = v.toString();
          }
        });
        if (cleanMap.isNotEmpty) {
          _cachedLanguages[langCode] = Map.from(_localizedStrings);
          await StorageService.saveCachedTranslations(langCode, cleanMap);
        }
      }
    } catch (_) {}
  }

  static final Map<String, String> _keyAliases = {
    'common.images': 'common.images',
    'upload.search_hint': 'home.placeholder_title',
    'upload.search_all_hint': 'home.placeholder_title',
    'home.filter_title': 'items.filter_title',
    'home.filter_desc': 'items.filter_desc',
    'profile.title': 'nav.profile',
    'nav.uploads': 'nav.my_items',
    'items.my_items_title': 'nav.my_items',
    'upload.my_uploads_title': 'nav.my_items',
    'common.imprint_title': 'legal.imprint_title',
    'common.imprint_subtitle': 'legal.imprint_sub',
    'common.privacy_title': 'legal.privacy_title',
    'common.privacy_subtitle': 'legal.privacy_sub',
    'auth.lbl_nickname': 'auth.label_nickname',
    'auth.lbl_password': 'auth.label_password',
    'auth.btn_login': 'nav.login',
    'auth.login_title': 'nav.login',
    'auth.login_heading': 'nav.login',
    'auth.link_login': 'nav.login',
    'dashboard.page_title': 'nav.dashboard',
    'messages.page_title': 'nav.messages',
    'profile.page_title_suffix': 'nav.profile',
    'profile.edit_heading': 'profile.edit_page_title',
    'auth.btn_register': 'nav.register',
    'auth.btn_create_account': 'auth.register_heading',
    'contact.btn_contact_admin_short': 'contact.btn_contact_admin_short',
    'dashboard.contact_support_sub': 'dashboard.contact_support_sub',
    'common.dark_theme': 'common.dark_theme',
    'common.dark_theme_enabled': 'common.enabled',
    'common.enabled': 'common.enabled',
    'common.light_mode_enabled': 'common.light_mode_enabled',
    'upload.all_my': 'upload.all_my',
    'legal.btn_cancel': 'common.cancel',
    'upload.btn_cancel': 'common.cancel',
    'import.select_all': 'common.select_all',
    'messages.lbl_select_all': 'common.select_all',
    'common.publish': 'common.publish',
    'upload.btn_publish_now': 'common.publish',
    'dashboard.status_published': 'common.status_published',
    'upload.status_published': 'common.status_published',
    'profile.btn_back_home': 'common.back_to_home',
    'upload.back_to_home': 'common.back_to_home',
    'footer.terms': 'legal.terms_title',
    'messages.safety_terms_link': 'legal.terms_title',
    'footer.privacy': 'legal.privacy_title',
    'footer.imprint': 'legal.imprint_title',
    'footer.docs': 'common.docs',
    'nav.docs': 'common.docs',
    'auth.2fa_lbl_curr_pw': 'auth.lbl_current_pw',
    'profile.lbl_current_pw': 'auth.lbl_current_pw',
    'auth.2fa_ph_enter_curr_pw': 'auth.ph_current_pw',
    'profile.ph_current_pw': 'auth.ph_current_pw',
    'profile.ph_new_pw': 'auth.placeholder_password',
    'profile.help_pw_length': 'auth.help_password',
    'legal.btn_back_home': 'common.back_to_home',
    'dashboard.btn_view_profile': 'common.view',
    'home.item_image_single': 'common.image',
    'home.item_image_plural': 'common.images',
    'upload.no_superitems_title': 'home.no_superitems_title',
    'moderation.modal_title': 'moderation.btn_report',
    'moderation.reviewed_item_title': 'moderation.banner_reviewed_title',
    'download.upload_not_found': 'upload.err_not_found',
    'home.btn_signin': 'auth.sign_in',
    'home.btn_join': 'nav.register',
    'dashboard.btn_upload_first': 'item.btn_upload',
    'profile.danger_zone_title': 'profile.danger_heading',
    'profile.danger_delete_title': 'profile.danger_heading',
  };

  static const Map<String, String> _staticDefaults = {
    'admin.batch_publish': 'Publish Selected',
    'admin.batch_publish_modal_title': 'Publish Selected (:count)',
    'admin.batch_recall': 'Recall Selected',
    'admin.batch_recall_modal_title': 'Recall Selected (:count)',
    'admin.batch_selected_count': 'selected',
    'admin.maintenance_active': 'Maintenance Mode Active',
    'admin.manage_settings': 'Settings',
    'admin.moderation_pane': 'Moderation',
    'admin.th_actions': 'Action',
    'auth.2fa_btn_recovery_code': 'Recovery Code',
    'auth.2fa_btn_regen_codes': 'Generate New Codes',
    'auth.2fa_disable_title': 'Disable 2FA',
    'auth.2fa_lbl_6digit': '6-Digit Authenticator Code',
    'auth.2fa_lbl_backup': 'Enter Backup Recovery Code',
    'auth.2fa_lbl_code': 'Security Code',
    'auth.2fa_manage_page_title': 'Manage Two-Factor Authentication',
    'auth.2fa_msg_backup_success': ':count backup code(s) remaining.',
    'auth.2fa_setup_heading': 'Activate 2FA',
    'auth.2fa_setup_page_title': 'Set Up Two-Factor Authentication',
    'auth.2fa_status_active_banner': '2FA active',
    'auth.2fa_status_disabled': 'Disabled',
    'auth.2fa_step1_title': 'Scan QR or Copy Manual Setup Secret Key',
    'auth.2fa_step2_title': 'Backup Recovery Codes',
    'auth.2fa_step3_title': 'Enter 6-digit code',
    'auth.2fa_title': 'Two-Factor Authentication',
    'auth.2fa_unused_codes_count': 'Backup Recovery Codes: :count remaining',
    'auth.agree_terms_text': 'I agree to the <a href="terms.php" target="_blank" style="text-decoration: underline; color: var(--primary);">Terms of Use</a> and <a href="privacy.php" target="_blank" style="text-decoration: underline; color: var(--primary);">Privacy Policy</a>.',
    'auth.already_have_account': 'Already have an account?',
    'auth.captcha_case_insensitive': 'Case insensitive',
    'auth.captcha_invalid': 'Security verification code is incorrect or expired. Please try again.',
    'auth.captcha_refresh': 'Refresh Code',
    'auth.captcha_tap_to_load': 'Tap to load',
    'auth.csrf_error': 'Security validation failed (invalid CSRF token). Please try again.',
    'auth.daily_limit_reached': 'Daily registration limit reached (maximum 3 accounts per day per IP address). Please try again tomorrow.',
    'auth.db_error': 'Database error during registration: :msg',
    'auth.error': 'Error',
    'auth.invalid_2fa_or_backup': 'Invalid Two-Factor Authentication code or backup recovery code.',
    'auth.label_captcha': 'Security Verification (CAPTCHA)',
    'auth.label_confirm_password': 'Confirm Password',
    'auth.label_nickname': 'Nickname',
    'auth.label_password': 'Password',
    'auth.label_password_confirm': 'Password & Confirm',
    'auth.lbl_current_pw': 'Current Password',
    'auth.msg_admin_login_hint': 'Registered users can send direct messages to administrators and site support.',
    'auth.nickname_available': 'Nickname is available!',
    'auth.nickname_taken': 'The nickname ":name" is already taken. Please choose another.',
    'auth.no_account_yet': 'No account?',
    'auth.passwords_no_match': 'Passwords do not match.',
    'auth.ph_current_pw': 'Enter current password',
    'auth.placeholder_2fa_code': '6-digit code',
    'auth.placeholder_captcha_code': 'ENTER CODE',
    'auth.placeholder_password_8': 'At least 8 characters',
    'auth.rate_limited': 'Too many registration attempts. Please wait a moment before trying again.',
    'auth.register_heading': 'Create Account',
    'auth.register_success': 'Account created successfully! Welcome, :name.',
    'auth.speed_trap': 'Form submitted too quickly. Please take a moment to review and try again.',
    'auth.terms_required': 'You must agree to the Terms of Use and Privacy Policy to join.',
    'auth.val_nick_chars': 'Nickname may only contain letters, numbers, hyphens (-), underscores (_), and periods (.).',
    'auth.val_nick_cooldown': 'This nickname was recently used and is reserved for 90 days following account deletion.',
    'auth.val_nick_min': 'Nickname must be at least 3 characters long.',
    'auth.val_nick_reserved': 'This nickname is reserved for platform/staff use. Please choose another.',
    'auth.val_pass_common': 'This password is too common or easily guessable. Please choose a stronger password.',
    'auth.val_pass_contains_nick': 'Password must not contain your nickname.',
    'auth.val_pass_match': 'Passwords match!',
    'auth.val_pass_max': 'Password is too long (maximum 128 characters).',
    'auth.val_pass_min': 'Password must be at least 8 characters long.',
    'auth.val_pass_valid': 'Password meets all requirements',
    'auth.welcome_back': 'Welcome back, :name!',
    'common.2fa': '2FA',
    'common.activate': 'Activate',
    'common.add': 'Add',
    'common.all': 'All',
    'common.back': 'Back',
    'common.back_to_home': 'Back to Starting Page',
    'common.cancel': 'Cancel',
    'common.copied': 'Copied!',
    'common.copy': 'Copy',
    'common.dark_theme': 'Dark Mode',
    'common.delete': 'Delete',
    'common.docs': 'Docs',
    'common.download': 'Download',
    'common.edit': 'Edit',
    'common.enabled': 'Enabled',
    'common.error': 'An error occurred',
    'common.export': 'Export',
    'common.grid': 'Grid',
    'common.image': 'Image',
    'common.images': 'Images',
    'common.import': 'Import',
    'common.important_notice': 'Important Platform Notice',
    'common.light_mode_enabled': 'Light Mode',
    'common.list': 'List',
    'common.matching': 'matching',
    'common.no': 'No',
    'common.not_specified': 'Not specified',
    'common.nothing_found': 'Nothing found',
    'common.optional': '(optional)',
    'common.platform_update': 'Platform Update',
    'common.publish': 'Publish',
    'common.recall': 'Recall',
    'common.refresh': 'Refresh',
    'common.replace': 'Replace',
    'common.reset': 'Reset',
    'common.retry': 'Retry',
    'common.save': 'Save',
    'common.scheduled_maintenance': 'Scheduled Maintenance & System Notice',
    'common.search': 'Search',
    'common.select': 'Select',
    'common.select_all': 'Select All',
    'common.send': 'Send',
    'common.status': 'Status',
    'common.status_private': 'Private',
    'common.status_published': 'Published',
    'common.system_announcement': 'System Announcement',
    'common.view': 'View',
    'common.view_details_status': 'View Status & Details',
    'common.yes': 'Yes',
    'contact.btn_contact_admin': '✉️ Contact Admin',
    'contact.btn_contact_admin_short': 'Support',
    'dashboard.badge_2fa_active': '🛡️ ACTIVE',
    'dashboard.badge_2fa_off': 'OFF',
    'dashboard.btn_2fa_active': '2FA: Active',
    'dashboard.btn_manage_2fa': 'Manage 2FA',
    'dashboard.btn_remove': 'Remove',
    'dashboard.profile_title': 'My Profile',
    'dashboard.quota_badge': ':published published, :current/:limit used',
    'dashboard.quota_unlimited': 'Unlimited',
    'dashboard.remove_watchlist': 'Remove from watchlist',
    'dashboard.watchlist_limit_reached': 'Watchlist limit reached. Maximum :max items allowed.',
    'dashboard.watchlist_title': 'My Watchlist',
    'download.export_failed': 'Failed to generate export archive. Please try again.',
    'download.no_uploads': 'You do not have any uploads to export.',
    'filter.any': 'Any',
    'filter.from': 'From',
    'filter.from_year': 'From Year',
    'filter.max': 'Max',
    'filter.min': 'Min',
    'filter.to': 'To',
    'filter.to_year': 'To Year',
    'header.theme_dark': 'Dark',
    'header.theme_light': 'Light',
    'home.btn_clear_search': 'Clear',
    'home.btn_upload_publish': 'Upload & Publish',
    'home.chip_desc': 'Desc: ":q"',
    'home.chip_title': 'Title: ":q"',
    'home.empty_filter_sub': 'Try adjusting your title search or description keywords.',
    'home.no_description': 'No additional text information provided',
    'home.no_matching': 'No matching :items found in :superitem',
    'home.no_published': 'Empty',
    'home.no_superitems_desc': 'There are currently no superitems created on this platform. Please check back later or contact an administrator.',
    'home.no_superitems_title': 'No Superitems Available',
    'home.page_title': 'Explore :superitem :items',
    'home.pager_aria': 'Uploads pagination',
    'home.pager_next': 'Next',
    'home.pager_next_title': 'Go to next page (Page :p)',
    'home.pager_page_of': 'Page <strong>:current</strong> of <strong>:total</strong>',
    'home.pager_page_title': 'Go to page :p',
    'home.pager_per_page': 'Per page:',
    'home.pager_prev': 'Previous',
    'home.pager_prev_title': 'Go to previous page (Page :p)',
    'home.published_by': 'Published by:',
    'home.showing_count_html': 'Showing <strong>:count</strong> :label',
    'home.showing_matching_html': 'Showing <strong>:start - :end</strong> of <strong>:total</strong> matching &bull; Page <strong>:current/:pages</strong>',
    'home.welcome_guest_desc': 'Browse, search, upload :Items',
    'home.welcome_guest_title': 'Explore Published :Items',
    'home.welcome_user': 'Welcome, :name!',
    'import.desc': 'Upload a ZIP archive to restore or import :items. You can choose specific :items to import.',
    'import.deselect_all': 'Deselect All',
    'import.no_elements_found': 'No valid :items or images were found in the uploaded archive.',
    'import.quota_exceeded_skip': 'Skipped: user upload quota of :limit :items reached.',
    'import.quota_remaining': 'Quota: :remaining remaining (:used of :limit used)',
    'import.quota_unlimited': 'Quota: Unlimited',
    'import.report_title': 'Import Report',
    'import.select_at_least_one': 'Please select at least one element to import.',
    'import.select_title': 'Review Import',
    'import.skipped_count': ':count :items skipped',
    'import.success_count': ':count :items imported successfully',
    'import.title': 'Import :Items from Backup Archive',
    'import.warnings_count': ':count warnings reported',
    'item.btn_upload': '+:Item',
    'items.filter_desc': 'Description',
    'items.filter_title': 'Title',
    'legal.imprint_heading': '⚖️ Imprint / Legal Notice',
    'legal.imprint_sub': 'Information in accordance with legal disclosure obligations.',
    'legal.imprint_title': 'Imprint',
    'legal.privacy_heading': '🔒 Privacy Policy',
    'legal.privacy_sub': 'How we collect, store, and protect your personal data.',
    'legal.privacy_title': 'Privacy Policy',
    'legal.terms_heading': '📜 Terms of Use',
    'legal.terms_sub': 'Guidelines, community rules, and legal terms governing the use of this service.',
    'legal.terms_title': 'Terms of Use',
    'messages.account_deleted_title': 'Account Deleted',
    'messages.btn_confirm_delete': 'Confirm?',
    'messages.btn_mark_read': 'Mark as read',
    'messages.chat_cleared_success': 'Conversation deleted successfully from your inbox.',
    'messages.click_view_image': 'Click to view image detail',
    'messages.conversations_count': 'Conversations (:count)',
    'messages.delete_chat_title': 'Delete conversation from my inbox',
    'messages.delete_msg_title': 'Delete this message',
    'messages.deleted_account_badge': '(Deleted Account)',
    'messages.deleted_user': 'Deleted User',
    'messages.err_max_length': 'Message exceeds the maximum limit of :max characters (currently :count characters).',
    'messages.hint_enter_to_send': 'Press Enter to send, Shift+Enter for new line',
    'messages.link_view_profile': 'View User',
    'messages.msg_deleted': 'Message deleted successfully.',
    'messages.new_badge': 'New',
    'messages.new_message_badge': 'New message',
    'messages.no_convo_selected_title': 'Select a Conversation',
    'messages.no_permission_delete': 'No messages found or you do not have permission to recall them.',
    'messages.no_threads_title': 'No active conversations',
    'messages.ph_write_message': 'Write a message to :name...',
    'messages.recall_some_expired': 'Some messages could not be recalled because more than 2 minutes have passed.',
    'messages.recall_time_exceeded': 'Messages can only be recalled within 2 minutes of sending.',
    'messages.referenced_picture': 'Referenced Picture:',
    'messages.replying_ref': 'Replying with reference to picture:',
    'messages.safety_warning': 'Respect others, protect yourself – never share sensitive personal, address, or payment details.',
    'messages.snippet_you': 'You:',
    'messages.start_convo_title': 'Start conversation with :name',
    'messages.you': 'You',
    'moderation.badge_blocked': 'BLOCKED',
    'moderation.badge_paused': 'PAUSED',
    'moderation.badge_reviewed': 'Reviewed',
    'moderation.banner_blocked': 'This :item is blocked by moderation and is hidden from public view.',
    'moderation.banner_blocked_title': ':Item Blocked',
    'moderation.banner_paused': 'This :item is paused due to user complaints and is pending moderation review.',
    'moderation.banner_paused_title': ':Item Paused',
    'moderation.banner_reviewed': 'This :item has been reviewed. Edits can be made by the owner, but publishing requires moderator approval.',
    'moderation.banner_reviewed_title': 'Under Moderation Review',
    'moderation.btn_report': 'Report',
    'moderation.err_cannot_publish_reviewed': 'This upload is subject to moderation review and cannot be published directly.',
    'moderation.err_cannot_report_own': 'You cannot report your own :item.',
    'moderation.err_login_required': 'You must be logged in to report an :item.',
    'moderation.err_report_quota': 'You have reached the maximum report limit (3 reports per 24 hours).',
    'moderation.msg_item_published': ':Item approved and published publicly.',
    'moderation.msg_reported': 'Thank you. Your report has been submitted to the moderation team for review.',
    'moderation.msg_reported_paused': 'Thank you. Your report was recorded. This :item has received multiple reports and was automatically paused pending moderation review.',
    'moderation.msg_saved_reviewed_wait': 'Changes saved. This :item has been reviewed by moderation and will remain private until approved by a moderator.',
    'moderation.reason_copyright': 'Copyright Infringement',
    'moderation.reason_harassment': 'Harassment or Abuse',
    'moderation.reason_inappropriate': 'Inappropriate or Offensive Content',
    'moderation.reason_other': 'Other Violation',
    'moderation.reason_spam': 'Spam or Misleading Information',
    'moderation.reviewed_item_edit_hint': 'This :item was reviewed by moderation. You can edit title, superitem, and description, but publishing requires moderator approval.',
    'nav.admin': 'Admin',
    'nav.change_lang': 'Change Language',
    'nav.dashboard': 'Dashboard',
    'nav.home': 'Home',
    'nav.login': 'Log In',
    'nav.logout': 'Logout',
    'nav.messages': 'Messages',
    'nav.my_items': 'My :items',
    'nav.profile': 'Profile',
    'nav.register': 'Join',
    'nav.toggle_theme': 'Toggle Light / Dark mode',
    'profile.account_deleted_feedback': 'Your account and all associated data have been permanently deleted.',
    'profile.backup_codes_lbl': 'Backup Recovery Codes:',
    'profile.blocked_users_count': ':count Blocked Users',
    'profile.btn_back_dashboard': 'Back to Dashboard',
    'profile.btn_block': 'Block',
    'profile.btn_block_user': 'Block User',
    'profile.btn_choose_photo': 'Choose Photo',
    'profile.btn_delete_user': 'Delete User Profile',
    'profile.btn_delete_user_title': 'Permanently delete user profile and all related data',
    'profile.btn_login_to_message': 'Log In to Send Message',
    'profile.btn_return_home': 'Return to Homepage',
    'profile.btn_send_message': 'Send Message',
    'profile.btn_unblock': 'Unblock',
    'profile.btn_unblock_user': 'Unblock User',
    'profile.cannot_block': 'Could not block this user. Administrators cannot be blocked.',
    'profile.danger_heading': 'Danger Zone: Delete Account',
    'profile.danger_sub': 'Permanently delete your user profile and all associated data',
    'profile.edit_page_title': 'Edit Profile',
    'profile.err_invalid_country': 'Please select a valid country from the list.',
    'profile.err_invalid_postcode': 'Postcode must be at most 10 alphanumeric characters.',
    'profile.export_heading': 'Account Data Export',
    'profile.export_sub': 'Download a complete ZIP backup of all your uploaded pictures and metadata',
    'profile.help_postcode_format': 'Up to 10 characters (digits, letters, hyphen).',
    'profile.info_sub': 'Information visible on your public author profile',
    'profile.lang_pref_title': 'Language',
    'profile.lbl_country': 'Country',
    'profile.lbl_photo': 'Profile Photo',
    'profile.lbl_postcode': 'Postcode / ZIP',
    'profile.lbl_remove_photo': 'Remove current profile photo',
    'profile.location_title': 'Location',
    'profile.member_since': 'Member since :date',
    'profile.no_description': 'No additional description',
    'profile.not_found_desc': 'The user profile you are looking for does not exist or has been removed.',
    'profile.not_found_title': 'User Not Found',
    'profile.published_title': 'Published (:count)',
    'profile.pw_title': 'Change Password',
    'profile.remaining_tag': 'remaining',
    'profile.theme_pref_title': 'Theme',
    'profile.user_blocked': 'User ":name" has been blocked.',
    'profile.user_not_found': 'User ":name" not found or invalid.',
    'profile.user_unblocked': 'User successfully unblocked.',
    'sort.images_desc': 'Most Photos',
    'sort.label': 'Sort order',
    'sort.newest': 'Newest First',
    'sort.oldest': 'Oldest First',
    'sort.title_asc': 'Title (A–Z)',
    'sort.title_desc': 'Title (Z–A)',
    'subitem.brand': 'Brand',
    'subitem.build': 'Build',
    'subitem.buildyear': 'Build Year',
    'subitem.cylinder': 'Cylinder',
    'subitem.displacement': 'Displacement',
    'subitem.error_invalid_boolean': ':name must be Yes or No.',
    'subitem.error_invalid_date': ':name must be a valid date in format YYYY-MM-DD.',
    'subitem.error_invalid_number': ':name must be a valid number.',
    'subitem.error_invalid_option': ':name contains an invalid option.',
    'subitem.error_invalid_year': ':name must be a valid 4-digit year (e.g. 2024).',
    'subitem.error_invalid_year_month': ':name must be in format YYYY-MM (e.g. 2024-05) or YYYY.',
    'subitem.error_negative_number': ':name cannot be negative.',
    'subitem.error_number_too_large': ':name cannot exceed :max.',
    'subitem.mileage': 'Mileage',
    'subitem.model': 'Model',
    'subitem.power': 'Power',
    'subitem.price': 'Price',
    'subitem.transmission': 'Transmission',
    'superitem.car': 'Car',
    'superitem.motorbike': 'Motorbike',
    'superitem.truck': 'Truck',
    'term.item_plural': 'Items',
    'term.item_singular': 'Item',
    'term.subitem_plural': 'Subitems',
    'term.subitem_singular': 'Subitem',
    'term.superitem_plural': 'Superitems',
    'term.superitem_singular': 'Superitem',
    'upload.add_more_images': 'Add up to :count more',
    'upload.add_watchlist': 'Watch',
    'upload.added_to_watchlist': 'Added',
    'upload.admin_btn_move_superitem': 'Move',
    'upload.admin_reassign_superitem': 'Reassign',
    'upload.all_my': 'All :Items',
    'upload.back_to_my_uploads': 'Back to My :items',
    'upload.back_to_results': '← Back to Results',
    'upload.btn_add_photos': 'Add Photos',
    'upload.btn_camera': 'Take Photo',
    'upload.btn_choose_files': 'Choose from Photos',
    'upload.btn_close_edit': 'Close Edit Mode',
    'upload.btn_down': 'Down',
    'upload.btn_go': 'Go',
    'upload.btn_next_image': 'Next Image',
    'upload.btn_prev_image': 'Previous Image',
    'upload.btn_set_image_1': 'Set Image 1',
    'upload.btn_share': 'Share',
    'upload.btn_submit': 'Create',
    'upload.btn_up': 'Up',
    'upload.btn_view_full_size': 'Full Size',
    'upload.click_view_full_size': 'Click to view full size',
    'upload.copy_manual_hint': 'Please copy link manually',
    'upload.counter_of': 'of',
    'upload.danger_delete_title': 'Delete :superitem',
    'upload.delete_image_num_confirm': 'Are you sure you want to delete Image :num from the upload?',
    'upload.direct_link_label': 'Direct Link:',
    'upload.err_admin_only_reassign': 'Only administrators can reassign upload superitems.',
    'upload.err_invalid_id': 'Invalid upload ID.',
    'upload.err_min_1_image': 'An upload must have at least 1 image.',
    'upload.err_not_found': 'Upload not found.',
    'upload.err_permission_denied': 'You do not have permission to modify this upload.',
    'upload.err_private': 'This upload is private and not accessible.',
    'upload.go_to_image': 'Go to Image :num:extra',
    'upload.in_watchlist': 'In Watchlist',
    'upload.lbl_pos': 'Pos',
    'upload.lbl_start': 'Start',
    'upload.lbl_title': 'Title *',
    'upload.limit_reached_error': 'You have reached your limit of :max :items. Please delete an existing :item before adding a new one.',
    'upload.limit_reached_msg': 'You have reached your limit of :max :items. You currently have :count :items. Please delete an existing :item before creating a new one.',
    'upload.limit_reached_title': ':Item Limit Reached',
    'upload.manage_images_title': 'Manage Images (:count/:max)',
    'upload.max_images_reached': 'Maximum upload limit reached (:current of :max images).',
    'upload.max_optimized_label': 'Max 0.5 MB optimized',
    'upload.msg_guest_contact': 'Want to contact the uploader :name?',
    'upload.msg_guest_suffix': 'to send private messages.',
    'upload.msg_published': ':Item published to starting page!',
    'upload.msg_send_heading': 'Send Message to :name',
    'upload.msg_unpublished': ':Item recalled and made private.',
    'upload.nav_next': 'Next :Item ›',
    'upload.nav_prev': '‹ Previous :Item',
    'upload.no_description': 'No text information added',
    'upload.no_images_available': 'No images available in this upload.',
    'upload.no_images_selected': ':current/:max images',
    'upload.no_superitems_desc': 'No superitems have been created yet. An administrator must create at least one superitem before items can be uploaded.',
    'upload.of_max_images': 'of :max images',
    'upload.page_title': 'Create :Item & Upload Images',
    'upload.quota_remaining': ':remaining :items remaining',
    'upload.quota_unlimited': ':current (Unlimited)',
    'upload.quota_usage': ':current / :limit used',
    'upload.removed_from_watchlist': 'Removed',
    'upload.select_replace_file': 'Select file to replace Image :num:extra:',
    'upload.selected_text': 'Selected:',
    'upload.share_modal_title': 'Share :item',
    'upload.starting_image_label': 'Starting Image',
    'upload.starting_image_pill': 'Starting Image (Image 1)',
    'upload.status_draft': 'Draft / Private',
    'upload.subitems_heading': 'Optional / Searchable',
    'upload.success_image_deleted': 'Image removed from upload. Remaining images have been renumbered.',
    'upload.success_images_added': ':count image(s) added successfully.',
    'upload.success_position': 'Image moved to position :pos.',
    'upload.success_reassigned': ':Item successfully moved to superitem ":superitem" (:slug).',
    'upload.success_reordered': 'Image reordered successfully.',
    'upload.success_replaced': 'Image successfully replaced and optimized.',
    'upload.success_starting_image': 'Image set as starting image (Image 1).',
    'upload.success_updated': 'Upload information updated successfully.',
    'upload.thumbnail_num': 'Thumbnail :num',
  };

  String _getTerm(String termKey, String fallback) {
    final key = 'term.$termKey';
    return _localizedStrings[key] ?? _fallbackStrings[key] ?? fallback;
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1);
  }

  /// Translates a key with optional parameter substitutions.
  /// Example: tr('home.welcome_user', {'name': 'John'})
  String translate(String key, [Map<String, dynamic>? params]) {
    if (rawKeysEnabled || locale.languageCode == 'none') {
      return key;
    }

    String? resolved = _localizedStrings[key] ?? _fallbackStrings[key];

    // Check aliases if direct lookup failed
    if (resolved == null && _keyAliases.containsKey(key)) {
      final aliasKey = _keyAliases[key]!;
      resolved = _localizedStrings[aliasKey] ?? _fallbackStrings[aliasKey];
    }

    // Direct slug fallback (e.g. 'car' -> superitem.car)
    if (resolved == null && !key.contains('.')) {
      final superitemKey = 'superitem.$key';
      resolved = _localizedStrings[superitemKey] ?? _fallbackStrings[superitemKey];
    }

    // Check static fallback defaults if still not found
    if (resolved == null) {
      resolved = _staticDefaults[key];
      if (resolved == null && _keyAliases.containsKey(key)) {
        resolved = _staticDefaults[_keyAliases[key]!];
      }
    }

    // Special fallback for upload.lbl_images
    if (resolved == null && key == 'common.images') {
      resolved = _localizedStrings['common.images'] ?? 'Images';
    }

    String text;
    if (resolved != null) {
      text = resolved;
    } else if (rawKeysEnabled || locale.languageCode == 'none') {
      text = key;
    } else {
      // Graceful fallback for unexpected unmapped keys in production
      final name = key.contains('.') ? key.split('.').last : key;
      final words = name.replaceAll('_', ' ').split(' ');
      text = words
          .where((w) => w.isNotEmpty)
          .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
          .join(' ');
    }

    // Apply explicit caller parameters first
    if (params != null && params.isNotEmpty) {
      params.forEach((paramKey, paramVal) {
        text = text.replaceAll(':$paramKey', paramVal.toString());
      });
    }

    // Automatic terminology token injection if string contains placeholders and is not a term definition
    if (!key.startsWith('term.') && text.contains(':')) {
      final itemSingular = _getTerm('item_singular', 'Item');
      final itemPlural = _getTerm('item_plural', 'Items');
      final subitemSingular = _getTerm('subitem_singular', 'Subitem');
      final subitemPlural = _getTerm('subitem_plural', 'Subitems');
      final superitemSingular = _getTerm('superitem_singular', 'Superitem');
      final superitemPlural = _getTerm('superitem_plural', 'Superitems');

      // Replace plural before singular to avoid prefix collisions (:items before :item)
      text = text
          .replaceAll(':Items', _capitalize(itemPlural))
          .replaceAll(':items', itemPlural)
          .replaceAll(':Item', _capitalize(itemSingular))
          .replaceAll(':item', itemSingular)
          .replaceAll(':Subitems', _capitalize(subitemPlural))
          .replaceAll(':subitems', subitemPlural)
          .replaceAll(':Subitem', _capitalize(subitemSingular))
          .replaceAll(':subitem', subitemSingular)
          .replaceAll(':Superitems', _capitalize(superitemPlural))
          .replaceAll(':superitems', superitemPlural)
          .replaceAll(':Superitem', _capitalize(superitemSingular))
          .replaceAll(':superitem', superitemSingular);
    }

    return text;
  }
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    return true;
  }

  @override
  Future<AppLocalizations> load(Locale locale) async {
    final localizations = AppLocalizations(locale);
    await localizations.load();
    return localizations;
  }

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => true;
}

/// Extension on BuildContext for quick access: context.tr('key')
extension LocalizationContext on BuildContext {
  String tr(String key, [Map<String, dynamic>? params]) {
    final loc = AppLocalizations.of(this);
    if (loc == null) return key;
    return loc.translate(key, params);
  }
}
