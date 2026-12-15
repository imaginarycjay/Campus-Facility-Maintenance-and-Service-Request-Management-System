import 'dart:io';

import 'package:dio/dio.dart';

import '../models/app_notification.dart';
import '../models/facility.dart';
import '../models/service_request.dart';
import '../models/user.dart';
import 'api_exception.dart';
import 'secure_storage.dart';

class AuthResponse {
  final String token;
  final AppUser user;

  const AuthResponse({required this.token, required this.user});
}

class ApiClient {
  final SecureStorageService storage;
  final Dio _dio;
  void Function()? onUnauthorized;

  ApiClient({
    required this.storage,
    String initialBaseUrl = SecureStorageService.defaultBaseUrl,
    this.onUnauthorized,
  }) : _dio = Dio(
          BaseOptions(
            baseUrl: initialBaseUrl,
            connectTimeout: const Duration(seconds: 45),
            receiveTimeout: const Duration(seconds: 60),
            headers: {'Accept': 'application/json'},
          ),
        ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final isPublicAuth = options.path.endsWith('/api/auth/login/') ||
              options.path.endsWith('/api/auth/register/') ||
              options.path.endsWith('/api/health/');
          if (!isPublicAuth) {
            final token = await storage.readToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Token $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final status = error.response?.statusCode;
          final isLogin = error.requestOptions.path.endsWith('/api/auth/login/');
          if (status == 401 && !isLogin) {
            onUnauthorized?.call();
          }
          handler.next(error);
        },
      ),
    );
  }

  String get baseUrl => _dio.options.baseUrl;

  void setBaseUrl(String url) {
    _dio.options.baseUrl = SecureStorageService.normalizeBaseUrl(url);
  }

  String resolveMediaUrl(String rawUrl) {
    if (rawUrl.isEmpty ||
        rawUrl.startsWith('http://') ||
        rawUrl.startsWith('https://')) {
      return rawUrl;
    }
    final normalizedPath = rawUrl.startsWith('/') ? rawUrl : '/$rawUrl';
    return '$baseUrl$normalizedPath';
  }

  List<dynamic> _extractList(dynamic data) {
    if (data is Map && data['results'] is List) {
      return data['results'] as List<dynamic>;
    }
    if (data is List) {
      return data;
    }
    return const [];
  }

  Future<T> _guard<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } on DioException catch (e) {
      throw parseDioError(e);
    }
  }

  // ---- System & Auth ----

  Future<bool> healthCheck() async {
    return _guard(() async {
      final res = await _dio.get('/api/health/');
      return res.statusCode == 200;
    });
  }

  Future<AuthResponse> login({
    required String username,
    required String password,
  }) async {
    return _guard(() async {
      final res = await _dio.post(
        '/api/auth/login/',
        data: {'username': username, 'password': password},
      );
      final map = res.data as Map<String, dynamic>;
      return AuthResponse(
        token: map['token'] as String,
        user: AppUser.fromJson(map['user'] as Map<String, dynamic>),
      );
    });
  }

  Future<AuthResponse> register({
    required String username,
    required String password,
    required String email,
    required String firstName,
    required String lastName,
    String department = '',
    String phoneNumber = '',
  }) async {
    return _guard(() async {
      final res = await _dio.post(
        '/api/auth/register/',
        data: {
          'username': username,
          'password': password,
          'email': email,
          'first_name': firstName,
          'last_name': lastName,
          'department': department,
          'phone_number': phoneNumber,
        },
      );
      final map = res.data as Map<String, dynamic>;
      return AuthResponse(
        token: map['token'] as String,
        user: AppUser.fromJson(map['user'] as Map<String, dynamic>),
      );
    });
  }

  Future<void> logout() async {
    await _guard(() async {
      await _dio.post('/api/auth/logout/');
    });
  }

  Future<AppUser> fetchMe() async {
    return _guard(() async {
      final res = await _dio.get('/api/auth/me/');
      return AppUser.fromJson(res.data as Map<String, dynamic>);
    });
  }

  Future<AppUser> updateProfile({
    String? firstName,
    String? lastName,
    String? email,
    String? department,
    String? phoneNumber,
    File? avatarFile,
  }) async {
    return _guard(() async {
      final fields = <String, dynamic>{};
      if (firstName != null) fields['first_name'] = firstName;
      if (lastName != null) fields['last_name'] = lastName;
      if (email != null) fields['email'] = email;
      if (department != null) fields['department'] = department;
      if (phoneNumber != null) fields['phone_number'] = phoneNumber;

      dynamic payload = fields;
      if (avatarFile != null) {
        final fileName = avatarFile.path.split(Platform.pathSeparator).last;
        fields['avatar'] = await MultipartFile.fromFile(
          avatarFile.path,
          filename: fileName,
        );
        payload = FormData.fromMap(fields);
      }

      final res = await _dio.patch('/api/auth/me/', data: payload);
      return AppUser.fromJson(res.data as Map<String, dynamic>);
    });
  }

  // ---- Facilities ----

  Future<List<Building>> fetchBuildings() async {
    return _guard(() async {
      final res = await _dio.get('/api/facilities/buildings/', queryParameters: {'is_active': true});
      return _extractList(res.data)
          .map((item) => Building.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<Room>> fetchRooms({int? buildingId}) async {
    return _guard(() async {
      final params = <String, dynamic>{'is_active': true};
      if (buildingId != null) {
        params['building'] = buildingId;
      }
      final res = await _dio.get('/api/facilities/rooms/', queryParameters: params);
      return _extractList(res.data)
          .map((item) => Room.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  Future<List<MaintenanceCategory>> fetchCategories() async {
    return _guard(() async {
      final res = await _dio.get('/api/facilities/categories/', queryParameters: {'is_active': true});
      return _extractList(res.data)
          .map((item) => MaintenanceCategory.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  // ---- Service Requests ----

  Future<List<ServiceRequest>> fetchRequests({
    String? status,
    String? search,
    String? scope,
  }) async {
    return _guard(() async {
      final params = <String, dynamic>{};
      if (status != null && status.isNotEmpty) {
        params['status'] = status;
      }
      if (search != null && search.trim().isNotEmpty) {
        params['search'] = search.trim();
      }
      if (scope != null && scope.isNotEmpty) {
        params['scope'] = scope;
      }
      final res = await _dio.get('/api/requests/', queryParameters: params);
      return _extractList(res.data)
          .map((item) => ServiceRequest.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  Future<ServiceRequest> fetchRequestDetail(int id) async {
    return _guard(() async {
      final res = await _dio.get('/api/requests/$id/');
      return ServiceRequest.fromJson(res.data as Map<String, dynamic>);
    });
  }

  Future<ServiceRequest> createRequest({
    required int roomId,
    required int categoryId,
    required String title,
    required String description,
    required String priority,
  }) async {
    return _guard(() async {
      final res = await _dio.post(
        '/api/requests/',
        data: {
          'room': roomId,
          'category': categoryId,
          'title': title,
          'description': description,
          'priority': priority,
        },
      );
      return ServiceRequest.fromJson(res.data as Map<String, dynamic>);
    });
  }

  Future<ServiceRequest> updateRequest(
    int id, {
    required int roomId,
    required int categoryId,
    required String title,
    required String description,
    required String priority,
  }) async {
    return _guard(() async {
      final res = await _dio.patch(
        '/api/requests/$id/',
        data: {
          'room': roomId,
          'category': categoryId,
          'title': title,
          'description': description,
          'priority': priority,
        },
      );
      return ServiceRequest.fromJson(res.data as Map<String, dynamic>);
    });
  }

  Future<RequestAttachment> uploadAttachment(
    int requestId, {
    required File file,
    required String attachmentType,
    String caption = '',
  }) async {
    return _guard(() async {
      final fileName = file.path.split(Platform.pathSeparator).last;
      final formData = FormData.fromMap({
        'attachment_type': attachmentType,
        'caption': caption,
        'image': await MultipartFile.fromFile(file.path, filename: fileName),
      });
      final res = await _dio.post(
        '/api/requests/$requestId/attachments/',
        data: formData,
      );
      return RequestAttachment.fromJson(res.data as Map<String, dynamic>);
    });
  }

  Future<ServiceRequest> transitionRequest(
    int requestId, {
    required String toStatus,
    String remarks = '',
    String? workNotes,
  }) async {
    return _guard(() async {
      final payload = <String, dynamic>{
        'to_status': toStatus,
        'remarks': remarks,
      };
      if (workNotes != null && workNotes.trim().isNotEmpty) {
        payload['work_notes'] = workNotes.trim();
      }
      final res = await _dio.post(
        '/api/requests/$requestId/transition/',
        data: payload,
      );
      return ServiceRequest.fromJson(res.data as Map<String, dynamic>);
    });
  }

  // ---- Notifications ----

  Future<List<AppNotification>> fetchNotifications({bool? isRead}) async {
    return _guard(() async {
      final params = <String, dynamic>{};
      if (isRead != null) {
        params['is_read'] = isRead;
      }
      final res = await _dio.get('/api/notifications/', queryParameters: params);
      return _extractList(res.data)
          .map((item) => AppNotification.fromJson(item as Map<String, dynamic>))
          .toList();
    });
  }

  Future<AppNotification> markNotificationRead(int id) async {
    return _guard(() async {
      final res = await _dio.post('/api/notifications/$id/read/');
      return AppNotification.fromJson(res.data as Map<String, dynamic>);
    });
  }

  Future<void> markAllNotificationsRead() async {
    await _guard(() async {
      await _dio.post('/api/notifications/read-all/');
    });
  }
}
