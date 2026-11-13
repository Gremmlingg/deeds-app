import 'dart:io';
import 'package:path_provider/path_provider.dart';

class DownloadHelper {
  /// Saves binary bytes as a file into the Downloads or Documents directory.
  /// Returns the absolute path of the saved file.
  static Future<String> saveZipFile(String filename, List<int> bytes) async {
    // 1. Try public Download directory on Android
    if (Platform.isAndroid) {
      try {
        final publicDownload = Directory('/storage/emulated/0/Download');
        if (publicDownload.existsSync()) {
          final target = File('${publicDownload.path}/$filename');
          await target.writeAsBytes(bytes);
          return target.path;
        }
      } catch (_) {
        // Fall back to standard provider
      }
    }

    // 2. Try getDownloadsDirectory or application documents
    Directory? dir;
    try {
      dir = await getDownloadsDirectory();
    } catch (_) {}
    dir ??= await getApplicationDocumentsDirectory();

    final file = File('${dir.path}/$filename');
    await file.writeAsBytes(bytes);
    return file.path;
  }
}

