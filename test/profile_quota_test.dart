import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deeds_app/l10n/app_localizations.dart';
import 'package:deeds_app/models/user.dart';
import 'package:deeds_app/providers/auth_provider.dart';
import 'package:deeds_app/providers/locale_provider.dart';
import 'package:deeds_app/providers/theme_provider.dart';
import 'package:deeds_app/screens/profile/profile_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppLocalizations.preload('en');
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('ProfileScreen renders My Items with published and used quota and no subtitle', (tester) async {
    final authProvider = AuthProvider();
    final themeProvider = ThemeProvider();
    final localeProvider = LocaleProvider();

    final testUser = User(
      id: 3,
      nickname: 'Lenker',
      totalItems: 7,
      publishedItems: 7,
      uploadCount: 7,
      uploadLimit: 16,
    );

    // Set current user
    authProvider.setUserForTesting(testUser);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authProvider),
          ChangeNotifierProvider.value(value: themeProvider),
          ChangeNotifierProvider.value(value: localeProvider),
        ],
        child: const MaterialApp(
          locale: Locale('en'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: ProfileScreen(),
        ),
      ),
    );

    await tester.pumpAndSettle();

    // Verify Title has "My Items 7 published, 7/16 used"
    expect(find.text('My Items 7 published, 7/16 used'), findsOneWidget);

    // Verify "<number> Items in your account" does NOT exist
    expect(find.textContaining('in your account'), findsNothing);

    // Verify "0 Blocked Users" tile is present
    expect(find.text('0 Blocked Users'), findsOneWidget);
    expect(find.byIcon(Icons.block), findsOneWidget);

    // Verify "My Watchlist 0/10" tile is present
    expect(find.text('My Watchlist 0/10'), findsOneWidget);
  });
}
