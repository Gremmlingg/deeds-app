import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/auth_provider.dart';
import '../../providers/locale_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/profile_service.dart';
import '../../widgets/language_selector_sheet.dart';
import '../../widgets/legal_helper.dart';
import '../home/home_screen.dart';
import '../items/my_items_screen.dart';
import '../items/watchlist_screen.dart';
import 'blocked_users_screen.dart';
import 'edit_profile_screen.dart';
import 'two_factor_manage_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<AuthProvider>(context, listen: false).refreshUser();
      }
    });
  }

  Future<void> _exportAllUploads() async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.tr('profile.export_sub'))),
    );
    try {
      final savedPath = await ProfileService.exportAllUploads();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ZIP archive saved to: ${savedPath.split('/').last}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Export failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('nav.logout')),
        content: const Text('Are you sure you want to log out of your account?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (!mounted || confirmed != true) return;
    final auth = Provider.of<AuthProvider>(context, listen: false);
    await auth.logout();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
      (route) => false,
    );
  }

  Future<void> _editProfile() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const EditProfileScreen()),
    );
    if (!mounted) return;
    Provider.of<AuthProvider>(context, listen: false).refreshUser();
  }

  Future<void> _openMyItems() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const MyItemsScreen()),
    );
    if (!mounted) return;
    Provider.of<AuthProvider>(context, listen: false).refreshUser();
  }

  Future<void> _openWatchlist() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const WatchlistScreen()),
    );
    if (!mounted) return;
    Provider.of<AuthProvider>(context, listen: false).refreshUser();
  }

  Future<void> _openBlockedUsers() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const BlockedUsersScreen()),
    );
    if (!mounted) return;
    Provider.of<AuthProvider>(context, listen: false).refreshUser();
  }

  @override
  Widget build(BuildContext context) {
    final auth = Provider.of<AuthProvider>(context);
    final themeProvider = Provider.of<ThemeProvider>(context);
    final user = auth.currentUser;
    final isDark = themeProvider.isDarkMode;

    if (user == null) {
      return const Center(child: Text('No active profile.'));
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          user.nickname.isNotEmpty ? user.nickname : context.tr('nav.profile'),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.language),
            tooltip: context.tr('nav.change_lang'),
            onPressed: () => LanguageSelectorSheet.show(context),
          ),
          IconButton(
            icon: Icon(themeProvider.isDarkMode ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            tooltip: context.tr('nav.toggle_theme'),
            onPressed: () => themeProvider.toggleTheme(),
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: context.tr('common.edit'),
            onPressed: _editProfile,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () => Provider.of<AuthProvider>(context, listen: false).refreshUser(),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20.0),
          child: Column(
          children: [
            // User Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF24324A) : Colors.grey[200]!,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: isDark ? const Color(0xFF334155) : Theme.of(context).primaryColor.withValues(alpha: 0.2),
                    backgroundImage: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                        ? NetworkImage(user.avatarUrl!)
                        : null,
                    child: (user.avatarUrl == null || user.avatarUrl!.isEmpty)
                        ? Text(
                            user.nickname.isNotEmpty ? user.nickname[0].toUpperCase() : 'U',
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Theme.of(context).primaryColor,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        user.nickname,
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      if (user.isAdmin) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.orange),
                          ),
                          child: const Text(
                            'ADMIN',
                            style: TextStyle(
                              color: Colors.orange,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (user.locationString.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      user.locationString,
                      style: TextStyle(fontSize: 13, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Settings & Preferences List
            Material(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(16),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? const Color(0xFF24324A) : Colors.grey[200]!,
                  ),
                ),
                child: Column(
                children: [
                  // My Items Link
                  Builder(
                    builder: (ctx) {
                      final limitStr = (user.uploadLimit != null && user.uploadLimit! > 0)
                          ? '${user.uploadLimit}'
                          : '${user.uploadCount}';
                      final quotaBadge = context.tr('dashboard.quota_badge', {
                        'published': user.publishedItems,
                        'current': user.uploadCount,
                        'limit': limitStr,
                      });
                      return ListTile(
                        leading: Icon(
                          Icons.collections_bookmark_outlined,
                          color: Theme.of(context).primaryColor,
                        ),
                        title: Text(
                          '${context.tr('nav.my_items')} $quotaBadge',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _openMyItems,
                      );
                    },
                  ),
                  const Divider(height: 1),

                  // My Watchlist Link
                  ListTile(
                    leading: const Icon(
                      Icons.star_border,
                      color: Color(0xFFFBBF24),
                    ),
                    title: Text(
                      '${context.tr('dashboard.watchlist_title')} ${user.watchlistCount}/${user.watchlistLimit}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openWatchlist,
                  ),
                  const Divider(height: 1),

                  // Blocked Users Link
                  ListTile(
                    leading: const Icon(
                      Icons.block,
                      color: Colors.redAccent,
                    ),
                    title: Text(
                      context.tr('profile.blocked_users_count', {'count': user.blockedUsersCount.toString()}),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openBlockedUsers,
                  ),
                  const Divider(height: 1),


                  // Account Data Export Tile
                  ListTile(
                    leading: const Icon(
                      Icons.download_for_offline_outlined,
                      color: Colors.teal,
                    ),
                    title: Text(context.tr('profile.export_heading'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    trailing: const Icon(Icons.download),
                    onTap: _exportAllUploads,
                  ),
                  const Divider(height: 1),

                  // Theme Switcher
                  SwitchListTile(
                    title: Text(context.tr('common.dark_theme')),
                    subtitle: Text(isDark ? context.tr('common.enabled') : context.tr('common.light_mode_enabled')),
                    secondary: Icon(
                      isDark ? Icons.dark_mode : Icons.light_mode,
                      color: Theme.of(context).primaryColor,
                    ),
                    value: isDark,
                    onChanged: (val) {
                      themeProvider.toggleTheme();
                    },
                  ),
                  const Divider(height: 1),

                  // Language Switcher Tile
                  Consumer<LocaleProvider>(
                    builder: (ctx, locProvider, _) {
                      final current = locProvider.currentLanguage;
                      return ListTile(
                        leading: const Icon(Icons.language, color: Colors.blueAccent),
                        title: Text(context.tr('nav.change_lang')),
                        subtitle: Text('${current.flag} ${current.name} (${current.label})'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => LanguageSelectorSheet.show(context),
                      );
                    },
                  ),
                  const Divider(height: 1),

                  // 2FA Status Tile
                  ListTile(
                    leading: Icon(
                      Icons.security,
                      color: user.twoFactorEnabled ? Colors.green : (isDark ? Colors.grey[400] : Colors.grey),
                    ),
                    title: Text(context.tr('auth.2fa_manage_page_title')),
                    subtitle: Text(
                      user.twoFactorEnabled
                          ? context.tr('common.enabled')
                          : context.tr('auth.2fa_status_disabled'),
                      style: TextStyle(
                        color: user.twoFactorEnabled ? Colors.green : (isDark ? Colors.grey[400] : Colors.grey[600]),
                        fontSize: 12,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const TwoFactorManageScreen()),
                      );
                    },
                  ),
                  const Divider(height: 1),

                  // Terms of Use
                  ListTile(
                    leading: Icon(
                      Icons.description_outlined,
                      color: isDark ? const Color(0xFF818CF8) : Theme.of(context).primaryColor,
                    ),
                    title: Text(context.tr('legal.terms_title')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => LegalHelper.openLegalPage(context, context.tr('legal.terms_title'), '/legal/terms'),
                  ),
                  const Divider(height: 1),

                  // Imprint
                  ListTile(
                    leading: Icon(
                      Icons.gavel_outlined,
                      color: isDark ? const Color(0xFF818CF8) : Theme.of(context).primaryColor,
                    ),
                    title: Text(context.tr('legal.imprint_title')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => LegalHelper.openLegalPage(context, context.tr('legal.imprint_title'), '/legal/imprint'),
                  ),
                  const Divider(height: 1),

                  // Privacy Policy
                  ListTile(
                    leading: Icon(
                      Icons.privacy_tip_outlined,
                      color: isDark ? const Color(0xFF818CF8) : Theme.of(context).primaryColor,
                    ),
                    title: Text(context.tr('legal.privacy_title')),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => LegalHelper.openLegalPage(context, context.tr('legal.privacy_title'), '/legal/privacy'),
                  ),
                ],
              ),
            ),
            ),
            const SizedBox(height: 24),

            // Logout Button
            OutlinedButton.icon(
              icon: const Icon(Icons.logout, color: Colors.redAccent),
              label: Text(context.tr('nav.logout'), style: const TextStyle(color: Colors.redAccent)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
                minimumSize: const Size(double.infinity, 50),
                side: const BorderSide(color: Colors.redAccent),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: _confirmLogout,
            ),
          ],
        ),
      ),
    ),
  );
}
}
