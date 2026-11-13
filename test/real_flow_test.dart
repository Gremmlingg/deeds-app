import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deeds_app/main.dart';
import 'package:deeds_app/providers/auth_provider.dart';
import 'package:deeds_app/providers/locale_provider.dart';
import 'package:deeds_app/providers/theme_provider.dart';
import 'package:deeds_app/models/superitem.dart';
import 'package:deeds_app/widgets/language_selector_sheet.dart';

import 'dart:convert';
import 'package:deeds_app/l10n/app_localizations.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppLocalizations.preload('en');
    await AppLocalizations.preload('de');
    SharedPreferences.setMockInitialValues({
      'cached_enabled_languages': jsonEncode([
        {'code': 'en', 'name': 'English', 'label': 'EN', 'flag': '🇬🇧'},
        {'code': 'de', 'name': 'Deutsch', 'label': 'DE', 'flag': '🇩🇪'},
      ]),
    });
  });

  testWidgets('Test DeedsApp flow when changing language from sheet', (WidgetTester tester) async {
    final themeProvider = ThemeProvider();
    final localeProvider = LocaleProvider();
    await localeProvider.init();
    final authProvider = AuthProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: themeProvider),
          ChangeNotifierProvider.value(value: localeProvider),
        ],
        child: const DeedsApp(),
      ),
    );

    // Initial pump (SplashScreen)
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 1));

    // Tap the language icon on LoginScreen
    final langButton = find.byIcon(Icons.language);
    expect(langButton, findsOneWidget);
    await tester.tap(langButton);
    await tester.pumpAndSettle();

    // LanguageSelectorSheet should now be visible
    expect(find.byType(LanguageSelectorSheet), findsOneWidget);

    // Verify only English and Deutsch are available
    expect(localeProvider.availableLanguages.any((l) => l.code == 'en'), isTrue);
    expect(localeProvider.availableLanguages.any((l) => l.code == 'de'), isTrue);
    expect(localeProvider.availableLanguages.any((l) => l.code == 'ja'), isFalse);
    expect(localeProvider.availableLanguages.any((l) => l.code == 'jp'), isFalse);

    // Find Deutsch
    final germanItem = find.text('Deutsch');
    expect(germanItem, findsOneWidget);

    // Tap Deutsch
    await tester.tap(germanItem);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    // Sheet should be dismissed!
    expect(find.byType(LanguageSelectorSheet), findsNothing, reason: 'LanguageSelectorSheet should be dismissed');
    expect(localeProvider.languageCode, 'de');

    final carSuperitem = Superitem(id: 1, slug: 'car', name: 'Car', icon: '🚗');
    final bikeSuperitem = Superitem(id: 2, slug: 'motorbike', name: 'Motorbike', icon: '🏍️');

    // Verify German translations
    final deContext = tester.element(find.byIcon(Icons.language));
    expect(carSuperitem.localizedName(deContext), 'Auto');
    expect(bikeSuperitem.localizedName(deContext), 'Motorrad');

    // Test toggling Raw Keys mode
    await localeProvider.setRawKeys(true);
    await tester.pumpAndSettle();

    expect(localeProvider.isRawKeysEnabled, isTrue);

    // Context should now yield raw keys
    final rawContext = tester.element(find.byIcon(Icons.language));
    expect(rawContext.tr('nav.my_items'), 'nav.my_items');
    expect(rawContext.tr('home.no_superitems_title'), 'home.no_superitems_title');
    expect(carSuperitem.localizedName(rawContext), 'superitem.car');

    // Toggle raw keys OFF
    await localeProvider.setRawKeys(false);
    await tester.pumpAndSettle();

    expect(localeProvider.isRawKeysEnabled, isFalse);
    final restoredContext = tester.element(find.byIcon(Icons.language));
    expect(carSuperitem.localizedName(restoredContext), 'Auto');

    // Switch back to English
    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();

    final englishItem = find.text('English');
    expect(englishItem, findsOneWidget);
    await tester.tap(englishItem);
    await tester.pumpAndSettle();

    expect(localeProvider.languageCode, 'en');
    final enContext = tester.element(find.byIcon(Icons.language));
    expect(carSuperitem.localizedName(enContext), 'Car');
  });

  testWidgets('Test DeedsApp flow when changing language to Chinese (cn)', (WidgetTester tester) async {
    await AppLocalizations.preload('cn');
    SharedPreferences.setMockInitialValues({
      'cached_enabled_languages': jsonEncode([
        {'code': 'en', 'name': 'English', 'label': 'EN', 'flag': '🇬🇧'},
        {'code': 'cn', 'name': '中国人', 'label': 'CN', 'flag': '🇨🇳'},
      ]),
    });

    final themeProvider = ThemeProvider();
    final localeProvider = LocaleProvider();
    await localeProvider.init();
    final authProvider = AuthProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: themeProvider),
          ChangeNotifierProvider.value(value: localeProvider),
        ],
        child: const DeedsApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap language icon
    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();

    final chineseItem = find.text('中国人');
    expect(chineseItem, findsOneWidget);

    await tester.tap(chineseItem);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(localeProvider.languageCode, 'cn');
    expect(localeProvider.locale, const Locale('zh', 'CN'));

    final context = tester.element(find.byIcon(Icons.language));
    expect(context.tr('auth.link_download_apk'), equals('下载 APK'));
  });


  testWidgets('Test DeedsApp flow when changing language to Bosnian (ba)', (WidgetTester tester) async {
    await AppLocalizations.preload('ba');
    SharedPreferences.setMockInitialValues({
      'cached_enabled_languages': jsonEncode([
        {'code': 'en', 'name': 'English', 'label': 'EN', 'flag': '🇬🇧'},
        {'code': 'ba', 'name': 'Bosnia', 'label': 'BA', 'flag': '🇧🇦'},
      ]),
    });

    final themeProvider = ThemeProvider();
    final localeProvider = LocaleProvider();
    await localeProvider.init();
    final authProvider = AuthProvider();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: themeProvider),
          ChangeNotifierProvider.value(value: localeProvider),
        ],
        child: const DeedsApp(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap language icon
    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();

    final bosnianItem = find.text('Bosnia');
    expect(bosnianItem, findsOneWidget);

    await tester.tap(bosnianItem);
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pumpAndSettle();

    expect(localeProvider.languageCode, 'ba');
    expect(localeProvider.locale, const Locale('bs', 'BA'));

    final context = tester.element(find.byIcon(Icons.language));
    expect(context.tr('admin.manage_settings'), equals('Postavke'));
  });

}
