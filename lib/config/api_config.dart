import 'package:flutter/foundation.dart';

/// Configuration constants for UserPortal REST API
class ApiConfig {
  static const String defaultProductionUrl = 'https://deeds.at/api';
  static const String defaultLocalLanUrl = 'http://172.22.105.252:8000/api';
  static const String defaultEmulatorUrl = 'http://10.0.2.2:8000/api';

  /// Custom base URL override if explicitly set
  static String? _customBaseUrl;

  /// Effective API base URL:
  /// - If explicitly configured, returns the custom URL
  /// - If on Web via LAN IP, points to that host on port 8000
  /// - Defaults to https://deeds.at/api on Native Mobile (APK)
  static const String _envApiUrl = String.fromEnvironment('API_URL');

  static String get baseUrl {
    if (_customBaseUrl != null && _customBaseUrl!.isNotEmpty) {
      return _customBaseUrl!;
    }
    if (_envApiUrl.isNotEmpty) {
      return _envApiUrl;
    }
    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty && host != 'localhost' && host != '127.0.0.1') {
        if (host == 'deeds.at' || host.endsWith('.deeds.at')) {
          return 'https://deeds.at/api';
        }
        final port = Uri.base.port;
        final portSuffix = (port == 80 || port == 443 || port == 0) ? '' : ':$port';
        final scheme = Uri.base.scheme.isNotEmpty ? Uri.base.scheme : 'http';
        return '$scheme://$host$portSuffix/api';
      }
      return 'http://localhost:8000/api';
    }
    // On native mobile APK / Android, default to production backend
    return defaultProductionUrl;
  }

  static set baseUrl(String value) {
    var clean = value.trim();
    if (clean.isEmpty) {
      _customBaseUrl = null;
      return;
    }
    while (clean.startsWith('/') && clean.contains('://')) {
      clean = clean.substring(1);
    }
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      clean = clean.contains('deeds.at') ? 'https://$clean' : 'http://$clean';
    }
    if (clean.endsWith('/')) {
      clean = clean.substring(0, clean.length - 1);
    }
    if (clean.endsWith('/index.php')) {
      clean = clean.substring(0, clean.length - 10);
    }
    if (!clean.endsWith('/api')) {
      clean = '$clean/api';
    }
    _customBaseUrl = clean;
  }

  /// Reset to factory default
  static void resetBaseUrl() {
    _customBaseUrl = null;
  }

  /// Host server root for serving uploaded image assets
  static String get serverRoot {
    final cur = baseUrl;
    if (cur.endsWith('/api/index.php')) {
      return cur.substring(0, cur.length - 14);
    }
    if (cur.endsWith('/api')) {
      return cur.substring(0, cur.length - 4);
    }
    return cur;
  }

  /// Construct an absolute URL for an uploaded file
  static String buildImageUrl(String? relativePath) {
    if (relativePath == null) return '';
    final trimmed = relativePath.trim();
    if (trimmed.isEmpty) return '';
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://') || trimmed.startsWith('data:')) {
      return trimmed;
    }
    var clean = trimmed;
    while (clean.startsWith('/')) {
      clean = clean.substring(1);
    }
    if (clean.startsWith('items/')) {
      clean = clean.substring(6);
    } else if (clean.startsWith('uploads/')) {
      clean = clean.substring(8);
    }
    while (clean.startsWith('/')) {
      clean = clean.substring(1);
    }
    final rawUrl = '$serverRoot/items/$clean';
    return Uri.encodeFull(rawUrl);
  }

  /// Construct a proxy URL for an image when facing cross-origin restrictions on Web
  static String buildProxyImageUrl(String targetUrl) {
    if (targetUrl.isEmpty || !kIsWeb) return targetUrl;
    if (!targetUrl.startsWith('http://') && !targetUrl.startsWith('https://')) {
      return targetUrl;
    }
    return '$serverRoot/api/image_proxy?url=${Uri.encodeComponent(targetUrl)}';
  }

  // Auth endpoints
  static const String login = '/auth/login';
  static const String verify2fa = '/auth/2fa';
  static const String register = '/auth/register';
  static const String me = '/auth/me';
  static const String logout = '/auth/logout';

  // Superitems & Items
  static const String superitems = '/superitems';
  static const String items = '/items';

  // Messages
  static const String messageThreads = '/messages/threads';
  static const String messageThread = '/messages/thread';
  static const String messageSend = '/messages';
  static const String unreadCount = '/messages/unread-count';

  // Profile & Countries
  static const String profile = '/profile';
  static const String profilePhoto = '/profile/photo';
  static const String profilePassword = '/profile/password';
  static const String countries = '/countries';
  static const String profile2fa = '/profile/2fa';
  static const String profileExportUploads = '/profile/export-uploads';

  // Download & Admin
  static String itemDownload(int id) => '/items/$id/download';
  static String itemReport(int id) => '/items/$id/report';
  static String adminPublish(int id) => '/admin/items/$id/publish';
  static String adminRecall(int id) => '/admin/items/$id/recall';

  // Security, Captcha, Watchlist & Support
  static const String captcha = '/captcha';
  static const String watchlist = '/watchlist';
  static const String watchlistToggle = '/watchlist/toggle';
  static const String messageSupport = '/messages/support';
}
