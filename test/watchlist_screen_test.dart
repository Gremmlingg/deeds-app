import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:deeds_app/l10n/app_localizations.dart';
import 'package:deeds_app/screens/items/watchlist_screen.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await AppLocalizations.preload('en');
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('WatchlistScreen renders title with 0/10 and has no text in empty pane', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        locale: Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: WatchlistScreen(),
      ),
    );

    await tester.pumpAndSettle();

    // Verify Title has "My Watchlist 0/10"
    expect(find.text('My Watchlist 0/10'), findsOneWidget);

    // Verify all old placeholder text has been removed
    expect(find.textContaining('Your watchlist is currently empty'), findsNothing);
    expect(find.textContaining('Bookmark'), findsNothing);
    expect(find.textContaining('Back to Home'), findsNothing);
  });
}

