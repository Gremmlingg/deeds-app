import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:deeds_app/l10n/app_localizations.dart';
import 'package:deeds_app/models/blocked_user.dart';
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

  test('BlockedUser model serialization', () {
    final json = {
      'id': 42,
      'nickname': 'Spammer123',
      'profile_photo': 'avatar42.jpg',
      'avatar_url': 'items/avatar42.jpg',
      'created_at': '2026-11-06 12:00:00',
    };
    final user = BlockedUser.fromJson(json);
    expect(user.id, 42);
    expect(user.nickname, 'Spammer123');
    expect(user.createdAt, '2026-11-06 12:00:00');
    expect(user.toJson()['id'], 42);
  });

  testWidgets('ProfileScreen shows correct blocked users count for user with blocked accounts', (tester) async {
    final authProvider = AuthProvider();
    final themeProvider = ThemeProvider();
    final localeProvider = LocaleProvider();

    final testUser = User(
      id: 5,
      nickname: 'TestUser',
      blockedUsersCount: 3,
    );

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

    expect(find.text('3 Blocked Users'), findsOneWidget);
    expect(find.byIcon(Icons.block), findsOneWidget);
  });
}

