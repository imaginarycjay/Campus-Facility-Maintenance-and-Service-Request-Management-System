import 'package:dio/dio.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, List<String>> fieldErrors;
  final bool isNetworkError;

  const ApiException({
    required this.message,
    this.statusCode,
    this.fieldErrors = const {},
    this.isNetworkError = false,
  });

  @override
  String toString() => message;

  /// Parses Django DRF's consistent error envelope:
  /// `{"detail": "...", "errors": {"field": ["..."]}}`
  factory ApiException.fromResponse({
    required int? statusCode,
    required dynamic data,
  }) {
    var message = 'Request failed (${statusCode ?? 'unknown error'}).';
    final fieldErrors = <String, List<String>>{};

    if (data is Map) {
      final rawDetail = data['detail'];
      if (rawDetail != null && rawDetail.toString().trim().isNotEmpty) {
        message = rawDetail.toString();
      }
      final rawErrors = data['errors'];
      if (rawErrors is Map) {
        rawErrors.forEach((key, value) {
          if (value is List) {
            fieldErrors[key.toString()] = value.map((e) => e.toString()).toList();
          } else if (value != null) {
            fieldErrors[key.toString()] = [value.toString()];
          }
        });
        if ((rawDetail == null || rawDetail == 'Validation or request error.') &&
            fieldErrors.isNotEmpty) {
          final firstEntry = fieldErrors.entries.first;
          if (firstEntry.value.isNotEmpty) {
            message = firstEntry.key == 'non_field_errors'
                ? firstEntry.value.first
                : '${firstEntry.key}: ${firstEntry.value.first}';
          }
        }
      }
    } else if (data is String && data.trim().isNotEmpty) {
      message = data;
    }

    return ApiException(
      message: message,
      statusCode: statusCode,
      fieldErrors: fieldErrors,
    );
  }
}

ApiException parseDioError(DioException error) {
  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.connectionError:
      return const ApiException(
        message: 'Unable to reach the server. Please check your internet connection and try again.',
        isNetworkError: true,
      );
    case DioExceptionType.badResponse:
      return ApiException.fromResponse(
        statusCode: error.response?.statusCode,
        data: error.response?.data,
      );
    case DioExceptionType.cancel:
      return const ApiException(message: 'Request was cancelled.');
    case DioExceptionType.badCertificate:
      return const ApiException(
        message: 'Secure certificate check failed.',
        isNetworkError: true,
      );
    case DioExceptionType.transformTimeout:
    case DioExceptionType.unknown:
      return const ApiException(
        message: 'Unable to reach the server. Check your network connection.',
        isNetworkError: true,
      );
  }
}
