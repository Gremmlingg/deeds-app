import '../config/api_config.dart';
import 'api_service.dart';

class CaptchaChallenge {
  final String token;
  final String svg;
  final int expiresIn;

  CaptchaChallenge({
    required this.token,
    required this.svg,
    required this.expiresIn,
  });

  factory CaptchaChallenge.fromJson(Map<String, dynamic> json) {
    return CaptchaChallenge(
      token: json['captcha_token']?.toString() ?? '',
      svg: json['svg']?.toString() ?? '',
      expiresIn: (json['expires_in'] as num?)?.toInt() ?? 600,
    );
  }
}

class CaptchaService {
  static Future<CaptchaChallenge> fetchCaptcha() async {
    final res = await ApiService.get(ApiConfig.captcha);
    if (res is Map<String, dynamic>) {
      return CaptchaChallenge.fromJson(res);
    }
    throw Exception('Failed to load CAPTCHA challenge.');
  }
}
