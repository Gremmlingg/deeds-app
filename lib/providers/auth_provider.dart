import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/message_service.dart';
import '../services/profile_service.dart';
import '../services/storage_service.dart';

class AuthProvider extends ChangeNotifier {
  User? _currentUser;
  bool _isLoading = true;
  String? _errorMessage;
  int _unreadMessagesCount = 0;

  User? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;

  @visibleForTesting
  void setUserForTesting(User? user) {
    _currentUser = user;
  }
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  int get unreadMessagesCount => _currentUser?.unreadMessages ?? _unreadMessagesCount;

  Future<void> init() async {
    _isLoading = true;
    notifyListeners();

    final token = await StorageService.getToken();
    if (token != null && token.isNotEmpty) {
      _currentUser = await AuthService.getCurrentUser();
    }

    _isLoading = false;
    notifyListeners();
  }

  Future<AuthResult> login(String nickname, String password, {String? twoFactorCode}) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final result = await AuthService.login(
      nickname: nickname,
      password: password,
      twoFactorCode: twoFactorCode,
    );

    if (result.isSuccess && result.user != null) {
      _currentUser = result.user;
    } else if (!result.isTwoFactorRequired) {
      _errorMessage = result.errorMessage;
    }

    _isLoading = false;
    notifyListeners();
    return result;
  }

  Future<AuthResult> verify2fa(String twoFactorToken, String code) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final result = await AuthService.verify2fa(
      twoFactorToken: twoFactorToken,
      code: code,
    );

    if (result.isSuccess && result.user != null) {
      _currentUser = result.user;
    } else {
      _errorMessage = result.errorMessage;
    }

    _isLoading = false;
    notifyListeners();
    return result;
  }

  Future<AuthResult> register({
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
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final result = await AuthService.register(
      nickname: nickname,
      password: password,
      bio: bio,
      country: country,
      state: state,
      region: region,
      postcode: postcode,
      captchaToken: captchaToken,
      captchaCode: captchaCode,
    );

    if (result.isSuccess && result.user != null) {
      _currentUser = result.user;
    } else {
      _errorMessage = result.errorMessage;
    }

    _isLoading = false;
    notifyListeners();
    return result;
  }

  Future<void> refreshUser() async {
    final user = await AuthService.getCurrentUser();
    if (user != null) {
      _currentUser = user;
      _unreadMessagesCount = user.unreadMessages;
      notifyListeners();
    }
  }

  Future<void> refreshUnreadCount() async {
    try {
      final count = await MessageService.getUnreadCount();
      setUnreadCount(count);
    } catch (_) {}
  }

  void setUnreadCount(int count) {
    if (_unreadMessagesCount != count || (_currentUser != null && _currentUser!.unreadMessages != count)) {
      _unreadMessagesCount = count;
      if (_currentUser != null) {
        _currentUser = _currentUser!.copyWith(unreadMessages: count);
      }
      notifyListeners();
    }
  }

  Future<void> updateProfile({
    String? nickname,
    String? bio,
    String? country,
    String? state,
    String? region,
    String? postcode,
    String? theme,
    String? language,
  }) async {
    final updated = await ProfileService.updateProfile(
      nickname: nickname,
      bio: bio,
      country: country,
      state: state,
      region: region,
      postcode: postcode,
      theme: theme,
      language: language,
    );
    _currentUser = updated;
    await StorageService.saveUser(updated);
    notifyListeners();
  }

  Future<void> updateProfilePhoto(Uint8List bytes, String filename) async {
    final updated = await ProfileService.uploadPhoto(bytes, filename);
    _currentUser = updated;
    await StorageService.saveUser(updated);
    notifyListeners();
  }

  Future<void> deleteProfilePhoto() async {
    final updated = await ProfileService.deletePhoto();
    _currentUser = updated;
    await StorageService.saveUser(updated);
    notifyListeners();
  }

  Future<void> logout() async {
    await AuthService.logout();
    _currentUser = null;
    notifyListeners();
  }

  Future<bool> deleteAccount() async {
    final success = await AuthService.deleteAccount();
    _currentUser = null;
    _unreadMessagesCount = 0;
    notifyListeners();
    return success;
  }
}
