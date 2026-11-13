abstract class DownloadHelper {
  static Future<String> saveZipFile(String filename, List<int> bytes) async {
    throw UnsupportedError('Cannot save file on this platform');
  }
}

