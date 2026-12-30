import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// A refusal from the API, or no answer at all (status 0).
class ApiException implements Exception {
  ApiException(this.status, this.title, [this.errors = const {}]);
  final int status;
  final String title;
  final Map<String, List<String>> errors;

  bool get offline => status == 0;

  /// The API's own words, which are the most specific thing there is to show.
  String get detail => errors.values.expand((e) => e).join('\n');

  @override
  String toString() => 'ApiException($status, $title)';
}

/// Keeps the refresh token between launches.
abstract class TokenStore {
  Future<String?> read(String key);
  Future<void> write(String key, String? value);
}

class MemoryTokenStore implements TokenStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<void> write(String key, String? value) async =>
      value == null ? values.remove(key) : values[key] = value;
}

/// JSON over HTTP with a bearer token that renews itself.
///
/// A native client receives the refresh token in the response body (the cookie
/// flow is only used by browsers), so it is kept in the device's secure storage.
class ApiClient {
  ApiClient(this.baseUrl, this.store, {http.Client? client, this.timeout = const Duration(seconds: 20)})
    : _http = client ?? http.Client();

  static const refreshKey = 'refreshToken';

  final Uri baseUrl;
  final TokenStore store;
  final http.Client _http;
  final Duration timeout;
  String? _accessToken; // memory only
  Future<bool>? _refreshing;

  /// Called when the server no longer accepts the session.
  void Function()? onSessionEnded;

  bool get hasAccessToken => _accessToken != null;

  Future<dynamic> get(String path, [Map<String, String>? query]) => send('GET', path, query: query);
  Future<dynamic> post(String path, [Object? body]) => send('POST', path, body: body ?? const {});
  Future<dynamic> put(String path, Object body) => send('PUT', path, body: body);
  Future<dynamic> delete(String path) => send('DELETE', path);

  /// [auth] is false for sign-in calls, where a 401 means wrong credentials.
  Future<dynamic> send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    bool auth = true,
  }) async {
    var response = await _raw(method, path, body: body, query: query, auth: auth);
    if (auth && response.statusCode == 401 && await refresh()) {
      response = await _raw(method, path, body: body, query: query, auth: auth);
    }
    return _decode(response);
  }

  Future<void> accept(Map<String, dynamic> tokens) async {
    // Saved first: the server has already retired the previous token.
    await store.write(refreshKey, tokens['refreshToken'] as String);
    _accessToken = tokens['accessToken'] as String;
  }

  /// Concurrent callers share one request: using a refresh token twice ends the session.
  Future<bool> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  Future<bool> _refresh() async {
    final token = await store.read(refreshKey);
    if (token == null) return false;
    final response = await _raw('POST', '/api/v1/auth/refresh', body: {'refreshToken': token}, auth: false);
    if (response.statusCode == 401) {
      await clear();
      onSessionEnded?.call();
      return false;
    }
    await accept(_decode(response) as Map<String, dynamic>);
    return true;
  }

  Future<void> logout() async {
    final token = await store.read(refreshKey);
    try {
      if (token != null) {
        await send('POST', '/api/v1/auth/logout', body: {'refreshToken': token}, auth: false);
      }
    } on ApiException {
      // Signing out on the device must work without a connection.
    } finally {
      await clear();
    }
  }

  Future<void> clear() async {
    _accessToken = null;
    await store.write(refreshKey, null);
  }

  Future<http.Response> _raw(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    required bool auth,
  }) async {
    final uri = baseUrl.replace(path: '${baseUrl.path}$path', queryParameters: query);
    final request = http.Request(method, uri)..headers[HttpHeaders.acceptHeader] = 'application/json';
    if (auth && _accessToken != null) {
      request.headers[HttpHeaders.authorizationHeader] = 'Bearer $_accessToken';
    }
    if (body != null) {
      request.headers[HttpHeaders.contentTypeHeader] = 'application/json';
      request.body = jsonEncode(body);
    }
    try {
      return await http.Response.fromStream(await _http.send(request).timeout(timeout)).timeout(timeout);
    } on TimeoutException {
      throw ApiException(0, 'timeout');
    } on IOException {
      throw ApiException(0, 'offline');
    } on http.ClientException {
      throw ApiException(0, 'offline');
    }
  }

  static dynamic _decode(http.Response response) {
    dynamic json;
    if (response.bodyBytes.isNotEmpty) {
      try {
        json = jsonDecode(utf8.decode(response.bodyBytes));
      } on FormatException {
        json = null;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return json;
    final problem = json is Map ? json : const {};
    final errors = problem['errors'];
    throw ApiException(
      response.statusCode,
      problem['title'] as String? ?? 'HTTP ${response.statusCode}',
      errors is Map ? errors.map((k, v) => MapEntry('$k', [for (final e in v as List) '$e'])) : const {},
    );
  }
}
