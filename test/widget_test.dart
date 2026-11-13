import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:deeds_app/main.dart';
import 'package:deeds_app/providers/auth_provider.dart';
import 'package:deeds_app/providers/locale_provider.dart';
import 'package:deeds_app/providers/theme_provider.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    final themeProvider = ThemeProvider();
    final authProvider = AuthProvider();
    final localeProvider = LocaleProvider();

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

    // Initial frame displays splash/loading
    expect(find.byType(DeedsApp), findsOneWidget);
  });
}
