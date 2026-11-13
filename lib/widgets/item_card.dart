import 'app_network_image.dart';
import 'package:flutter/material.dart';
import '../l10n/app_localizations.dart';
import '../models/item.dart';
import '../screens/items/item_detail_screen.dart';
import '../services/item_service.dart';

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

  Widget _buildSubitemPills(BuildContext context, bool isDark) {
    if (item.subitems.isEmpty) return const SizedBox.shrink();
    final displayed = item.subitems.where((s) => s.value.trim().isNotEmpty).toList();
    if (displayed.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    // Allow up to 3 lines of subitem values; if not all fit, end the last row with an ellipsis
    final bool hasMore = displayed.length > 7;
    final visibleItems = hasMore ? displayed.take(7).toList() : displayed;

    return Padding(
      padding: const EdgeInsets.only(top: 4.0),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 58),
        child: ClipRect(
          child: Wrap(
            spacing: 4,
            runSpacing: 3,
            children: [
              ...visibleItems.map((s) {
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF334155) : theme.colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: isDark ? const Color(0xFF475569) : theme.colorScheme.primary.withValues(alpha: 0.2),
                      width: 0.5,
                    ),
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 95),
                    child: Text(
                      s.localizedValue(context),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w600,
                        color: isDark ? const Color(0xFFE2E8F0) : theme.colorScheme.primary,
                      ),
                    ),
                  ),
                );
              }),
              if (hasMore)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF334155) : theme.colorScheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(5),
                    border: Border.all(
                      color: isDark ? const Color(0xFF475569) : theme.colorScheme.primary.withValues(alpha: 0.2),
                      width: 0.5,
                    ),
                  ),
                  child: Text(
                    '…',
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      color: isDark ? const Color(0xFFE2E8F0) : theme.colorScheme.primary,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;


    final formattedDate = _formatDate(item.createdAt);

    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isDark ? const Color(0xFF24324A) : Colors.grey[200]!,
        ),
      ),
      child: InkWell(
        onTap: () async {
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
        },
        child: Column(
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

                // Watchlist Star/Heart Toggle (Top Right)
                Positioned(
                  top: 6,
                  right: 6,
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () async {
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
                      },
                      child: Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.55),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          item.inWatchlist ? Icons.star : Icons.star_border,
                          size: 16,
                          color: item.inWatchlist ? const Color(0xFFFBBF24) : Colors.white,
                        ),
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

            // Body Info
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    // Description preview
                    const SizedBox(height: 3),
                    Text(
                      item.description.trim().isNotEmpty
                          ? item.description
                          : context.tr('home.no_description'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontStyle: item.description.trim().isEmpty ? FontStyle.italic : FontStyle.normal,
                        color: isDark ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),

                    // Dynamic Subitem Pills (up to 3 lines)
                    _buildSubitemPills(context, isDark),

                    const Spacer(),

                    // Bottom line:
                    // For My Items: Published / Private tag on the left, Date on the right
                    if (mine == true) ...[
                      Row(
                        children: [
                          Flexible(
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
                          const Spacer(),
                          if (formattedDate.isNotEmpty)
                            Text(
                              formattedDate,
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark ? Colors.grey[500] : Colors.grey[500],
                              ),
                            ),
                        ],
                      ),
                    ] else ...[
                      Row(
                        children: [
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
                          if (formattedDate.isNotEmpty)
                            Text(
                              formattedDate,
                              style: TextStyle(
                                fontSize: 10,
                                color: isDark ? Colors.grey[500] : Colors.grey[500],
                              ),
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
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
