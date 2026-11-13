import 'utils/http_overrides.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';
import 'config/api_config.dart';
import 'l10n/app_localizations.dart';
import 'providers/auth_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/theme_provider.dart';
import 'screens/splash_screen.dart';
import 'services/storage_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  setupHttpOverrides();

  final savedApiUrl = await StorageService.getApiBaseUrl();
  if (savedApiUrl != null && savedApiUrl.isNotEmpty) {
    ApiConfig.baseUrl = savedApiUrl;
  }

  final themeProvider = ThemeProvider();
  await themeProvider.init();

  final localeProvider = LocaleProvider();
  await localeProvider.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: localeProvider),
      ],
      child: const DeedsApp(),
    ),
  );
}

class DeedsApp extends StatelessWidget {
  const DeedsApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final localeProvider = Provider.of<LocaleProvider>(context);
    final authProvider = Provider.of<AuthProvider>(context);
    final hasUnread = authProvider.unreadMessagesCount > 0;

    // Primary Brand Indigo
    const primaryIndigo = Color(0xFF4F46E5);

    final lightTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryIndigo,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF0F172A),
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: hasUnread ? const Color(0xFFDC2626) : Colors.transparent,
          statusBarIconBrightness: hasUnread ? Brightness.light : Brightness.dark,
          statusBarBrightness: hasUnread ? Brightness.dark : Brightness.light,
        ),
      ),
      cardTheme: const CardThemeData(
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        indicatorColor: primaryIndigo.withValues(alpha: 0.15),
      ),
    );

    final darkTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      primaryColor: const Color(0xFF818CF8),
      colorScheme: ColorScheme.fromSeed(
        seedColor: primaryIndigo,
        brightness: Brightness.dark,
      ).copyWith(
        primary: const Color(0xFF818CF8),
      ),
      scaffoldBackgroundColor: const Color(0xFF0B1120),
      appBarTheme: AppBarTheme(
        backgroundColor: const Color(0xFF111827),
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: hasUnread ? const Color(0xFFDC2626) : Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
      ),
      cardTheme: const CardThemeData(
        color: Color(0xFF1E293B),
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: const Color(0xFF111827),
        indicatorColor: primaryIndigo.withValues(alpha: 0.3),
      ),
    );

    return MaterialApp(
      key: ValueKey('deeds_app_${localeProvider.languageCode}_${localeProvider.isRawKeysEnabled}'),
      title: 'deeds',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeProvider.themeMode,
      locale: localeProvider.locale,
      supportedLocales: {
        const Locale('en'),
        const Locale('de'),
        const Locale('it'),
        const Locale('fr'),
        const Locale('hr'),
        const Locale('zh', 'CN'),
        const Locale('zh'),
        const Locale('bs', 'BA'),
        const Locale('bs'),
        const Locale('sl', 'SI'),
        const Locale('sl'),
        ...localeProvider.availableLanguages.map((l) => LocaleProvider.toFlutterLocale(l.code)),
      }.toList(),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        if (locale == null || locale.languageCode == 'none') return const Locale('en');
        for (final supported in supportedLocales) {
          if (supported.languageCode == locale.languageCode &&
              (locale.countryCode == null || supported.countryCode == locale.countryCode)) {
            return supported;
          }
        }
        for (final supported in supportedLocales) {
          if (supported.languageCode == locale.languageCode) {
            return supported;
          }
        }
        return locale;
      },
      home: const SplashScreen(),
      builder: (context, child) {
        return Builder(
          builder: (innerContext) {
            final auth = Provider.of<AuthProvider>(innerContext);
            final theme = Provider.of<ThemeProvider>(innerContext);
            final isDarkMode = theme.isDarkMode;
            final hasUnreadMessages = auth.unreadMessagesCount > 0;
            final mediaQuery = MediaQuery.maybeOf(innerContext);
            final topSafePadding = mediaQuery?.padding.top ?? 0.0;

            final systemStyle = SystemUiOverlayStyle(
              statusBarColor: hasUnreadMessages ? const Color(0xFFDC2626) : Colors.transparent,
              statusBarIconBrightness: hasUnreadMessages ? Brightness.light : (isDarkMode ? Brightness.light : Brightness.dark),
              statusBarBrightness: hasUnreadMessages ? Brightness.dark : (isDarkMode ? Brightness.dark : Brightness.light),
              systemNavigationBarColor: isDarkMode ? const Color(0xFF111827) : Colors.white,
              systemNavigationBarIconBrightness: isDarkMode ? Brightness.light : Brightness.dark,
            );

            SystemChrome.setSystemUIOverlayStyle(systemStyle);

            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: systemStyle,
              child: Stack(
                children: [
                  if (child != null) child,
                  if (hasUnreadMessages && topSafePadding > 0)
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      height: topSafePadding,
                      child: IgnorePointer(
                        child: Container(
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
