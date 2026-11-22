import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import '../core/network/api_client.dart';
import '../core/services/storage_service.dart';
import '../data/models/user_model.dart';
import '../core/network/api_error.dart';
import '../data/repositories/auth_repository.dart';

class AuthProvider with ChangeNotifier {
  Future<bool> socialLogin(String provider) async {
    _setLoading(true);
    _errorMessage = null;
    try {
      _currentUser = await authRepository.socialLogin(provider);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      return false;
    } finally {
      _setLoading(false);
    }
  }

  final AuthRepository authRepository;

  UserModel? _currentUser;
  bool _isLoading = false;
  bool _isInitialized = false;
  String? _errorMessage;
  late final Future<void> _initialization;
  Future<bool>? sessionValidation;

  AuthProvider({required this.authRepository}) {
    ApiClient.onSessionExpired = _handleSessionExpired;
    _initialization = _loadUserFromStorage();
  }

  void _handleSessionExpired() {
    if (_currentUser == null) return;
    _currentUser = null;
    notifyListeners();
  }

  @override
  void dispose() {
    if (ApiClient.onSessionExpired == _handleSessionExpired) {
      ApiClient.onSessionExpired = null;
    }
    super.dispose();
  }

  UserModel? get currentUser => _currentUser;
  bool get isAuthenticated => _currentUser != null;
  bool get isLoading => _isLoading;
  bool get isInitialized => _isInitialized;
  String? get errorMessage => _errorMessage;
  Future<void> get initialization => _initialization;
  Future<void> warmUpRegistration() => authRepository.warmUpRegistration();

  Future<void> _loadUserFromStorage() async {
    try {
      final results = await Future.wait([
        StorageService.getUser(),
        StorageService.getToken(),
      ]);
      final userMap = results[0] as Map<String, dynamic>?;
      final token = results[1] as String?;

      if (userMap != null && token != null && token.isNotEmpty) {
        _currentUser = UserModel.fromJson(userMap, token: token);
        notifyListeners();
        // Restore the local session immediately; a cold server must not hold
        // the splash screen open. ApiClient refreshes expired access tokens.
        sessionValidation = refreshCurrentUser();
        unawaited(sessionValidation);
      }
    } finally {
      _isInitialized = true;
      notifyListeners();
    }
  }

  Future<bool> refreshCurrentUser() async {
    final user = _currentUser;
    if (user == null || user.id.isEmpty) return false;

    try {
      final updated = await authRepository.getSingleUser(user.id);
      if (_currentUser?.id != user.id) return false;
      _currentUser = updated;
      notifyListeners();
      return true;
    } catch (error) {
      // A 401 means the persisted JWT is expired, malformed, or was signed
      // with an old server secret. Do not keep retrying protected endpoints
      // with credentials the server has already rejected.
      if (error is DioException && error.response?.statusCode == 401) {
        if (_currentUser?.id != user.id) return false;
        await StorageService.clearAuth();
        _currentUser = null;
        notifyListeners();
        return false;
      }

      // Keep the locally restored session during temporary network failures.
      return false;
    }
  }

  Future<bool> login(String email, String password) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final user = await authRepository.login(email: email, password: password);
      if (!user.isVerified || user.token == null || user.token!.isEmpty) {
        _currentUser = null;
        _errorMessage = 'Bitte verifizieren Sie zuerst Ihr Konto.';
        _setLoading(false);
        return false;
      }
      _currentUser = user;
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> register(
    String name,
    String email,
    String password, {
    String? phoneNumber,
    bool isRestaurantOwner = false,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final user = await authRepository.register(
        name: name,
        email: email,
        password: password,
        phoneNumber: phoneNumber,
        isRestaurantOwner: isRestaurantOwner,
      );
      _currentUser = user;
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> forgotPassword(String email) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await authRepository.forgotPassword(email);
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> verifyOtp(String email, String code) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      _currentUser = await authRepository.verifyOtp(email: email, code: code);
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  /// Returns the reset token for [resetPassword], or null when the code is
  /// rejected. Unlike [verifyOtp], this never creates a session.
  Future<String?> verifyResetCode(String email, String code) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      final token = await authRepository.verifyResetCode(
        email: email,
        code: code,
      );
      _setLoading(false);
      return token;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return null;
    }
  }

  Future<bool> deleteAccount() async {
    if (_currentUser == null) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      await authRepository.deleteAccount();
      await StorageService.clearAuth();
      _currentUser = null;
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> resetPassword(
    String email,
    String password, {
    String? token,
  }) async {
    _setLoading(true);
    _errorMessage = null;

    try {
      await authRepository.resetPassword(
        email: email,
        password: password,
        token: token,
      );
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> changePassword(
    String currentPassword,
    String newPassword,
  ) async {
    if (_currentUser == null) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      await authRepository.changePassword(
        userId: _currentUser!.id,
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<bool> updateProfile({
    String? name,
    String? phoneNumber,
    String? country,
    String? cityState,
    File? avatarFile,
    Uint8List? avatarBytes,
    String? avatarName,
  }) async {
    if (_currentUser == null) return false;
    _setLoading(true);
    _errorMessage = null;

    try {
      final updatedUser = await authRepository.updateProfile(
        userId: _currentUser!.id,
        name: name,
        phoneNumber: phoneNumber,
        country: country,
        cityState: cityState,
        avatarFile: avatarFile,
        avatarBytes: avatarBytes,
        avatarName: avatarName,
      );
      _currentUser = updatedUser;
      _setLoading(false);
      return true;
    } catch (e) {
      _errorMessage = friendlyApiError(e);
      _setLoading(false);
      return false;
    }
  }

  Future<void> logout() async {
    await StorageService.clearAuth();
    _currentUser = null;
    notifyListeners();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}
