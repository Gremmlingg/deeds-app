import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';

class StorageService {
  static const String _tokenKey = 'auth_bearer_token';
  static const String _userKey = 'cached_user_profile';
  static const String _themeKey = 'app_theme_mode';
  static const String _apiBaseUrlKey = 'custom_api_base_url';

  static Future<void> saveApiBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiBaseUrlKey, url);
  }

  static Future<String?> getApiBaseUrl() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_apiBaseUrlKey);
  }

  static Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token);
  }

  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_tokenKey);
  }

  static Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  static Future<void> saveUser(User user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
  }

  static Future<User?> getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userKey);
    if (raw == null) return null;
    try {
      return User.fromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  static Future<void> clearUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
  }

  static Future<void> saveTheme(String theme) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeKey, theme);
  }

  static Future<String> getTheme() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_themeKey) ?? 'light';
  }

  static const String _languageKey = 'app_user_language';
  static const String _enabledLanguagesKey = 'cached_enabled_languages';

  static Future<void> saveLanguage(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_languageKey, lang);
  }

  static Future<String?> getLanguage() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_languageKey);
  }

  static Future<void> saveEnabledLanguages(List<Map<String, String>> langs) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_enabledLanguagesKey, jsonEncode(langs));
  }

  static Future<List<Map<String, String>>?> getEnabledLanguages() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_enabledLanguagesKey);
    if (raw == null) return null;
    try {
      final list = jsonDecode(raw) as List;
      return list.map((e) => Map<String, String>.from(e as Map)).toList();
    } catch (_) {
      return null;
    }
  }

  static const String _rawKeysKey = 'app_raw_keys_enabled';

  static Future<void> saveRawKeys(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rawKeysKey, enabled);
  }

  static Future<bool> getRawKeys() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rawKeysKey) ?? false;
  }

  static Future<void> saveCachedTranslations(String lang, Map<String, String> translations) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('cached_translations_$lang', jsonEncode(translations));
  }

  static Future<Map<String, String>?> getCachedTranslations(String lang) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('cached_translations_$lang');
    if (raw == null) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return map.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return null;
    }
  }
}
