import "dart:io";

class _AppHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return super.createHttpClient(context)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) {
        // Permit deeds.at, localhost, and LAN addresses
        if (host == "deeds.at" ||
            host == "www.deeds.at" ||
            host == "localhost" ||
            host == "127.0.0.1" ||
            host == "10.0.2.2" ||
            host.startsWith("192.168.") ||
            host.startsWith("172.") ||
            host.startsWith("10.")) {
          return true;
        }
        return false;
      };
  }
}

/// Setup global HttpOverrides for Android/Desktop
void setupHttpOverrides() {
  HttpOverrides.global = _AppHttpOverrides();
}
