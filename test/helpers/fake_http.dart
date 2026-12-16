import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// A canned HTTP response.
class FakeResponse {
  FakeResponse(this.status, this.body, {this.headers = const {}});
  final int status;
  final String body;
  final Map<String, List<String>> headers;
}

/// Dio adapter that answers from a handler instead of the network and
/// records every request.
class FakeAdapter implements HttpClientAdapter {
  FakeAdapter(this.handler);
  FakeResponse Function(RequestOptions o) handler;
  final requests = <RequestOptions>[];
  bool offline = false;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream, Future<void>? cancelFuture) async {
    requests.add(options);
    if (offline) {
      throw DioException.connectionError(requestOptions: options, reason: 'offline');
    }
    final r = handler(options);
    return ResponseBody.fromBytes(utf8.encode(r.body), r.status, headers: {
      Headers.contentTypeHeader: ['application/json'],
      ...r.headers,
    });
  }

  @override
  void close({bool force = false}) {}
}

Dio fakeDio(FakeAdapter adapter, {String baseUrl = 'https://fantasy.premierleague.com/api'}) =>
    Dio(BaseOptions(baseUrl: baseUrl, responseType: ResponseType.plain, validateStatus: (s) => s != null && s < 300))
      ..httpClientAdapter = adapter;
