import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../auth/login_screen.dart';
import '../auth/register_screen.dart';
import '../items/item_list_screen.dart';
import '../items/my_items_screen.dart';
import '../messages/threads_screen.dart';
import '../profile/profile_screen.dart';
import '../../config/api_config.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/legal_helper.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  final GlobalKey<ItemListScreenState> _itemListKey = GlobalKey<ItemListScreenState>();
  final GlobalKey<MyItemsScreenState> _myItemsKey = GlobalKey<MyItemsScreenState>();
  final GlobalKey<ThreadsScreenState> _threadsKey = GlobalKey<ThreadsScreenState>();

  late final List<Widget> _screens;
  Timer? _unreadPollTimer;

  @override
  void initState() {
    super.initState();
    _screens = [
      ItemListScreen(key: _itemListKey),
      MyItemsScreen(key: _myItemsKey),
      ThreadsScreen(key: _threadsKey),
      const ProfileScreen(),
    ];

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        if (auth.isAuthenticated) {
          auth.refreshUser();
        }
      }
    });

    _unreadPollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) {
        final auth = Provider.of<AuthProvider>(context, listen: false);
        if (auth.isAuthenticated) {
          auth.refreshUser();
        }
      }
    });
  }

  @override
  void dispose() {
    _unreadPollTimer?.cancel();
    super.dispose();
  }

  void _showDocsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            const Text('📖 '),
            Text(context.tr('common.docs')),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${context.tr('home.welcome_guest_title')}\n${context.tr('home.welcome_guest_desc')}',
                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              ),
              const SizedBox(height: 12),
              Text(
                'API & Web Portal:\n${ApiConfig.serverRoot}',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const Divider(height: 24),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text(context.tr('legal.terms_title')),
                onTap: () {
                  Navigator.pop(ctx);
                  LegalHelper.openLegalPage(context, context.tr('legal.terms_title'), '/legal/terms');
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.privacy_tip_outlined),
                title: Text(context.tr('legal.privacy_title')),
                onTap: () {
                  Navigator.pop(ctx);
                  LegalHelper.openLegalPage(context, context.tr('legal.privacy_title'), '/legal/privacy');
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.info_outline),
                title: Text(context.tr('legal.imprint_title')),
                onTap: () {
                  Navigator.pop(ctx);
                  LegalHelper.openLegalPage(context, context.tr('legal.imprint_title'), '/legal/imprint');
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(context.tr('common.cancel')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;
    final unreadCount = auth.unreadMessagesCount;
    final hasUnread = unreadCount > 0;
    final effectiveIndex = auth.isAuthenticated ? _currentIndex : 0;

    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: hasUnread ? const Color(0xFFDC2626) : Colors.transparent,
      statusBarIconBrightness: hasUnread ? Brightness.light : (isDark ? Brightness.light : Brightness.dark),
      statusBarBrightness: hasUnread ? Brightness.dark : (isDark ? Brightness.dark : Brightness.light),
      systemNavigationBarColor: isDark ? const Color(0xFF111827) : Colors.white,
      systemNavigationBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
    );
    SystemChrome.setSystemUIOverlayStyle(overlayStyle);

    return Scaffold(
      body: IndexedStack(
        index: effectiveIndex,
        children: _screens,
      ),
      bottomNavigationBar: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: NavigationBar(
          selectedIndex: auth.isAuthenticated ? _currentIndex : 0,
          onDestinationSelected: (idx) {
            if (!auth.isAuthenticated) {
              if (idx == 0) {
                _itemListKey.currentState?.refreshData();
                setState(() => _currentIndex = 0);
              } else if (idx == 1) {
                _showDocsDialog(context);
              } else if (idx == 2) {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const LoginScreen()),
                );
              } else if (idx == 3) {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const RegisterScreen()),
                );
              }
              return;
            }

            if (idx == 0 && _currentIndex != 0) {
              _itemListKey.currentState?.refreshData();
            } else if (idx == 1 && _currentIndex != 1) {
              _myItemsKey.currentState?.refreshData();
            } else if (idx == 2) {
              Provider.of<AuthProvider>(context, listen: false).refreshUnreadCount();
            } else if (idx == 3) {
              Provider.of<AuthProvider>(context, listen: false).refreshUser();
            }
            setState(() => _currentIndex = idx);
          },
          destinations: auth.isAuthenticated
              ? [
                  NavigationDestination(
                    icon: const Icon(Icons.explore_outlined),
                    selectedIcon: const Icon(Icons.explore),
                    label: context.tr('nav.home'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.collections_bookmark_outlined),
                    selectedIcon: const Icon(Icons.collections_bookmark),
                    label: context.tr('nav.my_items'),
                  ),
                  NavigationDestination(
                    icon: Badge(
                      isLabelVisible: unreadCount > 0,
                      backgroundColor: const Color(0xFFDC2626),
                      label: Text(
                        '$unreadCount',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                      child: const Icon(Icons.chat_bubble_outline),
                    ),
                    selectedIcon: Badge(
                      isLabelVisible: unreadCount > 0,
                      backgroundColor: const Color(0xFFDC2626),
                      label: Text(
                        '$unreadCount',
                        style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                      ),
                      child: const Icon(Icons.chat_bubble),
                    ),
                    label: context.tr('nav.messages'),
                  ),
                  Builder(
                    builder: (ctx) {
                      final a = Provider.of<AuthProvider>(ctx);
                      final user = a.currentUser;
                      final nickname = user?.nickname;
                      return NavigationDestination(
                        icon: const Icon(Icons.person_outline),
                        selectedIcon: const Icon(Icons.person),
                        label: (nickname != null && nickname.isNotEmpty)
                            ? nickname
                            : context.tr('nav.profile'),
                      );
                    },
                  ),
                ]
              : [
                  NavigationDestination(
                    icon: const Icon(Icons.explore_outlined),
                    selectedIcon: const Icon(Icons.explore),
                    label: context.tr('nav.home'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.menu_book_outlined),
                    selectedIcon: const Icon(Icons.menu_book),
                    label: context.tr('common.docs'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.login_outlined),
                    selectedIcon: const Icon(Icons.login),
                    label: context.tr('nav.login'),
                  ),
                  NavigationDestination(
                    icon: const Icon(Icons.person_add_outlined),
                    selectedIcon: const Icon(Icons.person_add),
                    label: context.tr('nav.register'),
                  ),
                ],
        ),
      ),
    );
  }
}
