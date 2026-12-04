import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../l10n/app_localizations.dart';
import '../../models/superitem.dart';
import '../../models/item.dart';
import '../../services/item_service.dart';
import '../../widgets/legal_helper.dart';

class EditItemScreen extends StatefulWidget {
  final Item item;

  const EditItemScreen({
    super.key,
    required this.item,
  });

  @override
  State<EditItemScreen> createState() => _EditItemScreenState();
}

class _EditItemScreenState extends State<EditItemScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  final Map<String, TextEditingController> _subitemControllers = {};
  final Map<String, String> _subitemUnits = {};
  late String _selectedSuperitem;
  late bool _isPublished;

  List<Superitem> _superitems = [];
  List<ItemImage> _currentImages = [];
  bool _isLoadingSuperitems = true;
  bool _isSaving = false;
  bool _isUpdatingImages = false;
  bool _isDownloading = false;
  bool _isDeleting = false;
  String? _error;

  // Image replace state
  int? _replacingImageId;
  XFile? _replacementFile;

  // Add more images state
  final List<XFile> _extraImages = [];

  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.item.title);
    _descriptionController = TextEditingController(text: widget.item.description);
    _selectedSuperitem = widget.item.superitem;
    _isPublished = widget.item.isPublished;
    _currentImages = List.from(widget.item.images);
    for (final s in widget.item.subitems) {
      _subitemControllers[s.fieldKey] = TextEditingController(text: s.value);
      if (s.unit.isNotEmpty) {
        _subitemUnits[s.fieldKey] = s.unit;
      }
    }
    _loadSuperitems();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    for (final c in _subitemControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSuperitems() async {
    try {
      final items = await ItemService.getSuperitems();
      if (mounted) {
        setState(() {
          _superitems = items;
          if (!items.any((c) => c.slug == _selectedSuperitem) && items.isNotEmpty) {
            _selectedSuperitem = items.first.slug;
          }
          _isLoadingSuperitems = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isLoadingSuperitems = false);
      }
    }
  }

  int get _maxImages => ItemService.maxImagesPerItem;

  Future<void> _refreshItemImages() async {
    try {
      final refreshed = await ItemService.getItem(widget.item.id);
      if (mounted) {
        setState(() {
          _currentImages = List.from(refreshed.images);
        });
      }
    } catch (_) {}
  }

  // --- Image Reordering Actions ---

  Future<void> _reorderImage(int imageId, String direction) async {
    setState(() => _isUpdatingImages = true);
    try {
      await ItemService.reorderItemImage(
        itemId: widget.item.id,
        imageId: imageId,
        direction: direction,
      );
      await _refreshItemImages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reorder image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingImages = false);
      }
    }
  }

  Future<void> _makeStartingImage(int imageId) async {
    setState(() => _isUpdatingImages = true);
    try {
      await ItemService.reorderItemImage(
        itemId: widget.item.id,
        imageId: imageId,
        targetOrder: 1,
      );
      await _refreshItemImages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to set starting image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingImages = false);
      }
    }
  }

  Future<void> _setImagePosition(int imageId, int targetOrder) async {
    setState(() => _isUpdatingImages = true);
    try {
      await ItemService.reorderItemImage(
        itemId: widget.item.id,
        imageId: imageId,
        targetOrder: targetOrder,
      );
      await _refreshItemImages();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to move image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingImages = false);
      }
    }
  }

  // --- Image Replacement Actions ---

  Future<void> _pickReplacementFile(int imageId) async {
    try {
      final file = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (file != null && mounted) {
        setState(() {
          _replacementFile = file;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick replacement image: $e')),
        );
      }
    }
  }

  Future<void> _submitReplaceImage(int imageId) async {
    if (_replacementFile == null) return;
    setState(() => _isUpdatingImages = true);
    try {
      await ItemService.replaceItemImage(
        itemId: widget.item.id,
        imageId: imageId,
        image: _replacementFile!,
      );
      await _refreshItemImages();
      if (mounted) {
        setState(() {
          _replacingImageId = null;
          _replacementFile = null;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('upload.success_replaced'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to replace image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingImages = false);
      }
    }
  }

  // --- Image Deletion Action ---

  Future<void> _deleteImage(ItemImage img, int index) async {
    if (_currentImages.length <= 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('upload.err_min_1_image'))),
      );
      return;
    }

    final confirmText = context.tr('upload.delete_image_num_confirm', {'num': '${index + 1}'});
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(context.tr('common.delete')),
        content: Text(confirmText),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(context.tr('common.cancel')),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              context.tr('common.delete'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _isUpdatingImages = true);
    try {
      await ItemService.deleteItemImage(
        itemId: widget.item.id,
        imageId: img.id,
      );
      await _refreshItemImages();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('upload.success_image_deleted'))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to delete image: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingImages = false);
      }
    }
  }

  // --- Add Extra Images Actions ---

  Future<void> _pickExtraImages() async {
    final remainingSpace = _maxImages - _currentImages.length;
    if (remainingSpace <= 0) return;

    try {
      final picked = await _picker.pickMultiImage(
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (picked.isNotEmpty && mounted) {
        setState(() {
          _extraImages.clear();
          _extraImages.addAll(picked.take(remainingSpace));
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _submitExtraImages() async {
    if (_extraImages.isEmpty) return;
    setState(() => _isUpdatingImages = true);
    try {
      for (final img in _extraImages) {
        await ItemService.addItemImage(
          itemId: widget.item.id,
          image: img,
        );
      }
      await _refreshItemImages();
      if (mounted) {
        final count = _extraImages.length;
        setState(() => _extraImages.clear());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('upload.success_images_added', {'count': count}))),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to upload extra images: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isUpdatingImages = false);
      }
    }
  }

  // --- View Full Size Dialog ---

  void _showFullImageDialog(ItemImage img, int index) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(12),
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  img.url,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 28),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  // --- Save Changes to Text & Specifications ---

  Future<void> _saveChanges() async {
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _error = null;
    });

    try {
      final Map<String, dynamic> subitemsPayload = {};
      final Map<String, String> subitemUnitsPayload = {};
      final currentSuper = _superitems.cast<Superitem?>().firstWhere(
        (c) => c?.slug == _selectedSuperitem,
        orElse: () => null,
      );
      if (currentSuper != null) {
        for (final s in currentSuper.subitems) {
          final ctrl = _subitemControllers[s.fieldKey];
          final val = ctrl?.text.trim() ?? '';
          subitemsPayload[s.fieldKey] = val;
          final u = _subitemUnits[s.fieldKey] ?? (s.unitsList.isNotEmpty ? s.unitsList.first : '');
          if (u.isNotEmpty) {
            subitemUnitsPayload[s.fieldKey] = u;
          }
        }
      }

      await ItemService.updateItem(
        id: widget.item.id,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        superitem: _selectedSuperitem,
        isPublished: _isPublished,
        subitems: subitemsPayload,
        subitemUnits: subitemUnitsPayload,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.tr('upload.success_updated'))),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
          _error = e.toString();
        });
      }
    }
  }

  String _getSuperitemLabel() {
    final s = _superitems.cast<Superitem?>().firstWhere(
      (c) => c?.slug == _selectedSuperitem,
      orElse: () => null,
    );
    if (s != null && s.name.isNotEmpty) {
      final trKey = 'superitem.${s.slug.toLowerCase()}';
      final tr = context.tr(trKey);
      return (tr != trKey && tr.isNotEmpty) ? tr : s.name;
    }
    final trKey = 'superitem.${_selectedSuperitem.toLowerCase()}';
    final tr = context.tr(trKey);
    return (tr != trKey && tr.isNotEmpty) ? tr : _selectedSuperitem;
  }

  String _getDeleteTitle() {
    final label = _getSuperitemLabel();
    final tr = context.tr('upload.danger_delete_title', {'superitem': label});
    if (tr != 'upload.danger_delete_title' && tr.isNotEmpty) {
      return tr;
    }
    return '${context.tr('common.delete')} $label';
  }

  Future<void> _downloadItem() async {
    if (_isDownloading) return;
    setState(() => _isDownloading = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text('${context.tr('common.download')}...')),
          ],
        ),
        duration: const Duration(seconds: 2),
      ),
    );

    try {
      final savedPath = await ItemService.downloadItemZip(widget.item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ZIP archive saved: ${savedPath.split('/').last}'),
          backgroundColor: Colors.green,
          duration: const Duration(seconds: 4),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Download failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isDownloading = false);
      }
    }
  }

  Future<void> _confirmDeleteItem() async {
    if (_isDeleting) return;

    final deleteTitle = _getDeleteTitle();
    final superitemLabel = _getSuperitemLabel();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          title: Text(
            deleteTitle,
            style: const TextStyle(
              color: Color(0xFFDC2626),
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Row(
                  children: [
                    if (_currentImages.isNotEmpty) ...[
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: Image.network(
                          _currentImages.first.url,
                          width: 54,
                          height: 54,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            width: 54,
                            height: 54,
                            color: Colors.grey[300],
                            child: const Icon(Icons.broken_image, size: 24),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _currentImages.length > 1
                                ? '$superitemLabel • ${_currentImages.length} ${context.tr('common.images')}'
                                : superitemLabel,
                            style: TextStyle(
                              fontSize: 12,
                              color: isDark ? Colors.grey[400] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(context.tr('common.cancel')),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFDC2626),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(
                context.tr('common.delete'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    setState(() => _isDeleting = true);
    try {
      await ItemService.deleteItem(widget.item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Item "${widget.item.title}" was successfully deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      Navigator.pop(context, 'deleted');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to delete item: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isDeleting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final totalImages = _currentImages.length;
    final remainingImages = _maxImages - totalImages;

    return Scaffold(
      appBar: AppBar(
        title: Text('${context.tr('common.edit')}: ${widget.item.title}', maxLines: 1, overflow: TextOverflow.ellipsis),
        elevation: 0,
        actions: [
          IconButton(
            icon: _isDownloading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.download_outlined),
            tooltip: context.tr('common.download'),
            onPressed: (_isDownloading || _isDeleting || _isSaving) ? null : _downloadItem,
          ),
          IconButton(
            icon: _isDeleting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.red),
                  )
                : const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
            tooltip: context.tr('common.delete'),
            onPressed: (_isDownloading || _isDeleting || _isSaving) ? null : _confirmDeleteItem,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top Action Bar conforming to PWA Edit Item
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                OutlinedButton.icon(
                  icon: _isDownloading
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.download_outlined, size: 16),
                  label: Text(context.tr('common.download')),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: (_isDownloading || _isDeleting || _isSaving) ? null : _downloadItem,
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  icon: _isDeleting
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.delete_outline, size: 16),
                  label: Text(context.tr('common.delete')),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: (_isDownloading || _isDeleting || _isSaving) ? null : _confirmDeleteItem,
                ),
              ],
            ),
            const SizedBox(height: 12),
            // Error banner
            if (_error != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.withValues(alpha: 0.3)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline, color: Colors.red, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red, fontSize: 13),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            // Section 1: Manage Images Card (Conforming to PWA)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                ),
              ),
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title: Manage Images (:count/:max)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          context.tr('upload.manage_images_title', {
                            'count': '$totalImages',
                            'max': '$_maxImages',
                          }),
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        if (_isUpdatingImages)
                          const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Current Images List
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _currentImages.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (ctx, idx) {
                        final img = _currentImages[idx];
                        final isStarting = (idx == 0);
                        final isReplacing = (_replacingImageId == img.id);

                        return Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isStarting
                                  ? (isDark ? const Color(0xFF3B82F6) : theme.primaryColor)
                                  : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                              width: isStarting ? 2 : 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Thumbnail
                                  GestureDetector(
                                    onTap: () => _showFullImageDialog(img, idx),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: Image.network(
                                        img.url,
                                        width: 64,
                                        height: 64,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) => Container(
                                          width: 64,
                                          height: 64,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.broken_image, size: 24),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),

                                  // Info & Actions
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        // Position Pill
                                        Row(
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: isStarting
                                                    ? theme.primaryColor.withValues(alpha: 0.15)
                                                    : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                '${context.tr('common.image')} ${idx + 1}${isStarting ? ' (${context.tr('upload.starting_image_label')})' : ''}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: isStarting ? theme.primaryColor : (isDark ? Colors.grey[300] : Colors.grey[800]),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),

                                        // Actions Row: Set Image 1, Up, Down, Pos dropdown, Replace, Delete
                                        Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          children: [
                                            if (idx > 0) ...[
                                              OutlinedButton(
                                                onPressed: _isUpdatingImages ? null : () => _makeStartingImage(img.id),
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                  visualDensity: VisualDensity.compact,
                                                ),
                                                child: Text(
                                                  context.tr('upload.btn_set_image_1'),
                                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.green),
                                                ),
                                              ),
                                              OutlinedButton(
                                                onPressed: _isUpdatingImages ? null : () => _reorderImage(img.id, 'up'),
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                  visualDensity: VisualDensity.compact,
                                                ),
                                                child: Text(
                                                  '▲ ${context.tr('upload.btn_up')}',
                                                  style: const TextStyle(fontSize: 11),
                                                ),
                                              ),
                                            ],
                                            if (idx < totalImages - 1) ...[
                                              OutlinedButton(
                                                onPressed: _isUpdatingImages ? null : () => _reorderImage(img.id, 'down'),
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                  visualDensity: VisualDensity.compact,
                                                ),
                                                child: Text(
                                                  '▼ ${context.tr('upload.btn_down')}',
                                                  style: const TextStyle(fontSize: 11),
                                                ),
                                              ),
                                            ],
                                            if (totalImages > 1) ...[
                                              _buildPositionSelector(img.id, idx + 1, totalImages, isDark),
                                            ],
                                            OutlinedButton(
                                              onPressed: () {
                                                setState(() {
                                                  if (_replacingImageId == img.id) {
                                                    _replacingImageId = null;
                                                    _replacementFile = null;
                                                  } else {
                                                    _replacingImageId = img.id;
                                                    _replacementFile = null;
                                                  }
                                                });
                                              },
                                              style: OutlinedButton.styleFrom(
                                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                visualDensity: VisualDensity.compact,
                                              ),
                                              child: Text(
                                                context.tr('common.replace'),
                                                style: const TextStyle(fontSize: 11),
                                              ),
                                            ),
                                            if (totalImages > 1) ...[
                                              OutlinedButton(
                                                onPressed: _isUpdatingImages ? null : () => _deleteImage(img, idx),
                                                style: OutlinedButton.styleFrom(
                                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                                  visualDensity: VisualDensity.compact,
                                                  foregroundColor: Colors.red,
                                                ),
                                                child: Text(
                                                  context.tr('common.delete'),
                                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),

                              // Collapsible Replace Box (Conforming to PWA)
                              if (isReplacing) ...[
                                const Divider(height: 16),
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isDark ? const Color(0xFF3B82F6) : const Color(0xFFBFDBFE),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        context.tr('upload.select_replace_file', {
                                          'num': '${idx + 1}',
                                          'extra': isStarting ? ' (${context.tr('upload.starting_image_label')})' : '',
                                        }),
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          OutlinedButton(
                                            onPressed: () => _pickReplacementFile(img.id),
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            child: Text(context.tr('common.select'), style: const TextStyle(fontSize: 11)),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              _replacementFile != null
                                                  ? _replacementFile!.name
                                                  : context.tr('upload.no_images_selected', {'current': '0', 'max': '1'}),
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          ElevatedButton(
                                            onPressed: (_replacementFile == null || _isUpdatingImages)
                                                ? null
                                                : () => _submitReplaceImage(img.id),
                                            style: ElevatedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            child: Text(context.tr('common.replace'), style: const TextStyle(fontSize: 11)),
                                          ),
                                          const SizedBox(width: 8),
                                          OutlinedButton(
                                            onPressed: () {
                                              setState(() {
                                                _replacingImageId = null;
                                                _replacementFile = null;
                                              });
                                            },
                                            style: OutlinedButton.styleFrom(
                                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                                              visualDensity: VisualDensity.compact,
                                            ),
                                            child: Text(context.tr('common.cancel'), style: const TextStyle(fontSize: 11)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 12),

                    // Add More Images Form (if < max)
                    if (remainingImages > 0) ...[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.tr('upload.add_more_images', {'count': '$remainingImages'}),
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                OutlinedButton(
                                  onPressed: _pickExtraImages,
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: Text(context.tr('common.select'), style: const TextStyle(fontSize: 12)),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    context.tr('upload.no_images_selected', {
                                      'current': '${_extraImages.length}',
                                      'max': '$remainingImages',
                                    }),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                                    ),
                                  ),
                                ),
                                ElevatedButton(
                                  onPressed: (_extraImages.isEmpty || _isUpdatingImages)
                                      ? null
                                      : _submitExtraImages,
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: Text(
                                    context.tr('common.add'),
                                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ] else ...[
                      Center(
                        child: Text(
                          '✓ ${context.tr('upload.max_images_reached', {'current': '$totalImages', 'max': '$_maxImages'})}',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            const SizedBox(height: 16),

            // Section 2: Update Text & Specifications Form Card (Conforming to PWA)
            Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: theme.primaryColor, width: 2),
              ),
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Title Field
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('upload.lbl_title'),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _titleController,
                            maxLength: 50,
                            buildCounter: (ctx, {required currentLength, required isFocused, maxLength}) => null,
                            decoration: InputDecoration(
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                            ),
                            validator: (v) {
                              if (v == null || v.trim().isEmpty) {
                                return context.tr('upload.lbl_title');
                              }
                              return null;
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Superitem Dropdown (Conforming to PWA - standalone, no label, no emoji icon)
                      if (_isLoadingSuperitems)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                        )
                      else if (_superitems.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: DropdownButtonFormField<String>(
                            key: ValueKey('super_${_selectedSuperitem}_${_superitems.length}'),
                            initialValue: _superitems.any((c) => c.slug == _selectedSuperitem)
                                ? _selectedSuperitem
                                : _superitems.first.slug,
                            decoration: InputDecoration(
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                            items: _superitems.map((c) {
                              return DropdownMenuItem<String>(
                                value: c.slug,
                                child: Text(c.localizedName(context)),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _selectedSuperitem = val);
                              }
                            },
                          ),
                        ),

                      // Subitems / Specifications Section
                      _buildSubitemsSection(context, isDark),

                      // Description Field
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                context.tr('items.filter_desc'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              Text(
                                '${_descriptionController.text.length} / ${ItemService.maxDescriptionChars}',
                                style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _descriptionController,
                            minLines: 8,
                            maxLines: 8,
                            maxLength: ItemService.maxDescriptionChars,
                            buildCounter: (ctx, {required currentLength, required isFocused, maxLength}) => null,
                            onChanged: (_) => setState(() {}),
                            decoration: InputDecoration(
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                              contentPadding: const EdgeInsets.all(12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Safety Warning Banner
                      Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Text('🛡️', style: TextStyle(fontSize: 16)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: RichText(
                                text: TextSpan(
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: isDark ? Colors.grey[300] : Colors.grey[700],
                                    height: 1.35,
                                  ),
                                  children: [
                                    TextSpan(text: context.tr('messages.safety_warning')),
                                    const TextSpan(text: ' '),
                                    WidgetSpan(
                                      alignment: PlaceholderAlignment.baseline,
                                      baseline: TextBaseline.alphabetic,
                                      child: GestureDetector(
                                        onTap: () => LegalHelper.showTerms(context),
                                        child: Text(
                                          '${context.tr('legal.terms_title')} →',
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: isDark ? const Color(0xFF93C5FD) : theme.primaryColor,
                                            decoration: TextDecoration.underline,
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

                      // Actions Row (Publish toggle, Save, Cancel)
                      Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Checkbox(
                                  value: _isPublished,
                                  onChanged: (val) {
                                    if (val != null) {
                                      setState(() => _isPublished = val);
                                    }
                                  },
                                ),
                                GestureDetector(
                                  onTap: () => setState(() => _isPublished = !_isPublished),
                                  child: Text(
                                    context.tr('common.status_published'),
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          ElevatedButton(
                            onPressed: _isSaving ? null : _saveChanges,
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: _isSaving
                                ? const SizedBox(
                                    height: 18,
                                    width: 18,
                                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                                  )
                                : Text(
                                    context.tr('common.save'),
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                  ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton(
                            onPressed: () {
                              if (Navigator.canPop(context)) {
                                Navigator.pop(context);
                              }
                            },
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            child: Text(
                              context.tr('common.cancel'),
                              style: const TextStyle(fontSize: 14),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPositionSelector(int imageId, int currentPos, int total, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1)),
        borderRadius: BorderRadius.circular(4),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<int>(
          value: currentPos,
          isDense: true,
          style: TextStyle(
            fontSize: 11,
            color: isDark ? Colors.white : Colors.black87,
          ),
          items: List.generate(total, (i) {
            final p = i + 1;
            return DropdownMenuItem<int>(
              value: p,
              child: Text('${context.tr('upload.lbl_pos')} $p${p == 1 ? ' (${context.tr('upload.lbl_start')})' : ''}'),
            );
          }),
          onChanged: (val) {
            if (val != null && val != currentPos) {
              _setImagePosition(imageId, val);
            }
          },
        ),
      ),
    );
  }

  Widget _buildSubitemsSection(BuildContext context, bool isDark) {
    final currentSuper = _superitems.cast<Superitem?>().firstWhere(
      (c) => c?.slug == _selectedSuperitem,
      orElse: () => null,
    );
    final subitems = currentSuper?.subitems ?? [];
    if (subitems.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.tr('upload.subitems_heading'),
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
          const SizedBox(height: 12),
          ...subitems.map((sub) => _buildSubitemInput(sub, context, isDark)),
        ],
      ),
    );
  }

  Widget _buildSubitemInput(SubitemDef sub, BuildContext context, bool isDark) {
    final ctrl = _subitemControllers.putIfAbsent(
      sub.fieldKey,
      () => TextEditingController(),
    );
    final label = sub.localizedName(context);
    final units = sub.unitsList;
    final selectedUnit = _subitemUnits[sub.fieldKey] ?? (units.isNotEmpty ? units.first : '');

    if (sub.isBoolean) {
      final isChecked = ctrl.text == '1' || ctrl.text.toLowerCase() == 'true' || ctrl.text.toLowerCase() == 'yes';
      return Padding(
        padding: const EdgeInsets.only(bottom: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1)),
          ),
          child: SwitchListTile(
            title: Text(
              label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
            ),
            subtitle: Text(
              isChecked ? '✓ ${context.tr('common.yes')}' : '✗ ${context.tr('common.no')}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: isChecked ? Colors.green : Colors.grey,
              ),
            ),
            value: isChecked,
            onChanged: (val) {
              setState(() {
                ctrl.text = val ? '1' : '0';
              });
            },
          ),
        ),
      );
    }

    if (sub.isSelect) {
      final options = sub.optionsList;
      final currentVal = ctrl.text.isNotEmpty && options.contains(ctrl.text) ? ctrl.text : null;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              initialValue: currentVal,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              items: [
                DropdownMenuItem<String>(
                  value: '',
                  child: Text('-- ${context.tr('common.select')} --'),
                ),
                ...options.map((opt) {
                  return DropdownMenuItem<String>(
                    value: opt,
                    child: Text(sub.localizedOption(context, opt)),
                  );
                }),
              ],
              onChanged: (val) {
                setState(() => ctrl.text = val ?? '');
              },
            ),
          ],
        ),
      );
    }

    if (sub.isYear) {
      final curYear = DateTime.now().year + 1;
      final years = List<int>.generate(curYear - 1949, (i) => curYear - i);
      final currentVal = ctrl.text.isNotEmpty && years.any((y) => y.toString() == ctrl.text)
          ? ctrl.text
          : null;
      return Padding(
        padding: const EdgeInsets.only(bottom: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              initialValue: currentVal,
              decoration: InputDecoration(
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              items: [
                DropdownMenuItem<String>(
                  value: '',
                  child: Text('-- ${context.tr('common.select')} --'),
                ),
                ...years.map((y) {
                  return DropdownMenuItem<String>(
                    value: y.toString(),
                    child: Text(y.toString()),
                  );
                }),
              ],
              onChanged: (val) {
                setState(() => ctrl.text = val ?? '');
              },
            ),
          ],
        ),
      );
    }

    if (sub.isDate) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 12.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                if (units.length == 1)
                  Text(
                    '[${units.first}]',
                    style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: ctrl,
                    readOnly: true,
                    onTap: () async {
                      DateTime initial = DateTime.tryParse(ctrl.text) ?? DateTime.now();
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: initial,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(DateTime.now().year + 10, 12, 31),
                      );
                      if (picked != null) {
                        final yyyy = picked.year.toString().padLeft(4, '0');
                        final mm = picked.month.toString().padLeft(2, '0');
                        final dd = picked.day.toString().padLeft(2, '0');
                        setState(() {
                          ctrl.text = '$yyyy-$mm-$dd';
                        });
                      }
                    },
                    decoration: InputDecoration(
                      hintText: 'YYYY-MM-DD',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                      prefixIcon: const Icon(Icons.calendar_today, size: 20),
                      suffixIcon: ctrl.text.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear, size: 18),
                              onPressed: () {
                                setState(() {
                                  ctrl.clear();
                                });
                              },
                            )
                          : null,
                    ),
                  ),
                ),
                if (units.length > 1) ...[
                  const SizedBox(width: 8),
                  Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: isDark ? Colors.grey[700]! : Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: units.contains(selectedUnit) ? selectedUnit : units.first,
                        items: units.map((u) {
                          return DropdownMenuItem<String>(
                            value: u,
                            child: Text(u, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          );
                        }).toList(),
                        onChanged: (u) {
                          if (u != null) {
                            setState(() {
                              _subitemUnits[sub.fieldKey] = u;
                            });
                          }
                        },
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              if (units.length == 1)
                Text(
                  '[${units.first}]',
                  style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: ctrl,
                  keyboardType: sub.fieldType == 'number'
                      ? const TextInputType.numberWithOptions(decimal: true)
                      : (sub.isUrl ? TextInputType.url : TextInputType.text),
                  inputFormatters: sub.fieldType == 'number'
                      ? [
                          FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d*')),
                          LengthLimitingTextInputFormatter(10),
                        ]
                      : (sub.isYearMonth
                          ? [LengthLimitingTextInputFormatter(7)]
                          : null),
                  decoration: InputDecoration(
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    hintText: sub.isUrl ? 'https://' : null,
                  ),
                ),
              ),
              if (units.length > 1) ...[
                const SizedBox(width: 8),
                Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: BoxDecoration(
                    border: Border.all(color: isDark ? Colors.grey[700]! : Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: units.contains(selectedUnit) ? selectedUnit : units.first,
                      items: units.map((u) {
                        return DropdownMenuItem<String>(
                          value: u,
                          child: Text(u, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                        );
                      }).toList(),
                      onChanged: (u) {
                        if (u != null) {
                          setState(() {
                            _subitemUnits[sub.fieldKey] = u;
                          });
                        }
                      },
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
