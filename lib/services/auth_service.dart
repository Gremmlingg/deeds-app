import '../config/api_config.dart';
import '../models/user.dart';
import 'api_service.dart';
import 'storage_service.dart';

class AuthResult {
  final bool isSuccess;
  final bool isTwoFactorRequired;
  final String? twoFactorToken;
  final User? user;
  final String? token;
  final String? errorMessage;

  AuthResult({
    required this.isSuccess,
    this.isTwoFactorRequired = false,
    this.twoFactorToken,
    this.user,
    this.token,
    this.errorMessage,
  });
}

class AuthService {
  static Future<AuthResult> login({
    required String nickname,
    required String password,
    String? twoFactorCode,
    String deviceName = 'Flutter Mobile',
  }) async {
    try {
      final body = <String, dynamic>{
        'nickname': nickname.trim(),
        'password': password,
        'device_name': deviceName,
      };
      if (twoFactorCode != null && twoFactorCode.trim().isNotEmpty) {
        body['two_factor_code'] = twoFactorCode.trim();
      }
      final res = await ApiService.post(ApiConfig.login, body: body);

      if (res is Map<String, dynamic>) {
        // Check for 2FA requirement
        if (res['two_factor_required'] == true) {
          return AuthResult(
            isSuccess: false,
            isTwoFactorRequired: true,
            twoFactorToken: res['two_factor_token'],
          );
        }

        // Standard successful login
        final token = res['token'] as String?;
        final userData = res['user'] as Map<String, dynamic>?;

        if (token != null && userData != null) {
          final user = User.fromJson(userData);
          await StorageService.saveToken(token);
          await StorageService.saveUser(user);
          return AuthResult(
            isSuccess: true,
            token: token,
            user: user,
          );
        }
      }

      return AuthResult(isSuccess: false, errorMessage: 'Unexpected response format.');
    } catch (e) {
      return AuthResult(isSuccess: false, errorMessage: e.toString());
    }
  }

  static Future<AuthResult> verify2fa({
    required String twoFactorToken,
    required String code,
  }) async {
    try {
      final res = await ApiService.post(ApiConfig.verify2fa, body: {
        'two_factor_token': twoFactorToken,
        'code': code.trim(),
      });

      if (res is Map<String, dynamic>) {
        final token = res['token'] as String?;
        final userData = res['user'] as Map<String, dynamic>?;

        if (token != null && userData != null) {
          final user = User.fromJson(userData);
          await StorageService.saveToken(token);
          await StorageService.saveUser(user);
          return AuthResult(
            isSuccess: true,
            token: token,
            user: user,
          );
        }
      }

      return AuthResult(isSuccess: false, errorMessage: '2FA verification failed.');
    } catch (e) {
      return AuthResult(isSuccess: false, errorMessage: e.toString());
    }
  }

  static Future<AuthResult> register({
    required String nickname,
    required String password,
    String bio = '',
    String country = '',
    String state = '',
    String region = '',
    String postcode = '',
    String captchaToken = '',
    String captchaCode = '',
  }) async {
    try {
      final body = <String, dynamic>{
        'nickname': nickname.trim(),
        'password': password,
        'bio': bio.trim(),
        'country': country.trim(),
        'state': state.trim(),
        'region': region.trim(),
        'postcode': postcode.trim(),
      };
      if (captchaToken.isNotEmpty) body['captcha_token'] = captchaToken;
      if (captchaCode.isNotEmpty) body['captcha'] = captchaCode;

      final res = await ApiService.post(ApiConfig.register, body: body);

      if (res is Map<String, dynamic>) {
        final token = res['token'] as String?;
        final userData = res['user'] as Map<String, dynamic>?;

        if (token != null && userData != null) {
          final user = User.fromJson(userData);
          await StorageService.saveToken(token);
          await StorageService.saveUser(user);
          return AuthResult(
            isSuccess: true,
            token: token,
            user: user,
          );
        }
      }

      return AuthResult(isSuccess: false, errorMessage: 'Registration failed.');
    } catch (e) {
      return AuthResult(isSuccess: false, errorMessage: e.toString());
    }
  }

  static Future<User?> getCurrentUser() async {
    try {
      final res = await ApiService.get(ApiConfig.me);
      if (res is Map<String, dynamic>) {
        final user = User.fromJson(res);
        await StorageService.saveUser(user);
        return user;
      }
    } catch (_) {}
    return await StorageService.getUser();
  }

  static Future<void> logout() async {
    try {
      await ApiService.post(ApiConfig.logout);
    } catch (_) {}
    await StorageService.clearToken();
    await StorageService.clearUser();
  }

  static Future<bool> deleteAccount() async {
    await ApiService.delete('/profile');
    await StorageService.clearToken();
    await StorageService.clearUser();
    return true;
  }
}
