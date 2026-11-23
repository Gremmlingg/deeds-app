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
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. Title
                    Text(
                      item.title,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: -0.3),
                    ),
                    const SizedBox(height: 8),

                    // 2. User and published or private
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 12,
                          backgroundColor: isDark ? const Color(0xFF334155) : Theme.of(context).primaryColor.withValues(alpha: 0.15),
                          backgroundImage: (item.authorAvatarUrl != null && item.authorAvatarUrl!.isNotEmpty)
                              ? NetworkImage(item.authorAvatarUrl!)
                              : null,
                          child: (item.authorAvatarUrl == null || item.authorAvatarUrl!.isEmpty)
                              ? Text(
                                  item.authorNickname.isNotEmpty ? item.authorNickname[0].toUpperCase() : 'U',
                                  style: TextStyle(
                                    fontSize: 11,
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
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                            color: isDark ? const Color(0xFF93C5FD) : Theme.of(context).primaryColor,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: item.isPublished
                                ? (isDark ? const Color(0xFF065F46) : const Color(0xFFD1FAE5))
                                : (isDark ? const Color(0xFF78350F) : const Color(0xFFFEF3C7)),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: item.isPublished
                                  ? (isDark ? const Color(0xFF10B981) : const Color(0xFF6EE7B7))
                                  : (isDark ? const Color(0xFFF59E0B) : const Color(0xFFFCD34D)),
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            item.isPublished
                                ? context.tr('common.status_published')
                                : context.tr('upload.status_draft'),
                            style: TextStyle(
                              color: item.isPublished
                                  ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46))
                                  : (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E)),
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),

                    // 3. Subitem Values
                    if (item.subitems.isNotEmpty && item.subitems.any((s) => s.value.trim().isNotEmpty)) ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: item.subitems.where((s) => s.value.trim().isNotEmpty).map((s) {
                          final isUrl = s.isUrl;
                          final pillWidget = Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                                width: 0.8,
                              ),
                            ),
                            child: RichText(
                              text: TextSpan(
                                style: TextStyle(
                                  fontSize: 12,
                                  color: isDark ? Colors.white : Colors.black87,
                                ),
                                children: [
                                  TextSpan(
                                    text: '${context.tr('subitem.${s.fieldKey}') != 'subitem.${s.fieldKey}' ? context.tr('subitem.${s.fieldKey}') : s.name}: ',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF475569),
                                    ),
                                  ),
                                  TextSpan(
                                    text: s.localizedValue(context),
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      decoration: isUrl ? TextDecoration.underline : null,
                                      color: isUrl
                                          ? (isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB))
                                          : (s.isBoolean
                                              ? ((s.value == '1' || s.value.toLowerCase() == 'yes')
                                                  ? (isDark ? const Color(0xFF4ADE80) : Colors.green[700])
                                                  : (isDark ? Colors.grey[400] : Colors.grey[600]))
                                              : (isDark ? const Color(0xFF93C5FD) : const Color(0xFF1D4ED8))),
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
                                if (!urlStr.startsWith('http://') && !urlStr.startsWith('https://')) {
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
                    ],

                    // 4. Image and image selector (with superitem tag integrated onto picture without UTF-8 Icon)
                    const SizedBox(height: 14),
                    if (images.isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            AspectRatio(
                              aspectRatio: 16 / 10,
                              child: PageView.builder(
                                controller: _pageController,
                                itemCount: images.length,
                                onPageChanged: (idx) => setState(() => _currentImageIndex = idx),
                                itemBuilder: (ctx, i) {
                                  return GestureDetector(
                                    onTap: () => _showFullSizeImage(images[i].url),
                                    child: Container(
                                      color: Colors.black,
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
                            // Superitem Pill Overlay (Top Left - matching PWA layout without UTF-8 icon)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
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
                            // Counter Badge (Top Right)
                            if (images.length > 1)
                              Positioned(
                                top: 8,
                                right: 8,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.65),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Text(
                                    '${context.tr('common.image')} ${_currentImageIndex + 1} ${context.tr('upload.counter_of')} ${images.length}',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              ),
                            // Navigation Arrows over image
                            if (images.length > 1) ...[
                              if (_currentImageIndex > 0)
                                Positioned(
                                  left: 4,
                                  child: IconButton(
                                    icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Colors.white70),
                                    onPressed: () {
                                      _pageController.previousPage(
                                        duration: const Duration(milliseconds: 250),
                                        curve: Curves.easeOut,
                                      );
                                    },
                                  ),
                                ),
                              if (_currentImageIndex < images.length - 1)
                                Positioned(
                                  right: 4,
                                  child: IconButton(
                                    icon: const Icon(Icons.arrow_forward_ios, size: 20, color: Colors.white70),
                                    onPressed: () {
                                      _pageController.nextPage(
                                        duration: const Duration(milliseconds: 250),
                                        curve: Curves.easeOut,
                                      );
                                    },
                                  ),
                                ),
                            ],
                          ],
                        ),
                      ),
                      // Image Selector Thumbnails Row below main image
                      if (images.length > 1) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 52,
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
                                  width: 52,
                                  height: 52,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected
                                          ? Theme.of(context).primaryColor
                                          : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                      width: isSelected ? 2.5 : 1,
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(6),
                                    child: AppNetworkImage(
                                      imageUrl: images[idx].thumbnailUrl,
                                      fallbackUrl: images[idx].url,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ] else if (item.coverImageUrl.isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Stack(
                          children: [
                            GestureDetector(
                              onTap: () => _showFullSizeImage(item.coverImageUrl),
                              child: AspectRatio(
                                aspectRatio: 16 / 10,
                                child: AppNetworkImage(
                                  imageUrl: item.coverImageUrl,
                                  fallbackUrl: item.thumbnailUrl,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                            // Superitem Pill Overlay (without UTF-8 icon)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.65),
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
                          ],
                        ),
                      ),
                    ],

                    // 5. Description
                    if (item.description.trim().isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Text(
                        context.tr('items.filter_desc'),
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.description,
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.5,
                          color: isDark ? Colors.grey[300] : Colors.grey[800],
                        ),
                      ),
                    ],

                    // 6. Contact / Send Message Button (for non-owners)
                    if (!item.canEdit) ...[
                      const SizedBox(height: 20),
                      const Divider(),
                      const SizedBox(height: 12),
                      Row(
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
