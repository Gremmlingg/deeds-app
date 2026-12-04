import 'package:flutter/widgets.dart';
import '../config/api_config.dart';
import '../l10n/app_localizations.dart';

class ItemImage {
  final int id;
  final int itemId;
  final int sortOrder;
  final String filename;
  final String url;
  final String thumbnailUrl;
  final String originalName;
  final int fileSize;
  final String formattedSize;
  final String mimeType;

  ItemImage({
    required this.id,
    required this.itemId,
    required this.sortOrder,
    required this.filename,
    required this.url,
    this.thumbnailUrl = '',
    required this.originalName,
    required this.fileSize,
    required this.formattedSize,
    required this.mimeType,
  });

  factory ItemImage.fromJson(Map<String, dynamic> json) {
    final rawUrl = (json['url'] ?? json['filename'] ?? '').toString();
    var rawThumb = (json['thumbnail_url'] ?? '').toString();
    if (rawThumb.isEmpty && rawUrl.isNotEmpty) {
      final parts = rawUrl.split('/');
      final fn = parts.last;
      if (fn.isNotEmpty && !fn.startsWith('thumb_')) {
        final dot = fn.lastIndexOf('.');
        final base = dot != -1 ? fn.substring(0, dot) : fn;
        final thumbFn = 'thumb_$base.webp';
        final dir = parts.sublist(0, parts.length - 1);
        rawThumb = dir.isEmpty ? thumbFn : '${dir.join("/" )}/$thumbFn';
      } else {
        rawThumb = rawUrl;
      }
    }
    final parsedId = json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0;
    final parentId = json['item_id'];
    final parsedParentId = parentId is int ? parentId : int.tryParse(parentId.toString()) ?? 0;

    return ItemImage(
      id: parsedId,
      itemId: parsedParentId,
      sortOrder: json['sort_order'] is int ? json['sort_order'] : 1,
      filename: json['filename']?.toString() ?? '',
      url: ApiConfig.buildImageUrl(rawUrl.toString()),
      thumbnailUrl: ApiConfig.buildImageUrl(rawThumb.toString()),
      originalName: json['original_name']?.toString() ?? '',
      fileSize: json['file_size'] is int ? json['file_size'] : 0,
      formattedSize: json['formatted_size']?.toString() ?? '',
      mimeType: json['mime_type']?.toString() ?? '',
    );
  }
}

class ItemSubitem {
  final String fieldKey;
  final String name;
  final String fieldType;
  final String value;
  final String unit;

  ItemSubitem({
    required this.fieldKey,
    required this.name,
    required this.fieldType,
    required this.value,
    required this.unit,
  });

  factory ItemSubitem.fromJson(Map<String, dynamic> json) {
    return ItemSubitem(
      fieldKey: json['field_key']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      fieldType: json['field_type']?.toString() ?? 'text',
      value: json['value']?.toString() ?? '',
      unit: json['unit']?.toString() ?? '',
    );
  }

  bool get isBoolean => fieldType == 'boolean';
  bool get isSelect => fieldType == 'select';
  bool get isYear => fieldType == 'year';
  bool get isYearMonth => fieldType == 'year_month';
  bool get isDate => fieldType == 'date';
  bool get isUrl => fieldType == 'url';

  String get displayUrl {
    if (value.isEmpty) return '';
    try {
      final uri = Uri.parse(value.startsWith('http') ? value : 'https://$value');
      return uri.host.isNotEmpty ? uri.host : value;
    } catch (_) {
      return value;
    }
  }

  String get displayValue {
    if (value.isEmpty) return '';
    return unit.isNotEmpty ? '$value $unit' : value;
  }

  String localizedName(BuildContext context) {
    final trKey = 'subitem.$fieldKey';
    final trVal = context.tr(trKey);
    if (trVal != trKey && trVal.isNotEmpty) return trVal;
    return name.isNotEmpty ? name : fieldKey;
  }

  String localizedValue(BuildContext context) {
    if (value.isEmpty) return '';
    if (isBoolean) {
      final isTrue = value == '1' || value.toLowerCase() == 'true' || value.toLowerCase() == 'yes';
      return isTrue ? '✓ ${context.tr('common.yes')}' : '✗ ${context.tr('common.no')}';
    }
    if (isSelect) {
      final trKey = 'subitem.$fieldKey.option.${value.toLowerCase()}';
      final trVal = context.tr(trKey);
      if (trVal != trKey && trVal.isNotEmpty) return trVal;
      if (value.length == 1) return value.toUpperCase();
      return value[0].toUpperCase() + value.substring(1);
    }
    return displayValue;
  }
}

class Item {
  final int id;
  final int userId;
  final String authorNickname;
  final String? authorAvatarUrl;
  final String title;
  final String description;
  final String superitem;
  final String superitemLabel;
  final String superitemIcon;
  final bool isPublished;
  final String coverImageUrl;
  final String thumbnailUrl;
  final int imageCount;
  final bool canEdit;
  final bool inWatchlist;
  final String createdAt;
  final List<ItemImage> images;
  final List<ItemSubitem> subitems;

  // Superitem representation
  Item({
    required this.id,
    required this.userId,
    required this.authorNickname,
    this.authorAvatarUrl,
    required this.title,
    required this.description,
    this.superitem = 'car',
    this.superitemLabel = 'Car',
    this.superitemIcon = '📁',
    required this.isPublished,
    required this.coverImageUrl,
    this.thumbnailUrl = '',
    required this.imageCount,
    required this.canEdit,
    this.inWatchlist = false,
    required this.createdAt,
    this.images = const [],
    this.subitems = const [],
  });

  Item copyWith({
    bool? inWatchlist,
  }) {
    return Item(
      id: id,
      userId: userId,
      authorNickname: authorNickname,
      authorAvatarUrl: authorAvatarUrl,
      title: title,
      description: description,
      superitem: superitem,
      superitemLabel: superitemLabel,
      superitemIcon: superitemIcon,
      isPublished: isPublished,
      coverImageUrl: coverImageUrl,
      thumbnailUrl: thumbnailUrl,
      imageCount: imageCount,
      canEdit: canEdit,
      inWatchlist: inWatchlist ?? this.inWatchlist,
      createdAt: createdAt,
      images: images,
      subitems: subitems,
    );
  }

  factory Item.fromJson(Map<String, dynamic> json) {
    List<ItemImage> imgList = [];
    if (json['images'] is List) {
      imgList = (json['images'] as List)
          .map((i) => ItemImage.fromJson(i as Map<String, dynamic>))
          .toList();
    }

    final coverObj = json['cover_image'];
    String rawCover = '';
    String rawThumb = '';
    if (coverObj is Map) {
      rawCover = coverObj['url']?.toString() ?? coverObj['filename']?.toString() ?? '';
      rawThumb = coverObj['thumbnail_url']?.toString() ?? '';
    } else if (coverObj is String) {
      rawCover = coverObj;
      rawThumb = '';
    } else if (imgList.isNotEmpty) {
      rawCover = imgList.first.url;
      rawThumb = imgList.first.thumbnailUrl;
    }

    if (rawThumb.isEmpty && rawCover.isNotEmpty) {
      final parts = rawCover.split('/');
      final fn = parts.last;
      if (fn.isNotEmpty && !fn.startsWith('thumb_')) {
        final dot = fn.lastIndexOf('.');
        final base = dot != -1 ? fn.substring(0, dot) : fn;
        final thumbFn = 'thumb_$base.webp';
        final dir = parts.sublist(0, parts.length - 1);
        rawThumb = dir.isEmpty ? thumbFn : '${dir.join("/" )}/$thumbFn';
      } else {
        rawThumb = rawCover;
      }
    }

    final authorAvatar = json['author']?['avatar_url']?.toString();

    List<ItemSubitem> subitemList = [];
    if (json['subitems'] is List) {
      subitemList = (json['subitems'] as List)
          .map((s) => ItemSubitem.fromJson(s as Map<String, dynamic>))
          .toList();
    }

    final parsedCover = ApiConfig.buildImageUrl(rawCover);
    final parsedThumb = ApiConfig.buildImageUrl(rawThumb.isNotEmpty ? rawThumb : rawCover);

    return Item(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      userId: json['user_id'] is int ? json['user_id'] : int.tryParse(json['user_id'].toString()) ?? 0,
      authorNickname: json['author']?['nickname']?.toString() ?? 'User',
      authorAvatarUrl: (authorAvatar != null && authorAvatar.isNotEmpty) ? ApiConfig.buildImageUrl(authorAvatar) : null,
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      superitem: json['superitem']?.toString() ?? 'car',
      superitemLabel: json['superitem_label']?.toString() ?? 'Car',
      superitemIcon: json['superitem_icon']?.toString() ?? '📁',
      isPublished: json['is_published'] == true || json['is_published'] == 1,
      coverImageUrl: parsedCover,
      thumbnailUrl: parsedThumb.isNotEmpty ? parsedThumb : parsedCover,
      imageCount: json['image_count'] is int ? json['image_count'] : (imgList.isNotEmpty ? imgList.length : 1),
      canEdit: json['can_edit'] == true,
      inWatchlist: json['in_watchlist'] == true || json['in_watchlist'] == 1,
      createdAt: json['created_at']?.toString() ?? '',
      images: imgList,
      subitems: subitemList,
    );
  }

  String localizedSuperitem(BuildContext context) {
    final superSlug = superitem.isNotEmpty ? superitem : 'car';
    final sKey = 'superitem.$superSlug';
    final sVal = context.tr(sKey);
    if (sVal != sKey && sVal.isNotEmpty) {
      return sVal;
    }
    return superitemLabel.isNotEmpty ? superitemLabel : superSlug;
  }
}
