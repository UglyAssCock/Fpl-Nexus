import 'package:dio/dio.dart';

enum ApiErrorKind {
  offline,
  timeout,
  rateLimited,
  unauthorized,
  forbidden,
  notFound,
  server,
  gameUpdating,
  badResponse,
  rejected,
  unknown,
}

/// Normalised error thrown by the data layer. The UI only ever deals with
/// this type, never with raw Dio errors.
class ApiException implements Exception {
  const ApiException(this.kind, this.message, {this.statusCode, this.details});

  final ApiErrorKind kind;
  final String message;
  final int? statusCode;

  /// Server-provided detail (e.g. why FPL rejected a transfer).
  final String? details;

  bool get isAuthError =>
      kind == ApiErrorKind.unauthorized || kind == ApiErrorKind.forbidden;

  bool get isRetryable =>
      kind == ApiErrorKind.offline ||
      kind == ApiErrorKind.timeout ||
      kind == ApiErrorKind.rateLimited ||
      kind == ApiErrorKind.server ||
      kind == ApiErrorKind.gameUpdating;

  String get title => switch (kind) {
        ApiErrorKind.offline => 'You are offline',
        ApiErrorKind.timeout => 'Connection timed out',
        ApiErrorKind.rateLimited => 'Too many requests',
        ApiErrorKind.unauthorized => 'Sign-in required',
        ApiErrorKind.forbidden => 'Access denied',
        ApiErrorKind.notFound => 'Not found',
        ApiErrorKind.server => 'FPL is having problems',
        ApiErrorKind.gameUpdating => 'The game is updating',
        ApiErrorKind.badResponse => 'Unexpected response',
        ApiErrorKind.rejected => 'Request rejected',
        ApiErrorKind.unknown => 'Something went wrong',
      };

  @override
  String toString() =>
      'ApiException($kind, $statusCode): $message${details != null ? ' — $details' : ''}';

  static ApiException from(Object error) {
    if (error is ApiException) return error;
    if (error is DioException) return _fromDio(error);
    if (error is FormatException || error is TypeError) {
      return ApiException(
        ApiErrorKind.badResponse,
        'FPL returned data in an unexpected format.',
        details: error.toString(),
      );
    }
    return ApiException(ApiErrorKind.unknown, error.toString());
  }

  static ApiException _fromDio(DioException e) {
    switch (e.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.transformTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(
            ApiErrorKind.timeout, 'The FPL servers took too long to respond.');
      case DioExceptionType.connectionError:
        return const ApiException(ApiErrorKind.offline,
            'Check your internet connection and try again.');
      case DioExceptionType.cancel:
        return const ApiException(ApiErrorKind.unknown, 'Request cancelled.');
      case DioExceptionType.badCertificate:
        return const ApiException(
            ApiErrorKind.unknown, 'Secure connection could not be verified.');
      case DioExceptionType.badResponse:
      case DioExceptionType.unknown:
        break;
    }
    final status = e.response?.statusCode;
    final detail = extractDetail(e.response?.data);
    if (status == null) {
      return const ApiException(ApiErrorKind.offline,
          'Check your internet connection and try again.');
    }
    final body = e.response?.data?.toString() ?? '';
    if (status == 503 && body.toLowerCase().contains('updat')) {
      return ApiException(ApiErrorKind.gameUpdating,
          'FPL is updating. Data will be back shortly.',
          statusCode: status);
    }
    return switch (status) {
      400 => ApiException(ApiErrorKind.rejected,
          detail ?? 'FPL rejected the request.',
          statusCode: status, details: detail),
      401 => ApiException(ApiErrorKind.unauthorized,
          'Your session has expired. Please sign in again.',
          statusCode: status, details: detail),
      403 => ApiException(ApiErrorKind.forbidden,
          detail ?? 'You do not have access to this resource.',
          statusCode: status, details: detail),
      404 => ApiException(ApiErrorKind.notFound,
          'The requested FPL data does not exist.',
          statusCode: status, details: detail),
      429 => ApiException(ApiErrorKind.rateLimited,
          'FPL is limiting requests. Please wait a moment.',
          statusCode: status),
      >= 500 => ApiException(
          ApiErrorKind.server, 'FPL servers returned an error ($status).',
          statusCode: status),
      _ => ApiException(ApiErrorKind.badResponse,
          detail ?? 'Unexpected response ($status).',
          statusCode: status, details: detail),
    };
  }

  /// FPL returns errors in several shapes: {"detail": "..."},
  /// {"errors": [...]}, {"non_form_errors": [...]}, or field maps.
  static String? extractDetail(Object? data) {
    if (data == null) return null;
    if (data is String) {
      final t = data.trim();
      if (t.isEmpty || t.startsWith('<')) return null;
      return t.length > 300 ? '${t.substring(0, 300)}…' : t;
    }
    if (data is Map) {
      final parts = <String>[];
      data.forEach((key, value) {
        final v = _flatten(value);
        if (v.isEmpty) return;
        if (key == 'detail' || key == 'non_form_errors' || key == 'errors') {
          parts.add(v);
        } else {
          parts.add('$key: $v');
        }
      });
      return parts.isEmpty ? null : parts.join('\n');
    }
    if (data is List) {
      final v = _flatten(data);
      return v.isEmpty ? null : v;
    }
    return data.toString();
  }

  static String _flatten(Object? v) {
    if (v == null) return '';
    if (v is List) return v.map(_flatten).where((s) => s.isNotEmpty).join('; ');
    if (v is Map) {
      return v.entries
          .map((e) => _flatten(e.value).isEmpty ? '' : _flatten(e.value))
          .where((s) => s.isNotEmpty)
          .join('; ');
    }
    return v.toString();
  }
}
