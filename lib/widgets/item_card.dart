import 'app_network_image.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../config/api_config.dart';
import '../l10n/app_localizations.dart';
import '../models/item.dart';
import '../providers/auth_provider.dart';
import '../screens/auth/login_screen.dart';
import '../screens/items/item_detail_screen.dart';
import '../services/item_service.dart';
import '../services/share_service.dart';

/// Multi-column card grid where each row automatically sizes to the natural
/// height of its tallest tile (matching CSS Grid in the PWA) with zero
/// excess whitespace between subitems and the date footer.
class ItemCardGrid extends StatelessWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final ScrollController? controller;
  final EdgeInsetsGeometry padding;
  final double crossAxisSpacing;
  final double mainAxisSpacing;

  const ItemCardGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.controller,
    this.padding = const EdgeInsets.all(12.0),
    this.crossAxisSpacing = 10.0,
    this.mainAxisSpacing = 10.0,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth > 600
            ? 3
            : (constraints.maxWidth > 340 ? 2 : 1);
        final rowCount = (itemCount + crossAxisCount - 1) ~/ crossAxisCount;

        return ListView.builder(
          controller: controller,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: padding,
          itemCount: rowCount,
          itemBuilder: (ctx, rowIndex) {
            final startIndex = rowIndex * crossAxisCount;
            final children = <Widget>[];
            for (int col = 0; col < crossAxisCount; col++) {
              if (col > 0) {
                children.add(SizedBox(width: crossAxisSpacing));
              }
              final itemIndex = startIndex + col;
              if (itemIndex < itemCount) {
                children.add(Expanded(child: itemBuilder(ctx, itemIndex)));
              } else {
                children.add(const Expanded(child: SizedBox.shrink()));
              }
            }
            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex < rowCount - 1 ? mainAxisSpacing : 0,
              ),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class ItemCard extends StatelessWidget {
  final Item item;
  final VoidCallback? onRefresh;
  final List<Item>? items;
  final int? index;
  final String? superitem;
  final String? searchQuery;
  final int? currentPage;
  final int? totalPages;
  final int? totalCount;
  final int perPage;
  final bool? mine;

  const ItemCard({
    super.key,
    required this.item,
    this.onRefresh,
    this.items,
    this.index,
    this.superitem,
    this.searchQuery,
    this.currentPage,
    this.totalPages,
    this.totalCount,
    this.perPage = 6,
    this.mine,
  });

  String _formatDate(String raw) {
    if (raw.isEmpty) return '';
    try {
      final dt = DateTime.parse(raw.replaceAll(' ', 'T'));
      const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
      return '${months[dt.month - 1]} ${dt.day}, ${dt.year}';
    } catch (_) {
      return raw.split(' ').first;
    }
  }

  Future<void> _openDetail(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ItemDetailScreen(
          itemId: item.id,
          items: items,
          initialIndex: index,
          superitem: superitem,
          searchQuery: searchQuery,
          currentPage: currentPage,
          totalPages: totalPages,
          totalCount: totalCount,
          perPage: perPage,
          mine: mine,
        ),
      ),
    );
    if (onRefresh != null) onRefresh!();
  }

  Future<void> _handleWatchlistTap(BuildContext context) async {
    bool isAuthenticated = true;
    try {
      isAuthenticated = Provider.of<AuthProvider>(context, listen: false).isAuthenticated;
    } catch (_) {
      // Allow isolated widget tests without AuthProvider
    }
    if (!isAuthenticated) {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
      if (onRefresh != null) onRefresh!();
      return;
    }
    try {
      final nowIn = await ItemService.toggleWatchlist(item.id);
      if (onRefresh != null) onRefresh!();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(nowIn
                ? context.tr('upload.added_to_watchlist')
                : context.tr('upload.removed_from_watchlist')),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Watchlist error: $e')),
        );
      }
    }
  }

  Future<void> _handleShareTap(BuildContext context) async {
    final shareUrl = '${ApiConfig.serverRoot}/item_details.php?id=${item.id}';
    final shareText = '${item.title}\n$shareUrl';
    final success = await ShareService.share(
      text: shareText,
      subject: item.title,
    );
    if (context.mounted && success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('common.copied')),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  Widget _buildSubitemPills(BuildContext context, bool isDark) {
    if (item.subitems.isEmpty) return const SizedBox.shrink();
    final displayed = item.subitems.where((s) => s.value.trim().isNotEmpty).toList();
    if (displayed.isEmpty) return const SizedBox.shrink();

    final first = displayed.first;
    final extraCount = displayed.length - 1;
    final caption = first.localizedName(context);
    final valueText = first.isUrl ? first.displayUrl : first.localizedValue(context);

    final pillBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final pillBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final mutedColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
    final mainColor = isDark ? const Color(0xFFE2E8F0) : const Color(0xFF1E293B);

    return Padding(
      padding: const EdgeInsets.only(top: 5.0),
      child: Row(
        children: [
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: pillBorder, width: 0.8),
              ),
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '$caption: ',
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w500,
                        color: mutedColor,
                      ),
                    ),
                    TextSpan(
                      text: valueText,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: mainColor,
                      ),
                    ),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
          if (extraCount > 0) ...[
            const SizedBox(width: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: pillBg,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: pillBorder, width: 0.8),
              ),
              child: Text(
                '+$extraCount',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: mutedColor,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildActionButton({
    required Key buttonKey,
    required String tooltip,
    required VoidCallback onTap,
    required Widget icon,
    required bool isDark,
    bool highlighted = false,
  }) {
    final bgColor = highlighted
        ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
        : (isDark ? const Color(0xFF1E293B) : Colors.white);
    final borderColor = highlighted
        ? const Color(0xFFF59E0B)
        : (isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1));

    return Tooltip(
      message: tooltip,
      child: Material(
        key: buttonKey,
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(color: borderColor, width: 1),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: onTap,
          child: SizedBox(
            width: 28,
            height: 26,
            child: Center(child: icon),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomActionBar(BuildContext context, bool isDark, ThemeData theme) {
    final borderColor = isDark ? const Color(0xFF24324A) : Colors.grey[200]!;
    final barBg = isDark ? const Color(0xFF1A2538) : const Color(0xFFF8FAFC);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: barBg,
        border: Border(top: BorderSide(color: borderColor)),
      ),
      child: Row(
        children: [
          if (mine == true) ...[
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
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
                        : context.tr('common.status_private'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: item.isPublished
                          ? (isDark ? const Color(0xFF6EE7B7) : const Color(0xFF065F46))
                          : (isDark ? const Color(0xFFFCD34D) : const Color(0xFF92400E)),
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            ClipOval(
              child: SizedBox(
                width: 18,
                height: 18,
                child: (item.authorAvatarUrl != null && item.authorAvatarUrl!.isNotEmpty)
                    ? AppNetworkImage(
                        imageUrl: item.authorAvatarUrl!,
                        fit: BoxFit.cover,
                        placeholder: _buildAvatarFallback(item, isDark, theme),
                        errorWidget: _buildAvatarFallback(item, isDark, theme),
                      )
                    : _buildAvatarFallback(item, isDark, theme),
              ),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                item.authorNickname,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: isDark ? Colors.grey[300] : Colors.grey[700],
                ),
              ),
            ),
          ],
          const SizedBox(width: 6),
          _buildActionButton(
            buttonKey: ValueKey('item_card_watch_${item.id}'),
            tooltip: item.inWatchlist
                ? context.tr('upload.in_watchlist')
                : context.tr('upload.add_watchlist'),
            onTap: () => _handleWatchlistTap(context),
            isDark: isDark,
            highlighted: item.inWatchlist,
            icon: Icon(
              item.inWatchlist ? Icons.star : Icons.star_border,
              size: 15,
              color: item.inWatchlist
                  ? const Color(0xFFF59E0B)
                  : (isDark ? Colors.grey[400] : Colors.grey[600]),
            ),
          ),
          const SizedBox(width: 4),
          _buildActionButton(
            buttonKey: ValueKey('item_card_share_${item.id}'),
            tooltip: context.tr('upload.btn_share'),
            onTap: () => _handleShareTap(context),
            isDark: isDark,
            icon: Icon(
              Icons.share_outlined,
              size: 14.5,
              color: isDark ? Colors.grey[300] : Colors.grey[700],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final formattedDate = _formatDate(item.createdAt);
    final dividerColor = isDark ? const Color(0xFF24324A) : Colors.grey[200]!;

    return Card(
      elevation: 2,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: dividerColor),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => _openDetail(context),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image Box (16:10 aspect ratio matching PWA)
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: 16 / 10,
                      child: AppNetworkImage(
                        imageUrl: item.thumbnailUrl,
                        fallbackUrl: item.coverImageUrl,
                        fit: BoxFit.cover,
                        placeholder: _buildPlaceholder(isDark),
                        errorWidget: _buildPlaceholder(isDark),
                      ),
                    ),

                    // Superitem Pill Overlay (Top Left)
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          item.localizedSuperitem(context),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    // Photo Count Pill (Bottom Right - without icon, matching PWA)
                    Positioned(
                      bottom: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${item.imageCount} ${item.imageCount == 1 ? context.tr('common.image') : context.tr('common.images')}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),

                    // Unpublished / Draft Badge (Bottom Left)
                    if (!item.isPublished)
                      Positioned(
                        bottom: 8,
                        left: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade800.withValues(alpha: 0.9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.visibility_off, size: 10, color: Colors.white),
                              SizedBox(width: 3),
                              Text(
                                'Draft',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),

                // Body Info (tight natural height, no Spacer)
                Padding(
                  padding: const EdgeInsets.fromLTRB(9, 7, 9, 6),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      // Description preview (2 lines matching PWA)
                      const SizedBox(height: 2),
                      Text(
                        item.description.trim().isNotEmpty
                            ? item.description
                            : context.tr('home.no_description'),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.3,
                          fontStyle: item.description.trim().isEmpty ? FontStyle.italic : FontStyle.normal,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),

                      // Single-line Subitem Pill with caption + extra count (matching PWA)
                      _buildSubitemPills(context, isDark),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Date footer + Bottom Publisher & Watch/Share Action Bar
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (formattedDate.isNotEmpty)
                InkWell(
                  onTap: () => _openDetail(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.only(top: 5, bottom: 5),
                      decoration: BoxDecoration(
                        border: Border(top: BorderSide(color: dividerColor)),
                      ),
                      child: Text(
                        formattedDate,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ),
                  ),
                ),
              _buildBottomActionBar(context, isDark, theme),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAvatarFallback(Item item, bool isDark, ThemeData theme) {
    return Container(
      color: isDark ? const Color(0xFF334155) : theme.primaryColor.withValues(alpha: 0.15),
      alignment: Alignment.center,
      child: Text(
        item.authorNickname.isNotEmpty ? item.authorNickname[0].toUpperCase() : 'U',
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.bold,
          color: isDark ? Colors.white : theme.primaryColor,
        ),
      ),
    );
  }

  Widget _buildPlaceholder(bool isDark) {
    return Container(
      color: isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0),
      child: Center(
        child: Icon(
          Icons.image_outlined,
          color: isDark ? const Color(0xFF475569) : const Color(0xFF94A3B8),
          size: 32,
        ),
      ),
    );
  }
}
