import 'dart:convert';
import 'dart:typed_data';
import '../config/api_config.dart';
import '../models/country.dart';
import '../models/user.dart';
import 'api_service.dart';
import 'download_helper.dart';

class ProfileService {
  /// Update user's personal info and location
  static Future<User> updateProfile({
    String? nickname,
    String? bio,
    String? country,
    String? state,
    String? region,
    String? postcode,
    String? theme,
    String? language,
  }) async {
    final body = <String, dynamic>{};
    if (nickname != null) body['nickname'] = nickname.trim();
    if (bio != null) body['bio'] = bio.trim();
    if (country != null) body['country'] = country.trim();
    if (state != null) body['state'] = state.trim();
    if (region != null) body['region'] = region.trim();
    if (postcode != null) body['postcode'] = postcode.trim();
    if (theme != null) body['theme'] = theme.trim();
    if (language != null) body['language'] = language.trim();

    final res = await ApiService.put(ApiConfig.profile, body: body);
    return User.fromJson(res as Map<String, dynamic>);
  }

  /// Upload new avatar photo using base64 data URI
  static Future<User> uploadPhoto(Uint8List imageBytes, String filename) async {
    final isPng = filename.toLowerCase().endsWith('.png');
    final isWebp = filename.toLowerCase().endsWith('.webp');
    final isGif = filename.toLowerCase().endsWith('.gif');
    final mimeType = isPng ? 'image/png' : (isWebp ? 'image/webp' : (isGif ? 'image/gif' : 'image/jpeg'));
    final base64Str = base64Encode(imageBytes);
    final dataUri = 'data:$mimeType;base64,$base64Str';

    await ApiService.post(ApiConfig.profilePhoto, body: {'photo': dataUri});
    // Fetch fresh user profile
    final res = await ApiService.get(ApiConfig.profile);
    return User.fromJson(res as Map<String, dynamic>);
  }

  /// Delete avatar photo
  static Future<User> deletePhoto() async {
    await ApiService.delete(ApiConfig.profilePhoto);
    final res = await ApiService.get(ApiConfig.profile);
    return User.fromJson(res as Map<String, dynamic>);
  }

  /// Change account password
  static Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await ApiService.put(ApiConfig.profilePassword, body: {
      'current_password': currentPassword,
      'new_password': newPassword,
    });
  }

  /// Export all user uploads and metadata as a downloadable ZIP archive
  static Future<String> exportAllUploads() async {
    final response = await ApiService.getRaw(ApiConfig.profileExportUploads);
    final filename = 'uploads-backup-${DateTime.now().millisecondsSinceEpoch}.zip';
    return await DownloadHelper.saveZipFile(filename, response.bodyBytes);
  }

  /// Fetch allowed countries for user profile selection configured by admin
  static Future<List<CountryOption>> fetchCountries() async {
    try {
      final res = await ApiService.get(ApiConfig.countries);
      if (res is Map<String, dynamic> && res['countries'] is List) {
        final list = (res['countries'] as List)
            .map((item) => CountryOption.fromJson(item as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) return list;
      }
    } catch (_) {}
    return CountryOption.all;
  }
}
