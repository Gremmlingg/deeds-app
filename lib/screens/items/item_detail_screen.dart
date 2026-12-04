import 'package:url_launcher/url_launcher.dart';
import '../../widgets/app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../l10n/app_localizations.dart';
import '../../models/item.dart';
import '../../providers/auth_provider.dart';
import '../../services/item_service.dart';
import '../../services/share_service.dart';
import '../auth/login_screen.dart';
import '../messages/chat_screen.dart';
import 'edit_item_screen.dart';
import '../../widgets/report_item_dialog.dart';

class ItemDetailScreen extends StatefulWidget {
  final int itemId;
  final List<Item>? items;
  final int? initialIndex;
  final String? superitem;
  final String? searchQuery;
  final int? currentPage;
  final int? totalPages;
  final int? totalCount;
  final int perPage;
  final bool? mine;

  const ItemDetailScreen({
    super.key,
    required this.itemId,
    this.items,
    this.initialIndex,
    this.superitem,
    this.searchQuery,
    this.currentPage,
    this.totalPages,
    this.totalCount,
    this.perPage = 6,
    this.mine,
  });

  @override
  State<ItemDetailScreen> createState() => _ItemDetailScreenState();
}

class _ItemDetailScreenState extends State<ItemDetailScreen> {
  Item? _item;
  late int _activeItemId;
  late int _currentItemIndex;
  late List<Item> _items;
  late int _firstLoadedPage;
  late int _lastLoadedPage;
  late int _totalPages;
  late int _totalCount;
  late int _perPage;
  bool _isLoading = true;
  bool _isLoadingMore = false;
  String? _error;
  int _currentImageIndex = 0;
  final PageController _pageController = PageController();

  int get _globalItemNumber =>
      ((_firstLoadedPage - 1) * _perPage) + _currentItemIndex + 1;

  int get _displayTotal =>
      (_totalCount > 0) ? _totalCount : _items.length;

  bool get _hasMultipleItems =>
      _items.length > 1 || _totalPages > 1;

  @override
  void initState() {
    super.initState();
    _items = List<Item>.from(widget.items ?? []);
    _firstLoadedPage = widget.currentPage ?? 1;
    _lastLoadedPage = widget.currentPage ?? 1;
    _totalPages = widget.totalPages ?? 1;
    _perPage = widget.perPage > 0 ? widget.perPage : 6;
    _totalCount = widget.totalCount ?? _items.length;
    if (_totalCount < _items.length) {
      _totalCount = _items.length;
    }

    _currentItemIndex = widget.initialIndex ??
        (_items.indexWhere((g) => g.id == widget.itemId));
    if (_currentItemIndex < 0) _currentItemIndex = 0;

    if (_items.isNotEmpty) {
      _activeItemId = _items[_currentItemIndex].id;
      _item = _items[_currentItemIndex];
    } else {
      _activeItemId = widget.itemId;
    }

    _fetchDetails();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _fetchDetails([int? targetId]) async {
    final id = targetId ?? _activeItemId;
    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final g = await ItemService.getItem(id);
      if (!mounted) return;
      setState(() {
        _item = g;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  void _goToItemIndex(int newIndex) {
    if (newIndex < 0 || newIndex >= _items.length) return;
    setState(() {
      _currentItemIndex = newIndex;
      _activeItemId = _items[newIndex].id;
      _item = _items[newIndex];
      _currentImageIndex = 0;
    });
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    _fetchDetails(_activeItemId);
  }

  Future<void> _nextItem() async {
    if (_currentItemIndex < _items.length - 1) {
      _goToItemIndex(_currentItemIndex + 1);
      // Prefetch next page if within 2 items from current loaded end
      if (_currentItemIndex >= _items.length - 2 &&
          _lastLoadedPage < _totalPages &&
          !_isLoadingMore) {
        _fetchNextPage(autoAdvance: false);
      }
    } else if (_lastLoadedPage < _totalPages) {
      // Reached the end of currently loaded page! Fetch next page and advance.
      await _fetchNextPage(autoAdvance: true);
    }
  }

  Future<void> _prevItem() async {
    if (_currentItemIndex > 0) {
      _goToItemIndex(_currentItemIndex - 1);
      // Prefetch previous page if within 1 item from loaded start
      if (_currentItemIndex <= 1 &&
          _firstLoadedPage > 1 &&
          !_isLoadingMore) {
        _fetchPrevPage(autoAdvance: false);
      }
    } else if (_firstLoadedPage > 1) {
      // Reached the start of currently loaded items! Fetch previous page and advance.
      await _fetchPrevPage(autoAdvance: true);
    }
  }

  Future<void> _fetchNextPage({bool autoAdvance = false}) async {
    if (_isLoadingMore || _lastLoadedPage >= _totalPages) return;
    setState(() => _isLoadingMore = true);

    try {
      final nextPage = _lastLoadedPage + 1;
      final res = await ItemService.getItems(
        superitem: widget.superitem,
        search: widget.searchQuery,
        mine: widget.mine,
        page: nextPage,
        limit: _perPage,
      );

      if (!mounted) return;

      if (res.items.isNotEmpty) {
        setState(() {
          _lastLoadedPage = nextPage;
          _totalPages = res.totalPages;
          _totalCount = res.total;
          _items.addAll(res.items);
          _isLoadingMore = false;
        });

        if (autoAdvance) {
          _goToItemIndex(_currentItemIndex + 1);
        }
      } else {
        setState(() => _isLoadingMore = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load next items: $e')),
      );
    }
  }

  Future<void> _fetchPrevPage({bool autoAdvance = false}) async {
    if (_isLoadingMore || _firstLoadedPage <= 1) return;
    setState(() => _isLoadingMore = true);

    try {
      final prevPage = _firstLoadedPage - 1;
      final res = await ItemService.getItems(
        superitem: widget.superitem,
        search: widget.searchQuery,
        mine: widget.mine,
        page: prevPage,
        limit: _perPage,
      );

      if (!mounted) return;

      if (res.items.isNotEmpty) {
        final countAdded = res.items.length;
        setState(() {
          _firstLoadedPage = prevPage;
          _totalPages = res.totalPages;
          _totalCount = res.total;
          _items.insertAll(0, res.items);
          _currentItemIndex += countAdded;
          _isLoadingMore = false;
        });

        if (autoAdvance) {
          _goToItemIndex(_currentItemIndex - 1);
        }
      } else {
        setState(() => _isLoadingMore = false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoadingMore = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to load previous items: $e')),
      );
    }
  }

  Future<void> _shareCurrentItem() async {
    if (_item == null) return;
    final itemTitle = _item!.title;
    final shareUrl = '${ApiConfig.serverRoot}/item_details.php?id=$_activeItemId';
    final shareText = '$itemTitle\n$shareUrl';

    final success = await ShareService.share(
      text: shareText,
      subject: itemTitle,
    );

    if (mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('common.copied')),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _toggleWatchlist() async {
    final auth = Provider.of<AuthProvider>(context, listen: false);
    if (!auth.isAuthenticated) {
      Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
      return;
    }
    final item = _item;
    if (item == null) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final nowIn = await ItemService.toggleWatchlist(item.id);
      if (mounted) {
        setState(() {
          _item = item.copyWith(inWatchlist: nowIn);
        });
        messenger.showSnackBar(
          SnackBar(
            content: Text(nowIn ? context.tr('upload.added_to_watchlist') : context.tr('upload.removed_from_watchlist')),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(content: Text('Watchlist error: $e')),
        );
      }
    }
  }


  Future<void> _toggleAdminPublish() async {
    if (_item == null) return;
    final isPublished = _item!.isPublished;
    final confirmKey = isPublished ? 'admin.recall_confirm' : 'admin.publish_confirm';
    final actionLabel = isPublished ? context.tr('common.recall') : context.tr('common.publish');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(actionLabel),
        content: Text(context.tr(confirmKey)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isPublished ? Colors.orange : Colors.green,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(actionLabel, style: const TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await ItemService.updatePublishStatus(_activeItemId, !isPublished);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isPublished
                ? 'Upload recalled from public view.'
                : 'Upload published to public view.'),
            backgroundColor: isPublished ? Colors.orange : Colors.green,
          ),
        );
        _fetchDetails();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Action failed: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }


  void _showFullSizeImage(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.black,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                minScale: 0.5,
                maxScale: 4.0,
                child: AppNetworkImage(
                  imageUrl: url,
                  fit: BoxFit.contain,
                  errorWidget: const Center(
                    child: Icon(Icons.broken_image, color: Colors.white, size: 64),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 40,
              right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                tooltip: context.tr('upload.btn_close_edit'),
                onPressed: () => Navigator.pop(ctx),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionToolbar(
    BuildContext context,
    Item item,
    bool isDark,
    bool isAdmin,
    String activeImageUrl,
  ) {
    final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final bgCol = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: bgCol,
        border: Border(
          bottom: BorderSide(color: borderCol),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Line 1: Social & Utility (Share, Watchlist, Full Size, Report)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // Share Button (Icon only)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: _shareCurrentItem,
                  child: const Icon(Icons.share_outlined, size: 18),
                ),
                const SizedBox(width: 8),

                // Watchlist Button (Star Icon only)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: _toggleWatchlist,
                  child: Icon(
                    item.inWatchlist ? Icons.star : Icons.star_border,
                    size: 18,
                    color: item.inWatchlist ? const Color(0xFFFBBF24) : null,
                  ),
                ),
                const SizedBox(width: 8),

                // View Full Size Button (Icon only)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _showFullSizeImage(activeImageUrl),
                  child: const Icon(Icons.fullscreen, size: 18),
                ),

                // Report Button for Non-Owners (Text only, no icon)
                if (!item.canEdit) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      visualDensity: VisualDensity.compact,
                      foregroundColor: const Color(0xFFDC2626),
                      side: const BorderSide(color: Color(0xFFFECACA)),
                    ),
                    onPressed: () => ReportItemDialog.show(
                      context,
                      itemId: item.id,
                      itemTitle: item.title,
                    ),
                    child: Text(
                      context.tr('moderation.btn_report'),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Line 2: Navigation & Primary Actions (Navigator, Edit for Owner, Admin)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // Item Navigator
                if (_hasMultipleItems) ...[
                  Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: borderCol),
                      borderRadius: BorderRadius.circular(8),
                      color: isDark ? const Color(0xFF0F172A) : Colors.white,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.chevron_left, size: 18),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          constraints: const BoxConstraints(),
                          tooltip: 'Previous Item',
                          onPressed: ((_currentItemIndex > 0 || _firstLoadedPage > 1) && !_isLoadingMore)
                              ? _prevItem
                              : null,
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: _isLoadingMore
                              ? const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : Text(
                                  '$_globalItemNumber / $_displayTotal',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.chevron_right, size: 18),
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          constraints: const BoxConstraints(),
                          tooltip: 'Next Item',
                          onPressed: ((_currentItemIndex < _items.length - 1 || _lastLoadedPage < _totalPages) && !_isLoadingMore)
                              ? _nextItem
                              : null,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                ],

                // Edit Item (for owner / canEdit)
                if (item.canEdit) ...[
                  ElevatedButton.icon(
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: Text(
                      context.tr('common.edit') != 'common.edit'
                          ? context.tr('common.edit')
                          : 'Edit',
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () async {
                      final nav = Navigator.of(context);
                      final updated = await nav.push<dynamic>(
                        MaterialPageRoute(
                          builder: (_) => EditItemScreen(item: item),
                        ),
                      );
                      if (updated == 'deleted') {
                        if (mounted) {
                          nav.pop(true);
                        }
                      } else if (updated == true) {
                        _fetchDetails();
                      }
                    },
                  ),
                  const SizedBox(width: 8),
                ],

                // Admin Recall / Publish button
                if (isAdmin) ...[
                  IconButton(
                    icon: Icon(
                      item.isPublished ? Icons.unpublished_outlined : Icons.publish_outlined,
                      size: 20,
                      color: item.isPublished ? Colors.orangeAccent : Colors.greenAccent,
                    ),
                    tooltip: item.isPublished
                        ? context.tr('common.recall')
                        : context.tr('common.publish'),
                    onPressed: _toggleAdminPublish,
                  ),
                  const SizedBox(width: 4),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentUser = Provider.of<AuthProvider>(context, listen: false).currentUser;
    final isAdmin = currentUser?.isAdmin == true;

    if (_isLoading && _item == null) {
      return Scaffold(
        appBar: AppBar(elevation: 0),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_error != null && _item == null) {
      return Scaffold(
        appBar: AppBar(elevation: 0),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: Colors.red),
              const SizedBox(height: 12),
              Text(_error ?? context.tr('upload.err_not_found')),
              const SizedBox(height: 12),
              ElevatedButton(onPressed: _fetchDetails, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    final item = _item!;
    final images = item.images.isNotEmpty ? item.images : [];
    final activeImageUrl = images.isNotEmpty
        ? images[_currentImageIndex.clamp(0, images.length - 1)].url
        : item.coverImageUrl;

    return Scaffold(
      appBar: AppBar(
        title: Text(item.title, maxLines: 1, overflow: TextOverflow.ellipsis),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: context.tr('upload.btn_share'),
            onPressed: _shareCurrentItem,
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onHorizontalDragEnd: (details) {
          if (!_hasMultipleItems) return;
          if (details.primaryVelocity != null) {
            if (details.primaryVelocity! < -250) {
              // Swiped Left -> Next Item
              final canGoNext = (_currentItemIndex < _items.length - 1) ||
                  (_lastLoadedPage < _totalPages);
              if (canGoNext && !_isLoadingMore) {
                _nextItem();
              }
            } else if (details.primaryVelocity! > 250) {
              // Swiped Right -> Previous Item
              final canGoPrev = (_currentItemIndex > 0) || (_firstLoadedPage > 1);
              if (canGoPrev && !_isLoadingMore) {
                _prevItem();
              }
            }
          }
        },
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_isLoading)
                const LinearProgressIndicator(minHeight: 2),

              // Action Toolbar (Share, Watchlist, Full Size, Report | Navigator, Edit, Admin)
              _buildActionToolbar(context, item, isDark, isAdmin, activeImageUrl),

              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Header Card: Title, Username, Published/Draft Tag & Subitems (matching PWA item-header-card)
                    Container(
                      key: const ValueKey('detail_header_card'),
                      width: double.infinity,
                      padding: const EdgeInsets.all(14.0),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Title
                          Text(
                            item.title,
                            style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              height: 1.25,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 8),

                          // Username & Published / Draft Tag
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 11,
                                    backgroundColor: isDark
                                        ? const Color(0xFF334155)
                                        : Theme.of(context).primaryColor.withValues(alpha: 0.15),
                                    backgroundImage: (item.authorAvatarUrl != null && item.authorAvatarUrl!.isNotEmpty)
                                        ? NetworkImage(item.authorAvatarUrl!)
                                        : null,
                                    child: (item.authorAvatarUrl == null || item.authorAvatarUrl!.isEmpty)
                                        ? Text(
                                            item.authorNickname.isNotEmpty
                                                ? item.authorNickname[0].toUpperCase()
                                                : 'U',
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.bold,
                                              color: isDark ? Colors.white : Theme.of(context).primaryColor,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    item.authorNickname,
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w700,
                                      color: isDark
                                          ? const Color(0xFF93C5FD)
                                          : Theme.of(context).primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: item.isPublished
                                      ? const Color(0xFF10B981).withValues(alpha: 0.15)
                                      : const Color(0xFF64748B).withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  item.isPublished
                                      ? context.tr('common.status_published')
                                      : context.tr('upload.status_draft'),
                                  style: TextStyle(
                                    color: item.isPublished
                                        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                                        : (isDark ? const Color(0xFFCBD5E1) : const Color(0xFF64748B)),
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          // Subitem Specifications (divided from header, caption before value, matching PWA)
                          if (item.subitems.isNotEmpty &&
                              item.subitems.any((s) => s.value.trim().isNotEmpty)) ...[
                            Container(
                              width: double.infinity,
                              margin: const EdgeInsets.only(top: 10),
                              padding: const EdgeInsets.only(top: 10),
                              decoration: BoxDecoration(
                                border: Border(
                                  top: BorderSide(
                                    color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                                  ),
                                ),
                              ),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: item.subitems
                                    .where((s) => s.value.trim().isNotEmpty)
                                    .map((s) {
                                  final isUrl = s.isUrl;
                                  final caption = s.localizedName(context);
                                  final valueText = isUrl ? '🔗 ${s.displayUrl}' : s.localizedValue(context);

                                  final pillWidget = Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                                        width: 0.9,
                                      ),
                                    ),
                                    child: Text.rich(
                                      TextSpan(
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
                                        ),
                                        children: [
                                          TextSpan(
                                            text: '$caption: ',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w500,
                                              color: isDark
                                                  ? const Color(0xFF94A3B8)
                                                  : const Color(0xFF64748B),
                                            ),
                                          ),
                                          TextSpan(
                                            text: valueText,
                                            style: TextStyle(
                                              fontWeight: FontWeight.w600,
                                              decoration: isUrl ? TextDecoration.underline : null,
                                              color: isUrl
                                                  ? (isDark
                                                      ? const Color(0xFF60A5FA)
                                                      : const Color(0xFF2563EB))
                                                  : (s.isBoolean
                                                      ? ((s.value == '1' ||
                                                              s.value.toLowerCase() == 'yes' ||
                                                              s.value.toLowerCase() == 'true')
                                                          ? (isDark
                                                              ? const Color(0xFF4ADE80)
                                                              : Colors.green[700])
                                                          : (isDark
                                                              ? Colors.grey[400]
                                                              : Colors.grey[600]))
                                                      : (isDark
                                                          ? const Color(0xFFF1F5F9)
                                                          : const Color(0xFF0F172A))),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );

                                  if (isUrl && s.value.trim().isNotEmpty) {
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(6),
                                      onTap: () async {
                                        String urlStr = s.value.trim();
                                        if (!urlStr.startsWith('http://') &&
                                            !urlStr.startsWith('https://')) {
                                          urlStr = 'https://$urlStr';
                                        }
                                        final uri = Uri.tryParse(urlStr);
                                        if (uri != null) {
                                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                                        }
                                      },
                                      child: pillWidget,
                                    );
                                  }
                                  return pillWidget;
                                }).toList(),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // 2. Image Viewer & Thumbnails (Full-width, Superitem top-left, Image counter bottom-right matching PWA)
                    if (images.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        key: const ValueKey('detail_image_area'),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.06),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              AspectRatio(
                                aspectRatio: 4 / 3,
                                child: PageView.builder(
                                  controller: _pageController,
                                  itemCount: images.length,
                                  onPageChanged: (idx) => setState(() => _currentImageIndex = idx),
                                  itemBuilder: (ctx, i) {
                                    return GestureDetector(
                                      onTap: () => _showFullSizeImage(images[i].url),
                                      child: Container(
                                        color: const Color(0xFF0F172A),
                                        child: AppNetworkImage(
                                          imageUrl: images[i].url,
                                          fallbackUrl: images[i].thumbnailUrl,
                                          fit: BoxFit.contain,
                                          errorWidget: const Center(
                                            child: Icon(Icons.broken_image, color: Colors.white30, size: 48),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),

                              // Superitem Pill Overlay (Top Left, matching PWA)
                              Positioned(
                                top: 10,
                                left: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    item.localizedSuperitem(context),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),

                              // Image Counter Badge (Bottom Right, matching PWA .item-counter-badge)
                              Positioned(
                                bottom: 10,
                                right: 10,
                                child: Container(
                                  key: const ValueKey('detail_image_counter'),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.25),
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(alpha: 0.3),
                                        blurRadius: 4,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    '${context.tr('common.image')} ${_currentImageIndex + 1} ${context.tr('upload.counter_of')} ${images.length}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),

                              // Navigation Arrows over image
                              if (images.length > 1) ...[
                                if (_currentImageIndex > 0)
                                  Positioned(
                                    left: 8,
                                    child: Material(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      shape: const CircleBorder(),
                                      child: IconButton(
                                        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(Icons.chevron_left, size: 22, color: Colors.white),
                                        onPressed: () {
                                          _pageController.previousPage(
                                            duration: const Duration(milliseconds: 250),
                                            curve: Curves.easeOut,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                if (_currentImageIndex < images.length - 1)
                                  Positioned(
                                    right: 8,
                                    child: Material(
                                      color: Colors.black.withValues(alpha: 0.45),
                                      shape: const CircleBorder(),
                                      child: IconButton(
                                        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
                                        padding: EdgeInsets.zero,
                                        icon: const Icon(Icons.chevron_right, size: 22, color: Colors.white),
                                        onPressed: () {
                                          _pageController.nextPage(
                                            duration: const Duration(milliseconds: 250),
                                            curve: Curves.easeOut,
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                              ],
                            ],
                          ),
                        ),
                      ),

                      // Image Selector Thumbnails Row with number badges (matching PWA .item-thumbs-row)
                      if (images.length > 1) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 56,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: images.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (ctx, idx) {
                              final isSelected = (_currentImageIndex == idx);
                              return GestureDetector(
                                onTap: () {
                                  setState(() => _currentImageIndex = idx);
                                  _pageController.animateToPage(
                                    idx,
                                    duration: const Duration(milliseconds: 250),
                                    curve: Curves.easeOut,
                                  );
                                },
                                child: Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected
                                          ? Theme.of(context).primaryColor
                                          : (isDark
                                              ? const Color(0xFF334155)
                                              : const Color(0xFFE2E8F0)),
                                      width: isSelected ? 2.5 : 1,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        AppNetworkImage(
                                          imageUrl: images[idx].thumbnailUrl,
                                          fallbackUrl: images[idx].url,
                                          fit: BoxFit.cover,
                                        ),
                                        Positioned(
                                          bottom: 2,
                                          right: 2,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: Colors.black.withValues(alpha: 0.72),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              '${idx + 1}',
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ] else if (item.coverImageUrl.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        key: const ValueKey('detail_image_area'),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(11),
                          child: Stack(
                            children: [
                              GestureDetector(
                                onTap: () => _showFullSizeImage(item.coverImageUrl),
                                child: AspectRatio(
                                  aspectRatio: 4 / 3,
                                  child: AppNetworkImage(
                                    imageUrl: item.coverImageUrl,
                                    fallbackUrl: item.thumbnailUrl,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    item.localizedSuperitem(context),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 10,
                                right: 10,
                                child: Container(
                                  key: const ValueKey('detail_image_counter'),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0F172A).withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  child: Text(
                                    '${context.tr('common.image')} 1 ${context.tr('upload.counter_of')} 1',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // 3. Description Card (Full-width bordered card matching PWA)
                    if (item.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Container(
                        key: const ValueKey('detail_description_card'),
                        width: double.infinity,
                        padding: const EdgeInsets.all(14.0),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('items.filter_desc'),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            SelectableText(
                              item.description.trim(),
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.55,
                                color: isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // 4. Contact / Send Message Card (for non-owners, matching PWA card style)
                    if (!item.canEdit) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14.0),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.authorNickname,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                            ),
                            ElevatedButton.icon(
                              icon: const Icon(Icons.chat_bubble_outline, size: 16),
                              label: Text(context.tr('common.send')),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              ),
                              onPressed: () {
                                final auth = Provider.of<AuthProvider>(context, listen: false);
                                if (!auth.isAuthenticated) {
                                  Navigator.push(context, MaterialPageRoute(builder: (_) => const LoginScreen()));
                                  return;
                                }
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                      otherUserId: item.userId,
                                      otherNickname: item.authorNickname,
                                      attachedItemId: item.id,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),

      bottomNavigationBar: null,
    );
  }
}
