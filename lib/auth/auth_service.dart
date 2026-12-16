import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';

import '../core/config/app_config.dart';
import '../core/network/api_exception.dart';
import '../core/storage/secure_store.dart';
import '../core/utils/json.dart';

/// Tokens issued by the Premier League account (OpenID Connect) service.
class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.expiresAt,
  });

  final String accessToken;
  final String? refreshToken;
  final DateTime expiresAt;

  bool get isExpiringSoon =>
      DateTime.now().isAfter(expiresAt.subtract(const Duration(seconds: 60)));

  /// Parses the user object the official web client (oidc-client-ts) keeps
  /// in its local storage after a successful sign-in on the official page.
  static AuthTokens? fromOidcUser(Json j) {
    final access = asStringOrNull(j['access_token']);
    if (access == null) return null;
    final expiresAtSec = asIntOrNull(j['expires_at']);
    final expiresIn = asIntOrNull(j['expires_in']);
    final expiresAt = expiresAtSec != null
        ? DateTime.fromMillisecondsSinceEpoch(expiresAtSec * 1000)
        : DateTime.now().add(Duration(seconds: expiresIn ?? 300));
    return AuthTokens(
      accessToken: access,
      refreshToken: asStringOrNull(j['refresh_token']),
      expiresAt: expiresAt,
    );
  }
}

/// Manages the signed-in session.
///
/// Security model:
/// * The user signs in on the **official** Premier League login page inside
///   a web view. The app never sees, handles or stores a password.
/// * Only OAuth tokens are kept, in Android Keystore-backed secure storage.
/// * Access tokens are short-lived and refreshed with the rotating refresh
///   token against the official token endpoint.
/// * Signing out deletes every token and clears the web view session.
class AuthService {
  AuthService(this._store, {Dio? dio})
      : _dio = dio ??
            Dio(BaseOptions(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 20),
              followRedirects: false,
              validateStatus: (s) => s != null && s < 500,
            ));

  final SecretStore _store;
  final Dio _dio;

  static const _kAccess = 'pl_access_token';
  static const _kRefresh = 'pl_refresh_token';
  static const _kExpires = 'pl_expires_at';
  static const _kEntry = 'pl_entry_id';

  AuthTokens? _tokens;
  Future<String?>? _refreshing;

  /// Called when the session can no longer be refreshed.
  void Function()? onSessionExpired;

  Future<AuthTokens?> load() async {
    final access = await _store.read(_kAccess);
    if (access == null) return null;
    final exp = int.tryParse(await _store.read(_kExpires) ?? '') ?? 0;
    _tokens = AuthTokens(
      accessToken: access,
      refreshToken: await _store.read(_kRefresh),
      expiresAt: DateTime.fromMillisecondsSinceEpoch(exp),
    );
    return _tokens;
  }

  bool get hasSession => _tokens != null;

  Future<int?> storedEntryId() async =>
      int.tryParse(await _store.read(_kEntry) ?? '');

  Future<void> saveEntryId(int id) => _store.write(_kEntry, '$id');

  Future<void> save(AuthTokens t) async {
    _tokens = t;
    await _store.write(_kAccess, t.accessToken);
    if (t.refreshToken != null) await _store.write(_kRefresh, t.refreshToken!);
    await _store.write(_kExpires, '${t.expiresAt.millisecondsSinceEpoch}');
  }

  Future<void> clear() async {
    _tokens = null;
    for (final k in [_kAccess, _kRefresh, _kExpires, _kEntry]) {
      await _store.delete(k);
    }
  }

  /// Returns a valid access token, refreshing when it is about to expire.
  Future<String?> accessToken({bool forceRefresh = false}) async {
    final t = _tokens ?? await load();
    if (t == null) return null;
    if (!forceRefresh && !t.isExpiringSoon) return t.accessToken;
    if (t.refreshToken == null) {
      // No refresh token: an expired access token is useless.
      if (t.isExpiringSoon || forceRefresh) {
        await _expire();
        return null;
      }
      return t.accessToken;
    }
    return _refreshing ??= _refresh(t.refreshToken!).whenComplete(() {
      _refreshing = null;
    });
  }

  Future<String?> _refresh(String refreshToken) async {
    try {
      final res = await _dio.post<Object?>(
        PlAuthConfig.tokenEndpoint,
        data: {
          'grant_type': 'refresh_token',
          'client_id': PlAuthConfig.clientId,
          'refresh_token': refreshToken,
        },
        options: Options(
          contentType: Headers.formUrlEncodedContentType,
          responseType: ResponseType.plain,
          headers: {'Accept': 'application/json'},
        ),
      );
      final status = res.statusCode ?? 0;
      if (status == 400 || status == 401) {
        await _expire();
        return null;
      }
      if (status != 200) {
        throw ApiException(ApiErrorKind.server,
            'Could not refresh your session ($status).',
            statusCode: status);
      }
      final raw = res.data;
      final j = asMap(raw is String ? jsonDecode(raw) : raw);
      final access = asStringOrNull(j['access_token']);
      if (access == null) {
        await _expire();
        return null;
      }
      final expiresIn = asInt(j['expires_in'], 300);
      await save(AuthTokens(
        accessToken: access,
        refreshToken: asStringOrNull(j['refresh_token']) ?? refreshToken,
        expiresAt: DateTime.now().add(Duration(seconds: expiresIn)),
      ));
      return access;
    } on DioException catch (e) {
      throw ApiException.from(e);
    }
  }

  Future<void> _expire() async {
    await clear();
    onSessionExpired?.call();
  }
}
