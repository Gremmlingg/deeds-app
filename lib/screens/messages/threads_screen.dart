import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/message.dart';
import '../../providers/auth_provider.dart';
import '../../providers/theme_provider.dart';
import '../../services/message_service.dart';
import '../../widgets/language_selector_sheet.dart';
import 'chat_screen.dart';

class ThreadsScreen extends StatefulWidget {
  const ThreadsScreen({super.key});

  @override
  State<ThreadsScreen> createState() => ThreadsScreenState();
}

class ThreadsScreenState extends State<ThreadsScreen> {
  List<ConversationThread> _threads = [];
  bool _isLoading = true;
  String? _error;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    _fetchThreads();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) {
        _fetchThreads(silent: true);
      }
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> refreshData() => _fetchThreads(silent: false);

  Future<void> _fetchThreads({bool silent = false}) async {
    if (!silent && _threads.isEmpty) {
      setState(() {
        _isLoading = true;
        _error = null;
      });
    }

    try {
      final t = await MessageService.getThreads();
      if (mounted) {
        setState(() {
          _threads = t;
          _isLoading = false;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted && !silent) {
        setState(() {
          _error = e.toString();
          _isLoading = false;
        });
      }
    }
  }

  Widget _buildUserCard(ConversationThread thread, ThemeData theme, bool isDark) {
    final isDeleted = thread.isDeleted;
    final displayNickname = isDeleted
        ? context.tr('messages.deleted_user')
        : thread.otherNickname;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: isDark ? const Color(0xFF334155) : theme.primaryColor.withValues(alpha: 0.2),
            backgroundImage: (!isDeleted && thread.avatarUrl != null && thread.avatarUrl!.isNotEmpty)
                ? NetworkImage(thread.avatarUrl!)
                : null,
            child: (isDeleted || thread.avatarUrl == null || thread.avatarUrl!.isEmpty)
                ? (isDeleted
                    ? Icon(Icons.person_off_outlined, size: 20, color: isDark ? Colors.white70 : Colors.black54)
                    : Text(
                        displayNickname.isNotEmpty ? displayNickname[0].toUpperCase() : 'U',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : theme.primaryColor,
                        ),
                      ))
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              displayNickname,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteThread(ConversationThread thread) async {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        contentPadding: const EdgeInsets.symmetric(horizontal: 20),
        actionsPadding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
        title: Text(
          context.tr('messages.delete_chat_title'),
          style: const TextStyle(
            color: Color(0xFFDC2626),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: _buildUserCard(thread, theme, isDark),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(context.tr('common.cancel')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              context.tr('common.delete'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await MessageService.clearThread(thread.otherUserId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.tr('messages.chat_cleared_success')),
              duration: const Duration(seconds: 2),
            ),
          );
        }
        _fetchThreads();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Failed to delete chat: $e'),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    }
  }

  Future<void> _openSupportChat() async {
    try {
      final info = await MessageService.getSupportInfo();
      if (!mounted) return;
      if (info != null && info['id'] is int) {
        final adminId = info['id'] as int;
        final adminNick = info['nickname'] as String? ?? 'Support';
        final adminAvatar = info['avatar_url'] as String?;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              otherUserId: adminId,
              otherNickname: adminNick,
              otherAvatarUrl: adminAvatar,
              isSupport: true,
            ),
          ),
        ).then((_) {
          if (mounted) _fetchThreads(silent: true);
        });
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Support is currently unavailable.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to open Support: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final auth = Provider.of<AuthProvider>(context, listen: false);
    final isCurrentUserAdmin = auth.currentUser?.isAdmin == true;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('nav.messages'), style: const TextStyle(fontWeight: FontWeight.bold)),
        elevation: 0,
        actions: [
          if (!isCurrentUserAdmin)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 0),
                ),
                icon: const Icon(Icons.support_agent, size: 16),
                label: Text(
                  context.tr('contact.btn_contact_admin_short'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                ),
                onPressed: _openSupportChat,
              ),
            ),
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
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh conversations',
            onPressed: _fetchThreads,
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchThreads,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.grey),
              const SizedBox(height: 12),
              Text('Failed to load conversations: $_error'),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _fetchThreads, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    if (_threads.isEmpty) {
      return Center(
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(32.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('💬', style: TextStyle(fontSize: 54)),
              const SizedBox(height: 16),
              Text(
                context.tr('messages.no_threads_title'),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: _threads.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (ctx, idx) {
        final thread = _threads[idx];
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;
        final hasUnread = thread.unreadCount > 0;

        return Container(
          decoration: BoxDecoration(
            color: hasUnread
                ? (isDark ? const Color(0xFF241618) : const Color(0xFFFEF2F2))
                : Colors.transparent,
            border: Border(
              left: BorderSide(
                color: hasUnread ? const Color(0xFFDC2626) : Colors.transparent,
                width: 4,
              ),
            ),
          ),
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: Badge(
              isLabelVisible: hasUnread,
              backgroundColor: const Color(0xFFDC2626),
              label: Text(
                '${thread.unreadCount}',
                style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
              ),
              child: CircleAvatar(
                radius: 24,
                backgroundColor: hasUnread
                    ? (isDark ? const Color(0xFF991B1B) : const Color(0xFFFEE2E2))
                    : (isDark ? const Color(0xFF334155) : theme.primaryColor.withValues(alpha: 0.15)),
                backgroundImage: (!thread.isDeleted && thread.avatarUrl != null && thread.avatarUrl!.isNotEmpty)
                    ? NetworkImage(thread.avatarUrl!)
                    : null,
                child: (thread.isDeleted || thread.avatarUrl == null || thread.avatarUrl!.isEmpty)
                    ? (thread.isDeleted
                        ? Icon(Icons.person_off_outlined, size: 20, color: isDark ? Colors.white70 : Colors.black54)
                        : Text(
                            thread.otherNickname.isNotEmpty
                                ? thread.otherNickname[0].toUpperCase()
                                : 'U',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 18,
                              color: hasUnread
                                  ? (isDark ? Colors.white : const Color(0xFFDC2626))
                                  : (isDark ? Colors.white : theme.primaryColor),
                            ),
                          ))
                    : null,
              ),
            ),
            title: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      if (hasUnread) ...[
                        Container(
                          width: 8,
                          height: 8,
                          margin: const EdgeInsets.only(right: 6),
                          decoration: const BoxDecoration(
                            color: Color(0xFFDC2626),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                      Expanded(
                        child: Text(
                          thread.isDeleted
                              ? context.tr('messages.deleted_user')
                              : thread.otherNickname,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontWeight: hasUnread ? FontWeight.bold : FontWeight.w600,
                            color: hasUnread
                                ? (isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8))
                                : null,
                          ),
                        ),
                      ),
                      if (thread.isDeleted) ...[
                        const SizedBox(width: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            context.tr('messages.deleted_account_badge'),
                            style: TextStyle(
                              fontSize: 9,
                              color: isDark ? Colors.grey[300] : Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  thread.lastMessageTime.split(' ').first,
                  style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[500]),
                ),
              ],
            ),
            subtitle: Row(
              children: [
                Expanded(
                  child: Text(
                    thread.lastMessage,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: hasUnread
                          ? (isDark ? Colors.white : Colors.black87)
                          : (isDark ? Colors.grey[400] : Colors.grey[600]),
                      fontWeight: hasUnread ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ),
              ],
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (hasUnread) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFDC2626),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${thread.unreadCount} NEW',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert, size: 20, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                  tooltip: 'Options',
                  onSelected: (val) {
                    if (val == 'delete_thread') {
                      _confirmDeleteThread(thread);
                    }
                  },
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'delete_thread',
                      child: Row(
                        children: [
                          const Icon(Icons.delete_forever, color: Color(0xFFDC2626), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            context.tr('common.delete'),
                            style: const TextStyle(color: Color(0xFFDC2626)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            onLongPress: () => _confirmDeleteThread(thread),
            onTap: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    otherUserId: thread.otherUserId,
                    otherNickname: thread.otherNickname,
                    otherAvatarUrl: thread.avatarUrl,
                    isDeleted: thread.isDeleted,
                  ),
                ),
              );
              _fetchThreads();
            },
          ),
        );
      },
    );
  }
}
