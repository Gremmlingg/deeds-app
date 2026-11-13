import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Service providing cross-platform share functionality:
/// - On Android APK: invokes native Intent.ACTION_SEND chooser via MethodChannel
/// - Fallback: copies link to device Clipboard
class ShareService {
  static const MethodChannel _channel = MethodChannel('at.deeds.app/share');

  /// Share text/URL with optional subject title
  static Future<bool> share({
    required String text,
    String? subject,
  }) async {
    if (!kIsWeb) {
      try {
        final res = await _channel.invokeMethod<bool>('share', {
          'text': text,
          'subject': subject ?? '',
        });
        if (res == true) return true;
      } catch (e) {
        // Fallback to clipboard if native intent fails
        debugPrint('Native share invocation failed: $e');
      }
    }

    // Always ensure link is copied to clipboard as fallback
    try {
      await Clipboard.setData(ClipboardData(text: text));
      return true;
    } catch (_) {
      return false;
    }
  }
}
