import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import 'api_exception.dart';

typedef AccessTokenProvider = Future<String?> Function({bool forceRefresh});

/// Thin, centralised HTTP client for the FPL API.
///
/// * Single Dio instance with sensible timeouts.
/// * Automatic retry with exponential back-off for idempotent requests on
///   transient failures (timeouts, 429, 5xx), honouring `Retry-After`.
/// * Large JSON payloads are decoded off the UI isolate.
/// * Authenticated calls attach `X-Api-Authorization: Bearer <token>` — the
///   header the official FPL web client uses — and transparently refresh the
///   token once on 401.
class ApiClient {
  ApiClient({Dio? dio, this.tokenProvider, this.maxRetries = 3})
      : _dio = dio ?? _buildDio();

  final Dio _dio;
  AccessTokenProvider? tokenProvider;
  final int maxRetries;

  static Dio _buildDio() => Dio(BaseOptions(
        baseUrl: FplEndpoints.apiBase,
        connectTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 25),
        sendTimeout: const Duration(seconds: 15),
        responseType: ResponseType.plain,
        headers: const {
          'Accept': 'application/json',
          'User-Agent': 'FFL-App/1.0 (Android)',
        },
      ));

  Dio get dio => _dio;

  Future<Object?> getJson(
    String path, {
    Map<String, dynamic>? query,
    bool auth = false,
  }) async =>
      decodeJson(await getRaw(path, query: query, auth: auth));

  /// Returns the raw response body so callers can cache it verbatim.
  Future<String> getRaw(
    String path, {
    Map<String, dynamic>? query,
    bool auth = false,
  }) {
    return _withRetry(() async {
      final res = await _send(
        () async => _dio.get<String>(
          path,
          queryParameters: query,
          options: await _options(auth),
        ),
        auth: auth,
      );
      final body = res.data ?? '';
      // Validate early so HTML maintenance pages are never cached.
      await decodeJsonShallow(body);
      return body;
    });
  }

  static Future<void> decodeJsonShallow(String body) async {
    final t = body.trimLeft();
    if (t.startsWith('{') || t.startsWith('[')) return;
    await decodeJson(body);
  }

  /// POST is never retried automatically: a retry could submit a transfer
  /// twice. Errors are surfaced to the caller verbatim.
  Future<Object?> postJson(
    String path,
    Object body, {
    bool auth = true,
  }) async {
    try {
      final res = await _send(
        () async => _dio.post<String>(
          path,
          data: jsonEncode(body),
          options: (await _options(auth)).copyWith(
            contentType: 'application/json',
          ),
        ),
        auth: auth,
      );
      final data = res.data;
      if (data == null || data.trim().isEmpty) return null;
      return await decodeJson(data);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<Options> _options(bool auth, {bool forceRefresh = false}) async {
    if (!auth) return Options();
    final token = await tokenProvider?.call(forceRefresh: forceRefresh);
    if (token == null || token.isEmpty) {
      throw const ApiException(ApiErrorKind.unauthorized,
          'Sign in with your Premier League account to use this feature.');
    }
    return Options(headers: {'X-Api-Authorization': 'Bearer $token'});
  }

  Future<Response<String>> _send(
    Future<Response<String>> Function() request, {
    required bool auth,
  }) async {
    try {
      return await request();
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (auth && status == 401 && tokenProvider != null) {
        // Refresh once, then replay with the new token.
        final fresh = await tokenProvider!(forceRefresh: true);
        if (fresh != null && fresh.isNotEmpty) {
          final opts = e.requestOptions
            ..headers['X-Api-Authorization'] = 'Bearer $fresh';
          return await _dio.fetch<String>(opts);
        }
      }
      rethrow;
    }
  }

  Future<T> _withRetry<T>(Future<T> Function() run) async {
    var attempt = 0;
    while (true) {
      try {
        return await run();
      } catch (e) {
        final err = ApiException.from(e);
        attempt++;
        if (!err.isRetryable || attempt > maxRetries) throw err;
        await Future<void>.delayed(_backoff(attempt, e));
      }
    }
  }

  Duration _backoff(int attempt, Object error) {
    if (error is DioException) {
      final retryAfter = error.response?.headers.value('retry-after');
      final seconds = int.tryParse(retryAfter ?? '');
      if (seconds != null) return Duration(seconds: seconds.clamp(1, 30));
    }
    final base = 600 * pow(2, attempt - 1);
    final jitter = Random().nextInt(300);
    return Duration(milliseconds: base.toInt() + jitter);
  }

  /// Decodes JSON; large payloads (bootstrap-static is ~2 MB) are decoded on
  /// a background isolate to keep scrolling smooth.
  static Future<Object?> decodeJson(String? body) async {
    if (body == null || body.isEmpty) return null;
    final trimmed = body.trimLeft();
    if (!(trimmed.startsWith('{') || trimmed.startsWith('['))) {
      if (trimmed.toLowerCase().contains('the game is being updated')) {
        throw const ApiException(ApiErrorKind.gameUpdating,
            'FPL is updating. Data will be back shortly.');
      }
      throw const ApiException(
          ApiErrorKind.badResponse, 'FPL returned an unexpected page.');
    }
    if (body.length > 200 * 1024) {
      return compute(_decode, body);
    }
    return jsonDecode(body);
  }

  static Object? _decode(String s) => jsonDecode(s);
}
