import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/superitem.dart';
import '../../providers/auth_provider.dart';
import '../../services/api_service.dart';
import '../../services/item_service.dart';
import '../../widgets/legal_helper.dart';

class UploadItemScreen extends StatefulWidget {
  final VoidCallback? onUploaded;

  const UploadItemScreen({super.key, this.onUploaded});

  @override
  State<UploadItemScreen> createState() => UploadItemScreenState();
}

class UploadItemScreenState extends State<UploadItemScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final Map<String, TextEditingController> _subitemControllers = {};
  final Map<String, String> _subitemUnits = {};

  List<Superitem> _superitems = [];
  String _selectedSuperitem = '';
  bool _isPublished = true;
  bool _isLoading = false;
  bool _isLoadingSuperitems = true;
  String _uploadStatus = '';
  final List<XFile> _selectedImages = [];
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    loadSuperitems();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    for (final c in _subitemControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> loadSuperitems() async {
    setState(() => _isLoadingSuperitems = true);
    try {
      final items = await ItemService.getSuperitems();
      if (mounted) {
        setState(() {
          _superitems = items;
          if (items.isNotEmpty) {
            if (_selectedSuperitem.isEmpty || !items.any((c) => c.slug == _selectedSuperitem)) {
              _selectedSuperitem = items.first.slug;
            }
          } else {
            _selectedSuperitem = '';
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

  Future<void> _pickImages() async {
    if (_selectedImages.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('upload.max_images_reached'))),
      );
      return;
    }

    try {
      final picked = await _picker.pickMultiImage(
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (picked.isNotEmpty) {
        setState(() {
          final spaceLeft = _maxImages - _selectedImages.length;
          _selectedImages.addAll(picked.take(spaceLeft));
        });
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  Future<void> _takePhoto() async {
    if (_selectedImages.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('upload.max_images_reached'))),
      );
      return;
    }

    try {
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 80,
      );
      if (photo != null) {
        setState(() => _selectedImages.add(photo));
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    }
  }

  void _showImagePickerChoice() {
    if (_selectedImages.length >= _maxImages) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('upload.max_images_reached'))),
      );
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: Text(context.tr('upload.btn_add_photos')),
                onTap: () {
                  Navigator.pop(ctx);
                  _pickImages();
                },
              ),
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: Text(context.tr('upload.btn_camera')),
                onTap: () {
                  Navigator.pop(ctx);
                  _takePhoto();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _removeImage(int index) {
    setState(() => _selectedImages.removeAt(index));
  }

  Future<void> _submit() async {
    if (_isLoading) return;
    if (_superitems.isEmpty || _selectedSuperitem.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('upload.no_superitems_desc')),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('upload.err_min_1_image'))),
      );
      return;
    }

    setState(() {
      _isLoading = true;
      _uploadStatus = '';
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
          if (val.isNotEmpty) {
            subitemsPayload[s.fieldKey] = val;
            final u = _subitemUnits[s.fieldKey] ?? (s.unitsList.isNotEmpty ? s.unitsList.first : '');
            if (u.isNotEmpty) {
              subitemUnitsPayload[s.fieldKey] = u;
            }
          }
        }
      }

      await ItemService.createItem(
        title: _titleController.text.trim(),
        description: _descController.text.trim(),
        superitem: _selectedSuperitem,
        isPublished: _isPublished,
        images: _selectedImages,
        subitems: subitemsPayload,
        subitemUnits: subitemUnitsPayload,
        onProgress: (current, total) {
          if (mounted) {
            setState(() {
              _uploadStatus = '$current / $total';
            });
          }
        },
      );

      if (!mounted) return;

      Provider.of<AuthProvider>(context, listen: false).refreshUser();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('upload.msg_published'))),
      );

      _titleController.clear();
      _descController.clear();
      for (final c in _subitemControllers.values) {
        c.clear();
      }
      setState(() {
        _selectedImages.clear();
        _isLoading = false;
      });

      if (widget.onUploaded != null) {
        widget.onUploaded!();
      } else if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);

      if (e is ApiException && e.statusCode == 403) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(context.tr('upload.limit_reached_title')),
            content: Text(e.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString()), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final user = Provider.of<AuthProvider>(context).currentUser;
    final hasLimit = user != null && !user.isUnlimitedUploads && user.uploadLimit != null;
    final isLimitReached = hasLimit && (user.uploadCount >= (user.uploadLimit ?? 0));

    // Loading superitems state
    if (_isLoadingSuperitems) {
      return Scaffold(
        appBar: AppBar(
          title: Text(context.tr('common.add')),
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    // Empty Superitems State (conforming to Web: no form / no edit boxes!)
    if (_superitems.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: Text(context.tr('common.add')),
          elevation: 0,
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF475569) : const Color(0xFFFDE68A),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('⚠️', style: TextStyle(fontSize: 28)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          context.tr('home.no_superitems_title'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.amber[200] : const Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('upload.no_superitems_desc'),
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.grey[300] : const Color(0xFF78350F),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        icon: const Icon(Icons.refresh, size: 16),
                        label: Text(context.tr('common.refresh')),
                        onPressed: loadSuperitems,
                      ),
                      const SizedBox(width: 12),
                      ElevatedButton(
                        onPressed: () {
                          if (Navigator.canPop(context)) {
                            Navigator.pop(context);
                          }
                        },
                        child: Text(context.tr('common.cancel')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Limit Reached State (conforming to Web: no form / no edit boxes!)
    if (isLimitReached) {
      return Scaffold(
        appBar: AppBar(
          title: Text(context.tr('common.add')),
          elevation: 0,
        ),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isDark ? const Color(0xFF475569) : const Color(0xFFFDE68A),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('🛑', style: TextStyle(fontSize: 28)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          context.tr('upload.limit_reached_title'),
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.amber[200] : const Color(0xFF92400E),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    context.tr('upload.limit_reached_msg', {
                      'max': user.uploadLimit.toString(),
                      'count': user.uploadCount.toString(),
                    }),
                    style: TextStyle(
                      fontSize: 14,
                      color: isDark ? Colors.grey[300] : const Color(0xFF78350F),
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ElevatedButton(
                    onPressed: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    },
                    child: Text(context.tr('nav.my_items')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final currentSuper = _superitems.cast<Superitem?>().firstWhere(
      (c) => c?.slug == _selectedSuperitem,
      orElse: () => _superitems.isNotEmpty ? _superitems.first : null,
    );

    // Form View (conforming to Web Version layout and sequence)
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('common.add')),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: context.tr('common.refresh'),
            onPressed: loadSuperitems,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Quota info banner if user has an active limit
              if (hasLimit)
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFEFF6FF),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: isDark ? const Color(0xFF3B82F6) : const Color(0xFFBFDBFE)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: isDark ? const Color(0xFF60A5FA) : const Color(0xFF2563EB), size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${context.tr('upload.quota_usage', {'current': user.uploadCount.toString(), 'limit': user.uploadLimit.toString()})} (${context.tr('upload.quota_remaining', {'remaining': (user.remainingUploads ?? 0).toString(), 'items': context.tr('term.item_plural')})})',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: isDark ? Colors.white : const Color(0xFF1E3A8A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // 1. Image Selection Section (Conforming to PWA)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      OutlinedButton(
                        onPressed: _showImagePickerChoice,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        child: Text(
                          context.tr('common.select'),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        '*',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.red),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        context.tr('upload.no_images_selected', {
                          'current': '${_selectedImages.length}',
                          'max': '$_maxImages',
                        }),
                        style: TextStyle(
                          fontSize: 13,
                          color: isDark ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                  if (_selectedImages.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      '${context.tr('upload.selected_text')} ${_selectedImages.length} ${context.tr('upload.of_max_images', {'max': '$_maxImages'})}',
                      style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: isDark ? Colors.grey[300] : Colors.grey[700]),
                    ),
                    const SizedBox(height: 10),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 1,
                      ),
                      itemCount: _selectedImages.length,
                      itemBuilder: (ctx, idx) {
                        final img = _selectedImages[idx];
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(img.path),
                                fit: BoxFit.cover,
                              ),
                            ),
                            if (idx == 0)
                              Positioned(
                                bottom: 4,
                                left: 4,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.75),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    context.tr('upload.starting_image_label'),
                                    style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: InkWell(
                                onTap: () => _removeImage(idx),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(
                                    color: Colors.black87,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 18),

              // 2. Title Field (Conforming to PWA)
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
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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

              // 3. Superitem Dropdown (Conforming to PWA - no emoji icon)
              DropdownButtonFormField<String>(
                key: ValueKey('super_${_selectedSuperitem}_${_superitems.length}'),
                initialValue: _superitems.any((c) => c.slug == _selectedSuperitem)
                    ? _selectedSuperitem
                    : (_superitems.isNotEmpty ? _superitems.first.slug : null),
                decoration: InputDecoration(
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                ),
                items: _superitems.map((c) {
                  return DropdownMenuItem(
                    value: c.slug,
                    child: Text(c.localizedName(context)),
                  );
                }).toList(),
                onChanged: (val) {
                  if (val != null) setState(() => _selectedSuperitem = val);
                },
              ),
              const SizedBox(height: 16),

              // 4. Subitems Section (Conforming to PWA - no sparkle emoji)
              if (currentSuper != null && currentSuper.subitems.isNotEmpty) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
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
                      ...currentSuper.subitems.map((sub) => _buildSubitemInput(sub, context, isDark)),
                    ],
                  ),
                ),
              ],

              // 5. Description Field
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
                        '${_descController.text.length} / ${ItemService.maxDescriptionChars}',
                        style: TextStyle(fontSize: 12, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _descController,
                    minLines: 8,
                    maxLines: 8,
                    maxLength: ItemService.maxDescriptionChars,
                    buildCounter: (ctx, {required currentLength, required isFocused, maxLength}) => null,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      contentPadding: const EdgeInsets.all(14),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // 6. Publish Switch
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
                ),
                child: SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    context.tr('common.publish'),
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  value: _isPublished,
                  onChanged: (v) => setState(() => _isPublished = v),
                ),
              ),

              // 7. Safety Warning Banner
              Container(
                margin: const EdgeInsets.only(bottom: 20),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(10),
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
                                    color: isDark ? const Color(0xFF93C5FD) : Theme.of(context).primaryColor,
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

              // 8. Action Buttons (Submit & Cancel)
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isLoading ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      child: _isLoading
                          ? Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                                if (_uploadStatus.isNotEmpty) ...[
                                  const SizedBox(width: 10),
                                  Text(_uploadStatus, style: const TextStyle(fontSize: 14)),
                                ],
                              ],
                            )
                          : Text(
                              context.tr('upload.btn_submit'),
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  OutlinedButton(
                    onPressed: () {
                      if (Navigator.canPop(context)) {
                        Navigator.pop(context);
                      }
                    },
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: Text(context.tr('common.cancel')),
                  ),
                ],
              ),
            ],
          ),
        ),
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
      final isChecked = ctrl.text == '1';
      return Padding(
        padding: const EdgeInsets.only(bottom: 12.0),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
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
                      : null,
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
