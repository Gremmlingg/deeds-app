import 'dart:convert';
import 'package:image_picker/image_picker.dart';
import '../config/api_config.dart';
import '../models/superitem.dart';
import '../models/item.dart';
import 'api_service.dart';
import 'download_helper.dart';

class ItemsResult {
  final List<Item> items;
  final int total;
  final int page;
  final int totalPages;
  final String startpageSection;

  ItemsResult({
    required this.items,
    required this.total,
    required this.page,
    required this.totalPages,
    this.startpageSection = 'all',
  });
}

class ItemService {
  static int maxImagesPerItem = 10;
  static int maxDescriptionChars = 2000;
  static int totalAllItems = 0;

  static Future<List<Superitem>> getSuperitems({bool? mine, int? userId}) async {
    final query = <String, dynamic>{};
    if (mine == true) query['mine'] = 1;
    if (userId != null && userId > 0) query['user_id'] = userId;
    final res = await ApiService.get(ApiConfig.superitems, query: query.isNotEmpty ? query : null);
    if (res is Map<String, dynamic>) {
      if (res['total_items'] != null) {
        totalAllItems = int.tryParse(res['total_items'].toString()) ?? 0;
      }
      if (res['max_images_per_item'] != null) {
        maxImagesPerItem = int.tryParse(res['max_images_per_item'].toString()) ?? 10;
      }
      if (res['max_description_chars'] != null) {
        maxDescriptionChars = int.tryParse(res['max_description_chars'].toString()) ?? 2000;
      }
    }
    final rawList = res is Map<String, dynamic> ? res['superitems'] : null;
    if (rawList is List) {
      return rawList
          .map((c) => Superitem.fromJson(c as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  static Future<ItemsResult> getItems({
    String? superitem,
    String? search,
    String? description,
    String? sort,
    Map<String, dynamic>? subFilters,
    int? userId,
    bool? mine,
    int page = 1,
    int limit = 12,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      'limit': limit,
    };
    if (sort != null && sort.isNotEmpty) {
      query['sort'] = sort;
    }
    if (superitem != null && superitem.isNotEmpty && superitem != 'all') {
      query['superitem'] = superitem;
    }
    if (search != null && search.isNotEmpty) {
      query['search'] = search;
    }
    if (description != null && description.isNotEmpty) {
      query['description'] = description;
    }
    if (subFilters != null && subFilters.isNotEmpty) {
      subFilters.forEach((key, val) {
        if (val != null && val.toString().trim().isNotEmpty) {
          query[key] = val.toString().trim();
        }
      });
    }
    if (userId != null && userId > 0) {
      query['user_id'] = userId;
    }
    if (mine == true) {
      query['mine'] = 1;
    }

    final res = await ApiService.get(ApiConfig.items, query: query);

    List<Item> list = [];
    int total = 0;
    int totalPages = 1;
    String startpageSection = 'all';

    if (res is Map<String, dynamic>) {
      if (res['startpage_section'] is String) {
        startpageSection = res['startpage_section'] as String;
      }
      final rawList = res['items'];
      if (rawList is List) {
        list = rawList
            .map((g) => Item.fromJson(g as Map<String, dynamic>))
            .toList();
      }
      final pagination = res['pagination'] as Map<String, dynamic>?;
      if (pagination != null) {
        total = pagination['total'] is int ? pagination['total'] : 0;
        totalPages = pagination['total_pages'] is int ? pagination['total_pages'] : 1;
      }
    }

    return ItemsResult(
      items: list,
      total: total,
      page: page,
      totalPages: totalPages,
      startpageSection: startpageSection,
    );
  }

  static Future<Item> getItem(int id) async {
    final res = await ApiService.get('${ApiConfig.items}/$id');
    return Item.fromJson(res as Map<String, dynamic>);
  }

  static Future<Item> createItem({
    required String title,
    String description = '',
    String superitem = 'car',
    bool isPublished = true,
    required List<XFile> images,
    Map<String, dynamic>? subitems,
    Map<String, String>? subitemUnits,
    void Function(int current, int total)? onProgress,
  }) async {
    // Convert XFiles to base64 JSON payload
    final imagePayload = <Map<String, String>>[];
    for (int i = 0; i < images.length; i++) {
      final file = images[i];
      onProgress?.call(i + 1, images.length);
      final bytes = await file.readAsBytes();
      final base64String = base64Encode(bytes);
      final ext = file.name.split('.').last.toLowerCase();
      final mime = (ext == 'png')
          ? 'image/png'
          : (ext == 'gif' ? 'image/gif' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));

      imagePayload.add({
        'name': file.name,
        'data': 'data:$mime;base64,$base64String',
      });
    }

    final body = {
      'title': title.trim(),
      'description': description.trim(),
      'superitem': superitem,
      'is_published': isPublished ? 1 : 0,
      'images': imagePayload,
      if (subitems != null && subitems.isNotEmpty) 'subitems': subitems,
      if (subitemUnits != null && subitemUnits.isNotEmpty) 'subitem_units': subitemUnits,
    };

    final res = await ApiService.post(ApiConfig.items, body: body);
    return Item.fromJson(res as Map<String, dynamic>);
  }

  static Future<Item> updateItem({
    required int id,
    required String title,
    String description = '',
    String? superitem,
    required bool isPublished,
    Map<String, dynamic>? subitems,
    Map<String, String>? subitemUnits,
  }) async {
    final body = {
      'title': title.trim(),
      'description': description.trim(),
      if (superitem != null && superitem.isNotEmpty) 'superitem': superitem,
      'is_published': isPublished ? 1 : 0,
      if (subitems != null && subitems.isNotEmpty) 'subitems': subitems,
      if (subitemUnits != null && subitemUnits.isNotEmpty) 'subitem_units': subitemUnits,
    };

    final res = await ApiService.put('${ApiConfig.items}/$id', body: body);
    return Item.fromJson(res as Map<String, dynamic>);
  }

  static Future<void> addItemImage({
    required int itemId,
    required XFile image,
  }) async {
    final bytes = await image.readAsBytes();
    final base64String = base64Encode(bytes);
    final ext = image.name.split('.').last.toLowerCase();
    final mime = (ext == 'png')
        ? 'image/png'
        : (ext == 'gif' ? 'image/gif' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));

    final body = {
      'name': image.name,
      'image': 'data:$mime;base64,$base64String',
    };

    await ApiService.post('${ApiConfig.items}/$itemId/images', body: body);
  }

  static Future<Item> replaceItemImage({
    required int itemId,
    required int imageId,
    required XFile image,
  }) async {
    final bytes = await image.readAsBytes();
    final base64String = base64Encode(bytes);
    final ext = image.name.split('.').last.toLowerCase();
    final mime = (ext == 'png')
        ? 'image/png'
        : (ext == 'gif' ? 'image/gif' : (ext == 'webp' ? 'image/webp' : 'image/jpeg'));

    final body = {
      'name': image.name,
      'image': 'data:$mime;base64,$base64String',
    };

    final res = await ApiService.post('${ApiConfig.items}/$itemId/images/$imageId/replace', body: body);
    return Item.fromJson(res as Map<String, dynamic>);
  }

  static Future<Item> reorderItemImage({
    required int itemId,
    required int imageId,
    String? direction,
    int? targetOrder,
  }) async {
    final body = <String, dynamic>{
      'image_id': imageId,
      if (direction != null) 'direction': direction,
      if (targetOrder != null) 'target_order': targetOrder,
    };

    final res = await ApiService.put('${ApiConfig.items}/$itemId/images/reorder', body: body);
    return Item.fromJson(res as Map<String, dynamic>);
  }

  static Future<void> deleteItemImage({
    required int itemId,
    required int imageId,
  }) async {
    await ApiService.delete('${ApiConfig.items}/$itemId/images/$imageId');
  }

  static Future<void> deleteItem(int id) async {
    await ApiService.delete('${ApiConfig.items}/$id');
  }

  static Future<String> downloadItemZip(int id) async {
    final response = await ApiService.getRaw(ApiConfig.itemDownload(id));
    final filename = 'upload-$id.zip';
    return await DownloadHelper.saveZipFile(filename, response.bodyBytes);
  }

  static Future<void> updatePublishStatus(int id, bool isPublished) async {
    await ApiService.put(ApiConfig.adminPublish(id), body: {
      'is_published': isPublished,
    });
  }

  static Future<void> recallUpload(int id) async {
    await ApiService.post(ApiConfig.adminRecall(id));
  }

  static Future<bool> toggleWatchlist(int itemId) async {
    final res = await ApiService.post(ApiConfig.watchlistToggle, body: {'item_id': itemId});
    if (res is Map<String, dynamic>) {
      return res['in_watchlist'] == true;
    }
    return false;
  }

  static Future<Map<String, dynamic>> getWatchlistData() async {
    final res = await ApiService.get(ApiConfig.watchlist);
    if (res is Map<String, dynamic>) {
      final rawList = res['items'];
      final items = (rawList is List)
          ? rawList.map((g) => Item.fromJson(g as Map<String, dynamic>)).toList()
          : <Item>[];
      final limit = res['limit'] is int ? res['limit'] as int : 10;
      return {'items': items, 'total': res['total'] ?? items.length, 'limit': limit};
    }
    return {'items': <Item>[], 'total': 0, 'limit': 10};
  }

  static Future<List<Item>> getWatchlist() async {
    final data = await getWatchlistData();
    return data['items'] as List<Item>;
  }

  static Future<void> reportItem({
    required int itemId,
    required String reason,
    required String details,
    required String captchaToken,
    required String captchaCode,
  }) async {
    await ApiService.post(
      ApiConfig.itemReport(itemId),
      body: {
        'reason': reason,
        'details': details,
        'captcha_token': captchaToken,
        'captcha': captchaCode,
      },
    );
  }
}
