import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../services/api_service.dart';
import '../services/storage_service.dart';

class LocaleProvider extends ChangeNotifier {
  String _languageCode = 'en';
  bool _rawKeysEnabled = false;
  List<AppLanguage> _availableLanguages = List.from(AppLocalizations.supportedLanguages);

  String get languageCode => _languageCode;
  bool get isRawKeysEnabled => _rawKeysEnabled || _languageCode == 'none';
  List<AppLanguage> get availableLanguages => _availableLanguages;

  /// Converts any language code to an official Flutter Locale recognized by MaterialLocalizations.
  /// Maps country-based or regional codes ('cn' -> 'zh-CN', 'jp' -> 'ja-JP').
  static Locale toFlutterLocale(String code) {
    if (code == 'none' || code.isEmpty) {
      return const Locale('en');
    }
    final clean = code.replaceAll('_', '-').toLowerCase();
    if (clean == 'cn' || clean == 'zh' || clean == 'zh-cn') {
      return const Locale('zh', 'CN');
    }
    if (clean == 'jp' || clean == 'ja' || clean == 'ja-jp') {
      return const Locale('ja', 'JP');
    }
    if (clean == 'ba' || clean == 'bs' || clean == 'bs-ba') {
      return const Locale('bs', 'BA');
    }
    if (clean == 'si' || clean == 'sl' || clean == 'sl-si') {
      return const Locale('sl', 'SI');
    }
    if (clean.contains('-')) {
      final parts = clean.split('-');
      return Locale.fromSubtags(
        languageCode: parts[0],
        countryCode: parts.length > 1 ? parts[1].toUpperCase() : null,
      );
    }
    return Locale(clean);
  }

  /// Returns the appropriate Flutter Locale for MaterialApp and MaterialLocalizations.
  Locale get locale {
    if (isRawKeysEnabled || _languageCode == 'none') {
      return const Locale('en');
    }
    return toFlutterLocale(_languageCode);
  }

  AppLanguage get currentLanguage {
    if (isRawKeysEnabled) {
      return const AppLanguage(
        code: 'none',
        name: 'Raw Keys (Inspection)',
        label: 'RAW',
        flag: '⚙️',
      );
    }
    return _availableLanguages.firstWhere(
      (l) => l.code == _languageCode,
      orElse: () => AppLocalizations.supportedLanguages.firstWhere(
        (l) => l.code == _languageCode,
        orElse: () => AppLocalizations.supportedLanguages.first,
      ),
    );
  }

  Future<void> init() async {
    _rawKeysEnabled = false;
    AppLocalizations.rawKeysEnabled = false;
    await StorageService.saveRawKeys(false);

    final cachedLangs = await StorageService.getEnabledLanguages();
    if (cachedLangs != null && cachedLangs.isNotEmpty) {
      _availableLanguages = cachedLangs.where((m) => (m['code'] ?? '') != 'none').map((m) {
        final code = m['code'] ?? '';
        final standard = AppLocalizations.supportedLanguages.firstWhere(
          (l) => l.code == code,
          orElse: () => AppLanguage(code: code, name: code, label: code.toUpperCase(), flag: '🌐'),
        );
        return AppLanguage(
          code: code,
          name: (m['name'] != null && m['name']!.isNotEmpty) ? m['name']! : standard.name,
          label: (m['label'] != null && m['label']!.isNotEmpty) ? m['label']! : standard.label,
          flag: (m['flag'] != null && m['flag']!.isNotEmpty) ? m['flag']! : standard.flag,
        );
      }).toList();
    }

    final saved = await StorageService.getLanguage();
    if (saved != null && saved != 'none' && _isSupported(saved)) {
      _languageCode = saved;
    } else {
      _languageCode = 'en';
      await StorageService.saveLanguage('en');
    }
    notifyListeners();
    // Fetch live languages configured on backend in background without blocking app startup
    fetchRemoteLanguages();
  }

  Future<void> fetchRemoteLanguages() async {
    if (!kIsWeb && Platform.environment.containsKey('FLUTTER_TEST')) {
      return;
    }
    try {
      final res = await ApiService.get('languages').timeout(const Duration(seconds: 4));
      if (res is Map<String, dynamic> && res.containsKey('languages')) {
        final rawList = res['languages'] as List;
        final list = rawList.map((item) {
          final m = item as Map<String, dynamic>;
          return AppLanguage(
            code: m['code'].toString(),
            name: m['name'].toString(),
            label: m['label']?.toString() ?? m['code'].toString().toUpperCase(),
            flag: m['flag']?.toString() ?? '🌐',
          );
        }).toList();

        if (list.isNotEmpty) {
          _availableLanguages = list;
          await StorageService.saveEnabledLanguages(list.map((l) => {
            'code': l.code,
            'name': l.name,
            'label': l.label,
            'flag': l.flag,
          }).toList());
          notifyListeners();
        }
      }
    } catch (_) {
      // Gracefully keep current/fallback list when offline
    }
  }

  Future<void> setRawKeys(bool enabled) async {
    _rawKeysEnabled = enabled;
    AppLocalizations.rawKeysEnabled = enabled;
    await StorageService.saveRawKeys(enabled);
    if (!enabled && (_languageCode == 'none' || _languageCode.isEmpty)) {
      _languageCode = 'en';
      await StorageService.saveLanguage('en');
    }
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    if (code == 'none' || !_isSupported(code)) return;
    _rawKeysEnabled = false;
    AppLocalizations.rawKeysEnabled = false;
    await StorageService.saveRawKeys(false);
    _languageCode = code;
    await StorageService.saveLanguage(code);
    notifyListeners();
  }

  bool _isSupported(String code) {
    if (code == 'none') return false;
    final clean = code.toLowerCase();
    if (clean == 'cn' || clean == 'zh' || clean == 'jp' || clean == 'ja' || clean == 'ba' || clean == 'bs' || clean == 'si' || clean == 'sl') return true;
    if (_availableLanguages.any((l) => l.code == code)) return true;
    return AppLocalizations.supportedLanguages.any((l) => l.code == code);
  }
}
