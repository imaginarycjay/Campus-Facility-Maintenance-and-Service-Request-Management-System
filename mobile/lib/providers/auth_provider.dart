import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/api_client.dart';
import '../core/api_exception.dart';
import '../core/secure_storage.dart';
import '../models/user.dart';

enum AuthStatus { initializing, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  final SecureStorageService storage;
  final ApiClient apiClient;

  AuthStatus _status = AuthStatus.initializing;
  AppUser? _user;
  String _baseUrl = SecureStorageService.defaultBaseUrl;
  bool _isBusy = false;
  String? _errorMessage;
  String? _sessionExpiredMessage;

  AuthProvider({
    required this.storage,
    required this.apiClient,
  }) {
    apiClient.onUnauthorized = handleSessionExpired;
  }

  AuthStatus get status => _status;
  AppUser? get user => _user;
  String get baseUrl => _baseUrl;
  bool get isBusy => _isBusy;
  String? get errorMessage => _errorMessage;
  String? get sessionExpiredMessage => _sessionExpiredMessage;
  bool get isAuthenticated => _status == AuthStatus.authenticated && _user != null;

  void clearMessages() {
    _errorMessage = null;
    _sessionExpiredMessage = null;
    notifyListeners();
  }

  Future<void> restoreSession() async {
    _status = AuthStatus.initializing;
    notifyListeners();

    _baseUrl = await storage.readBaseUrl();
    apiClient.setBaseUrl(_baseUrl);

    final token = await storage.readToken();
    if (token == null || token.isEmpty) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    try {
      _user = await apiClient.fetchMe();
      _status = AuthStatus.authenticated;
      _errorMessage = null;
      _sessionExpiredMessage = null;
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await storage.deleteToken();
        _user = null;
        _status = AuthStatus.unauthenticated;
        _sessionExpiredMessage = 'Your previous session expired. Please sign in again.';
      } else {
        // Server might be temporarily unreachable; keep token or force clean re-auth
        _user = null;
        _status = AuthStatus.unauthenticated;
        _errorMessage = e.message;
      }
    }
    notifyListeners();
  }

  Future<bool> login({
    required String username,
    required String password,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    _sessionExpiredMessage = null;
    notifyListeners();

    try {
      final result = await apiClient.login(
        username: username.trim(),
        password: password,
      );
      await storage.saveToken(result.token);
      _user = result.user;
      _status = AuthStatus.authenticated;
      _isBusy = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isBusy = false;
      notifyListeners();
      return false;
    }
  }

  Future<bool> register({
    required String username,
    required String password,
    required String email,
    required String firstName,
    required String lastName,
    String department = '',
    String phoneNumber = '',
  }) async {
    _isBusy = true;
    _errorMessage = null;
    _sessionExpiredMessage = null;
    notifyListeners();

    try {
      final result = await apiClient.register(
        username: username.trim(),
        password: password,
        email: email.trim(),
        firstName: firstName.trim(),
        lastName: lastName.trim(),
        department: department.trim(),
        phoneNumber: phoneNumber.trim(),
      );
      await storage.saveToken(result.token);
      _user = result.user;
      _status = AuthStatus.authenticated;
      _isBusy = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isBusy = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    try {
      await apiClient.logout();
    } catch (_) {
      // Proceed with local credential removal even if server is unreachable
    }
    await storage.deleteToken();
    _user = null;
    _errorMessage = null;
    _sessionExpiredMessage = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<String?> updateProfile({
    String? firstName,
    String? lastName,
    String? email,
    String? department,
    String? phoneNumber,
    File? avatarFile,
  }) async {
    _isBusy = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _user = await apiClient.updateProfile(
        firstName: firstName?.trim(),
        lastName: lastName?.trim(),
        email: email?.trim(),
        department: department?.trim(),
        phoneNumber: phoneNumber?.trim(),
        avatarFile: avatarFile,
      );
      _isBusy = false;
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isBusy = false;
      notifyListeners();
      return e.message;
    }
  }

  Future<void> updateBaseUrl(String newUrl) async {
    final normalized = SecureStorageService.normalizeBaseUrl(newUrl);
    await storage.saveBaseUrl(normalized);
    _baseUrl = normalized;
    apiClient.setBaseUrl(normalized);
    notifyListeners();
  }

  Future<bool> testConnection(String candidateUrl) async {
    final previousUrl = apiClient.baseUrl;
    apiClient.setBaseUrl(candidateUrl);
    try {
      final ok = await apiClient.healthCheck();
      if (!ok) {
        apiClient.setBaseUrl(previousUrl);
      } else {
        await storage.saveBaseUrl(candidateUrl);
        _baseUrl = SecureStorageService.normalizeBaseUrl(candidateUrl);
        notifyListeners();
      }
      return ok;
    } catch (_) {
      apiClient.setBaseUrl(previousUrl);
      return false;
    }
  }

  Future<void> handleSessionExpired() async {
    if (_status == AuthStatus.unauthenticated) return;
    await storage.deleteToken();
    _user = null;
    _status = AuthStatus.unauthenticated;
    _sessionExpiredMessage = 'Your session has expired. Please sign in again.';
    notifyListeners();
  }
}
