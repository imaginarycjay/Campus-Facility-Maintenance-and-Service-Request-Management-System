import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStorageService {
  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://campus-maintenance-api-cswm.onrender.com',
  );
  static const String _tokenKey = 'auth_token';
  static const String _baseUrlKey = 'api_base_url';

  final FlutterSecureStorage _storage;

  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(encryptedSharedPreferences: true),
            );

  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  Future<String?> readToken() async {
    return _storage.read(key: _tokenKey);
  }

  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }

  Future<void> saveBaseUrl(String url) async {
    final normalized = normalizeBaseUrl(url);
    await _storage.write(key: _baseUrlKey, value: normalized);
  }

  Future<String> readBaseUrl() async {
    final saved = await _storage.read(key: _baseUrlKey);
    if (saved == null || saved.trim().isEmpty) {
      return defaultBaseUrl;
    }
    final normalized = normalizeBaseUrl(saved);
    if (defaultBaseUrl.startsWith('https://') &&
        (normalized.startsWith('http://127.0.0.1') ||
            normalized.startsWith('http://localhost') ||
            normalized.startsWith('http://10.') ||
            normalized.startsWith('http://192.168.'))) {
      return defaultBaseUrl;
    }
    return normalized;
  }

  static String normalizeBaseUrl(String url) {
    var cleaned = url.trim();
    while (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned.isEmpty ? defaultBaseUrl : cleaned;
  }
}
