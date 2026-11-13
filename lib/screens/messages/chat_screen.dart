import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/message.dart';
import '../../providers/auth_provider.dart';
import '../../services/captcha_service.dart';
import '../../services/message_service.dart';
import '../../widgets/legal_helper.dart';

class ChatScreen extends StatefulWidget {
  final int otherUserId;
  final String otherNickname;
  final String? otherAvatarUrl;
  final int? attachedItemId;
  final bool isDeleted;
  final bool isSupport;

  const ChatScreen({
    super.key,
    required this.otherUserId,
    required this.otherNickname,
    this.otherAvatarUrl,
    this.attachedItemId,
    this.isDeleted = false,
    this.isSupport = false,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final List<ChatMessage> _messages = [];
  final Set<int> _unreadMessageIds = {};
  final _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  Timer? _pollTimer;
  Timer? _deleteConfirmTimer;
  int? _pendingDeleteMessageId;
  bool _isLoading = true;
  bool _isSending = false;
  late bool _isDeleted;
  late String _displayNickname;
  late bool _isSupport;
  bool _isBlockedByMe = false;
  bool _isBlockedByOther = false;
  bool _canBlock = true;

  CaptchaChallenge? _supportCaptcha;
  bool _isLoadingCaptcha = false;
  final _captchaController = TextEditingController();

  bool get canBlockUser => _canBlock && widget.otherNickname.toLowerCase() != 'admin' && !_isDeleted && !_isSupport;

  @override
  void initState() {
    super.initState();
    _isDeleted = widget.isDeleted ||
        widget.otherNickname == 'Deleted User' ||
        widget.otherNickname == 'Gelöschter Benutzer';
    _displayNickname = widget.otherNickname;
    _isSupport = widget.isSupport;
    _textController.addListener(_onTextChanged);
    _captchaController.addListener(_onTextChanged);
    if (_isSupport) {
      _loadSupportCaptcha();
    }
    _fetchMessages();
    _pollTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (mounted) {
        _fetchMessages(silent: true);
      }
    });
  }

  void _onTextChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _loadSupportCaptcha() async {
    setState(() {
      _isLoadingCaptcha = true;
      _captchaController.clear();
    });
    try {
      final challenge = await CaptchaService.fetchCaptcha();
      if (!mounted) return;
      setState(() {
        _supportCaptcha = challenge;
        _isLoadingCaptcha = false;
      });
    } catch (_) {
      if (mounted) setState(() => _isLoadingCaptcha = false);
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _deleteConfirmTimer?.cancel();
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _captchaController.removeListener(_onTextChanged);
    _captchaController.dispose();
    _scrollController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Provider.of<AuthProvider>(context, listen: false).refreshUnreadCount();
      }
    });
    super.dispose();
  }

  Future<void> _fetchMessages({bool silent = false}) async {
    if (!silent && _messages.isEmpty) {
      setState(() => _isLoading = true);
    }
    try {
      final data = await MessageService.getThreadData(widget.otherUserId);
      final list = data['messages'] as List<ChatMessage>;
      final freshNick = data['other_nickname'] as String? ?? '';
      final isDel = data['is_deleted'] == true ||
          freshNick == 'Deleted User' ||
          freshNick == 'Gelöschter Benutzer' ||
          (mounted && freshNick == context.tr('messages.deleted_user')) ||
          _isDeleted;
      final freshNickDisplay = freshNick.isNotEmpty ? freshNick : _displayNickname;
      final isBlockedByMe = data['is_blocked_by_me'] == true;
      final isBlockedByOther = data['is_blocked_by_other'] == true;
      final canBlock = data['can_block'] == true;
      final isSupportFresh = data['is_support'] == true;

      if (mounted) {
        final previousCount = _messages.length;
        for (final m in list) {
          if (!m.isOutgoing && !m.isRead) {
            _unreadMessageIds.add(m.id);
          }
        }
        final shouldLoadCaptcha = isSupportFresh && !_isSupport;
        setState(() {
          if (isDel) {
            _isDeleted = true;
          }
          if (freshNickDisplay.isNotEmpty) {
            _displayNickname = freshNickDisplay;
          }
          _isBlockedByMe = isBlockedByMe;
          _isBlockedByOther = isBlockedByOther;
          _canBlock = canBlock;
          if (isSupportFresh) {
            _isSupport = true;
          }
          _messages.clear();
          _messages.addAll(list);
          _isLoading = false;
        });
        if (shouldLoadCaptcha) {
          _loadSupportCaptcha();
        }
        if (list.length > previousCount) {
          _scrollToBottom();
        }
      }
    } catch (_) {
      if (mounted && !silent) setState(() => _isLoading = false);
    }
  }

  Widget _buildUserCard(ThemeData theme, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: isDark ? const Color(0xFF334155) : theme.primaryColor.withValues(alpha: 0.2),
            backgroundImage: (!_isDeleted && widget.otherAvatarUrl != null && widget.otherAvatarUrl!.isNotEmpty)
                ? NetworkImage(widget.otherAvatarUrl!)
                : null,
            child: (_isDeleted || widget.otherAvatarUrl == null || widget.otherAvatarUrl!.isEmpty)
                ? (_isDeleted
                    ? Icon(Icons.person_off_outlined, size: 20, color: isDark ? Colors.white70 : Colors.black54)
                    : Text(
                        _displayNickname.isNotEmpty ? _displayNickname[0].toUpperCase() : 'U',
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
              _displayNickname,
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

  Future<void> _confirmDeleteChat() async {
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
        content: _buildUserCard(theme, isDark),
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
        await MessageService.clearThread(widget.otherUserId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.tr('messages.chat_cleared_success')),
              duration: const Duration(seconds: 2),
            ),
          );
          Navigator.of(context).pop(true);
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to delete chat: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _confirmBlockUser() async {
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
          context.tr('profile.btn_block'),
          style: const TextStyle(
            color: Color(0xFFDC2626),
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: _buildUserCard(theme, isDark),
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
              context.tr('profile.btn_block'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await MessageService.blockUser(widget.otherUserId);
        if (mounted) {
          setState(() => _isBlockedByMe = true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(context.tr('profile.user_blocked', {'name': _displayNickname})),
              duration: const Duration(seconds: 2),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to block user: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  Future<void> _unblockUser() async {
    try {
      await MessageService.unblockUser(widget.otherUserId);
      if (mounted) {
        setState(() => _isBlockedByMe = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('profile.user_unblocked')),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to unblock user: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  bool get _canSend {
    if (_isSending || _isDeleted) return false;
    final text = _textController.text.trim();
    if (text.isEmpty || text.length > 100) return false;
    if (_isSupport) {
      final captcha = _captchaController.text.trim();
      return captcha.length >= 4 && _supportCaptcha != null;
    }
    return true;
  }

  Future<void> _sendMessage() async {
    final text = _textController.text.trim();
    if (!_canSend || _isDeleted) return;

    final captchaText = _captchaController.text.trim();
    final captchaToken = _supportCaptcha?.token;

    _textController.clear();
    _captchaController.clear();
    setState(() => _isSending = true);

    try {
      final msg = await MessageService.sendMessage(
        receiverId: widget.otherUserId,
        message: text,
        imageId: widget.attachedItemId,
        captchaToken: _isSupport ? captchaToken : null,
        captcha: _isSupport ? captchaText : null,
      );

      setState(() {
        _messages.add(msg);
        _isSending = false;
      });
      if (_isSupport) {
        _loadSupportCaptcha();
      }
      _scrollToBottom();
    } catch (e) {
      if (mounted) {
        setState(() => _isSending = false);
        if (_isSupport) {
          _loadSupportCaptcha();
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to send message: $e')),
        );
      }
    }
  }

  void _handleDeleteMessageTap(ChatMessage msg) {
    if (_pendingDeleteMessageId == msg.id) {
      // Second deliberate tap: confirm deletion!
      _deleteConfirmTimer?.cancel();
      _deleteConfirmTimer = null;
      setState(() {
        _pendingDeleteMessageId = null;
      });
      _deleteMessage(msg);
    } else {
      // First tap: prompt with "Confirm?" inline and start 4.5s auto-revert timer (matching PWA)
      _deleteConfirmTimer?.cancel();
      setState(() {
        _pendingDeleteMessageId = msg.id;
      });
      _deleteConfirmTimer = Timer(const Duration(milliseconds: 4500), () {
        if (mounted && _pendingDeleteMessageId == msg.id) {
          setState(() {
            _pendingDeleteMessageId = null;
          });
        }
      });
    }
  }

  Future<void> _deleteMessage(ChatMessage msg) async {
    try {
      await MessageService.deleteMessage(msg.id);
      if (mounted) {
        setState(() {
          _messages.removeWhere((m) => m.id == msg.id);
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.tr('messages.msg_deleted')),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to delete message: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            CircleAvatar(
              radius: 16,
              backgroundColor: isDark ? const Color(0xFF334155) : theme.primaryColor.withValues(alpha: 0.2),
              backgroundImage: (!_isDeleted && widget.otherAvatarUrl != null && widget.otherAvatarUrl!.isNotEmpty)
                  ? NetworkImage(widget.otherAvatarUrl!)
                  : null,
              child: (_isDeleted || widget.otherAvatarUrl == null || widget.otherAvatarUrl!.isEmpty)
                  ? (_isDeleted
                      ? Icon(Icons.person_off_outlined, size: 18, color: isDark ? Colors.white70 : Colors.black54)
                      : Text(
                          _displayNickname.isNotEmpty ? _displayNickname[0].toUpperCase() : 'U',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : theme.primaryColor,
                          ),
                        ))
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isDeleted
                        ? context.tr('messages.deleted_user')
                        : (_isSupport ? context.tr('contact.btn_contact_admin_short') : _displayNickname),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  if (_isDeleted)
                    Text(
                      context.tr('messages.deleted_account_badge'),
                      style: TextStyle(fontSize: 11, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                    ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Options',
            onSelected: (val) {
              if (val == 'delete_chat') {
                _confirmDeleteChat();
              } else if (val == 'block_user') {
                _confirmBlockUser();
              } else if (val == 'unblock_user') {
                _unblockUser();
              }
            },
            itemBuilder: (ctx) => [
              if (_isBlockedByMe)
                PopupMenuItem(
                  value: 'unblock_user',
                  child: Row(
                    children: [
                      const Icon(Icons.lock_open, color: Color(0xFF10B981), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        context.tr('profile.btn_unblock'),
                        style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                )
              else if (canBlockUser)
                PopupMenuItem(
                  value: 'block_user',
                  child: Row(
                    children: [
                      const Icon(Icons.block, color: Color(0xFFDC2626), size: 20),
                      const SizedBox(width: 8),
                      Text(
                        context.tr('profile.btn_block'),
                        style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              PopupMenuItem(
                value: 'delete_chat',
                child: Row(
                  children: [
                    const Icon(Icons.delete_outline, color: Color(0xFFDC2626), size: 20),
                    const SizedBox(width: 8),
                    Text(
                      context.tr('common.delete'),
                      style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Messages List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                context.tr('messages.start_convo_title', {'name': _displayNickname}),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        itemCount: _messages.length,
                        itemBuilder: (ctx, idx) {
                          final msg = _messages[idx];
                          final isMe = msg.isOutgoing;
                          final isUnread = !isMe && (_unreadMessageIds.contains(msg.id) || !msg.isRead);
                          final canRecall = msg.isRecallable;

                          return Align(
                            alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                            child: GestureDetector(
                              onLongPress: isMe
                                  ? (canRecall
                                      ? () => _handleDeleteMessageTap(msg)
                                      : () {
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(context.tr('messages.recall_time_exceeded')),
                                              duration: const Duration(seconds: 2),
                                            ),
                                          );
                                        })
                                  : null,
                              child: Container(
                              margin: const EdgeInsets.only(bottom: 8),
                              constraints: BoxConstraints(
                                maxWidth: MediaQuery.of(context).size.width * 0.75,
                              ),
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: isMe
                                    ? theme.primaryColor
                                    : (isDark ? const Color(0xFF1F2937) : Colors.grey[200]),
                                border: isUnread
                                    ? Border.all(color: const Color(0xFFDC2626), width: 1.5)
                                    : (isDark ? Border.all(color: const Color(0xFF334155), width: 1) : null),
                                borderRadius: BorderRadius.circular(16).copyWith(
                                  bottomRight: isMe ? const Radius.circular(2) : const Radius.circular(16),
                                  bottomLeft: !isMe ? const Radius.circular(2) : const Radius.circular(16),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment:
                                    isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                                children: [
                                  if (isUnread) ...[
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      margin: const EdgeInsets.only(bottom: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFDC2626),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 6,
                                            height: 6,
                                            decoration: const BoxDecoration(
                                              color: Colors.white,
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            context.tr('messages.new_badge'),
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 9,
                                              fontWeight: FontWeight.bold,
                                              letterSpacing: 0.5,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  if (msg.attachment != null) ...[
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      margin: const EdgeInsets.only(bottom: 6),
                                      decoration: BoxDecoration(
                                        color: Colors.black26,
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(Icons.photo, size: 14, color: Colors.white70),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              msg.attachment!.title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Colors.white, fontSize: 12),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                  Text(
                                    msg.message,
                                    style: TextStyle(
                                      color: isMe
                                          ? Colors.white
                                          : (isDark ? Colors.white : Colors.black87),
                                      fontSize: 14,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (isUnread) ...[
                                        Container(
                                          width: 6,
                                          height: 6,
                                          margin: const EdgeInsets.only(right: 4),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFFDC2626),
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                      ],
                                      Text(
                                        msg.createdAt.length >= 16 ? msg.createdAt.substring(11, 16) : '',
                                        style: TextStyle(
                                          color: isMe
                                              ? Colors.white70
                                              : (isDark ? Colors.grey[400] : Colors.grey[500]),
                                          fontSize: 10,
                                        ),
                                      ),
                                      if (canRecall) ...[
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () => _handleDeleteMessageTap(msg),
                                          borderRadius: BorderRadius.circular(4),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  _pendingDeleteMessageId == msg.id
                                                      ? Icons.help_outline
                                                      : Icons.delete_outline,
                                                  size: 13,
                                                  color: _pendingDeleteMessageId == msg.id
                                                      ? const Color(0xFFDC2626)
                                                      : (isMe ? Colors.white70 : const Color(0xFFDC2626)),
                                                ),
                                                const SizedBox(width: 2),
                                                Text(
                                                  _pendingDeleteMessageId == msg.id
                                                      ? context.tr('messages.btn_confirm_delete')
                                                      : context.tr('common.delete'),
                                                  style: TextStyle(
                                                    color: _pendingDeleteMessageId == msg.id
                                                        ? const Color(0xFFDC2626)
                                                        : (isMe ? Colors.white70 : const Color(0xFFDC2626)),
                                                    fontSize: 10,
                                                    fontWeight: _pendingDeleteMessageId == msg.id
                                                        ? FontWeight.bold
                                                        : FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          );
                        },
                      ),
          ),

          // Safety Warning Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              border: Border(
                top: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                bottom: BorderSide(color: isDark ? const Color(0xFF334155) : Colors.grey[200]!),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Text('🛡️', style: TextStyle(fontSize: 18)),
                const SizedBox(width: 10),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 13,
                        color: isDark ? Colors.grey[200] : const Color(0xFF334155),
                        height: 1.35,
                      ),
                      children: [
                        TextSpan(
                          text: context.tr('messages.safety_warning'),
                        ),
                        const TextSpan(text: ' '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.baseline,
                          baseline: TextBaseline.alphabetic,
                          child: GestureDetector(
                            onTap: () => LegalHelper.showTerms(context),
                            child: Text(
                              '${context.tr('legal.terms_title')} →',
                              style: TextStyle(
                                fontSize: 13,
                                color: isDark ? const Color(0xFF60A5FA) : theme.primaryColor,
                                decoration: TextDecoration.underline,
                                decorationColor: isDark ? const Color(0xFF60A5FA) : theme.primaryColor,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Message Composer or Blocked Notice or Account Deleted Notice
          if (_isBlockedByMe)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              child: SafeArea(
                child: Row(
                  children: [
                    const Icon(Icons.block, color: Color(0xFFDC2626), size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'You have blocked $_displayNickname',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: _unblockUser,
                      child: Text(
                        context.tr('profile.btn_unblock'),
                        style: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (_isBlockedByOther)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              child: SafeArea(
                child: Row(
                  children: [
                    const Icon(Icons.block, color: Colors.grey, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'This user has blocked communications with you.',
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.grey[300] : Colors.grey[700],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (_isDeleted)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              child: SafeArea(
                child: Center(
                  child: Text(
                    context.tr('messages.account_deleted_title'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                    ),
                  ),
                ),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8.0),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF111827) : Colors.white,
                border: Border(top: BorderSide(color: isDark ? const Color(0xFF1F2937) : Colors.grey[200]!)),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _textController,
                            maxLength: 100,
                            maxLines: null,
                            keyboardType: TextInputType.multiline,
                            textInputAction: TextInputAction.send,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(100),
                            ],
                            buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                            decoration: InputDecoration(
                              hintText: context.tr('messages.ph_write_message', {'name': _displayNickname}),
                              hintStyle: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600]),
                              fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                              filled: true,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide(color: isDark ? const Color(0xFF818CF8) : theme.primaryColor, width: 1.5),
                              ),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            ),
                            onSubmitted: (_) {
                              if (_canSend) _sendMessage();
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              backgroundColor: _canSend
                                  ? theme.primaryColor
                                  : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                              child: IconButton(
                                tooltip: context.tr('common.send'),
                                icon: _isSending
                                    ? const SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                      )
                                    : Icon(
                                        Icons.send,
                                        color: _canSend
                                            ? Colors.white
                                            : (isDark ? Colors.white38 : Colors.grey[500]),
                                        size: 18,
                                      ),
                                onPressed: _canSend ? _sendMessage : null,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${_textController.text.length}/100',
                              style: TextStyle(
                                fontSize: 10,
                                color: _textController.text.length >= 100
                                    ? Colors.red
                                    : (isDark ? Colors.grey[400] : Colors.grey[600]),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (_isSupport) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              height: 46,
                              width: 148,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFFCBD5E1)),
                              ),
                              child: _isLoadingCaptcha
                                  ? const Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                                  : (_supportCaptcha != null && _supportCaptcha!.svg.isNotEmpty)
                                      ? ClipRRect(
                                          borderRadius: BorderRadius.circular(6),
                                          child: SvgPicture.string(
                                            _supportCaptcha!.svg,
                                            fit: BoxFit.contain,
                                          ),
                                        )
                                      : IconButton(
                                          icon: const Icon(Icons.refresh, size: 18),
                                          onPressed: _loadSupportCaptcha,
                                        ),
                            ),
                            const SizedBox(width: 6),
                            IconButton(
                              icon: const Icon(Icons.refresh, size: 20),
                              tooltip: context.tr('auth.captcha_refresh'),
                              visualDensity: VisualDensity.compact,
                              onPressed: _loadSupportCaptcha,
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 115,
                              height: 46,
                              child: TextField(
                                controller: _captchaController,
                                textCapitalization: TextCapitalization.characters,
                                textAlign: TextAlign.center,
                                textAlignVertical: TextAlignVertical.center,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, letterSpacing: 0.8),
                                maxLength: 10,
                                buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                                decoration: InputDecoration(
                                  hintText: context.tr('auth.placeholder_captcha_code'),
                                  hintStyle: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: isDark ? Colors.grey[400] : Colors.grey[500]),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF0F172A) : Colors.white,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6),
                                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6),
                                    borderSide: BorderSide(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6),
                                    borderSide: BorderSide(color: theme.primaryColor),
                                  ),
                                ),
                                onSubmitted: (_) {
                                  if (_canSend) _sendMessage();
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
