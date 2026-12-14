import 'dart:convert';

import 'package:http/http.dart' as http;

import '../constants/app_constants.dart';

/// Thrown when the API responds with a non-2xx status.
class LetNoteApiException implements Exception {
  final int statusCode;
  final String message;
  const LetNoteApiException(this.statusCode, this.message);

  bool get isUnauthorized => statusCode == 401;
  bool get isConflict => statusCode == 409;
  bool get isRateLimited => statusCode == 429;
  bool get isServerError => statusCode >= 500;

  @override
  String toString() => 'LetNoteApiException($statusCode): $message';
}

/// Result of an authentication call. Refresh tokens are persisted so the
/// client can silently renew a short-lived access token.
class LetNoteAuthTokens {
  const LetNoteAuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.userId,
    required this.email,
    this.username,
    required this.displayName,
    required this.expiresIn,
    this.lastLoginAt,
  });

  final String accessToken;
  final String refreshToken;
  final String userId;
  final String email;
  final String? username;
  final String displayName;
  final int expiresIn;
  final String? lastLoginAt;

  factory LetNoteAuthTokens.fromJson(Map<String, dynamic> json) =>
      LetNoteAuthTokens(
        accessToken: json['accessToken']?.toString() ?? '',
        refreshToken: json['refreshToken']?.toString() ?? '',
        userId: json['userId']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        username: json['username']?.toString(),
        displayName: json['displayName']?.toString() ?? '',
        expiresIn: (json['expiresIn'] as num?)?.toInt() ?? 0,
        lastLoginAt: json['lastLoginAt']?.toString(),
      );
}

class LetNoteApiClient {
  LetNoteApiClient({
    String? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 15),
  }) : baseUrl = (baseUrl ?? AppConstants.apiBaseUrl).replaceFirst(
         RegExp(r'/$'),
         '',
       ),
       _client = client ?? http.Client();

  /// Process-wide client so sign-in and background sync share one access /
  /// refresh token pair and coordinate silent renewal.
  static final LetNoteApiClient shared = LetNoteApiClient();

  final String baseUrl;
  final http.Client _client;
  final Duration timeout;
  String? _accessToken;
  String? _refreshToken;
  Future<bool>? _refreshing;

  /// Resource types the client is allowed to sync. Mirrors the server
  /// allowlist in `TypeRegistry.java`.
  static const supportedTypes = {
    'workspaces',
    'folders',
    'notes',
    'pages',
    'blocks',
    'calendar-events',
    'daily-plans',
    'habits',
    'habit-logs',
    'goals',
    'focus-sessions',
    'tags',
    'note-tags',
    'checklist-items',
    'versions',
    'note-versions',
    'attachments',
    'templates',
    'databases',
    'custom-databases',
    'database-properties',
    'database-views',
    'database-rows',
    'settings',
    'favorites',
    'page-favorites',
    'activity',
    'page-activity',
    'sqlite-rows',
  };

  bool get isConfigured => baseUrl.isNotEmpty;
  bool get isAuthenticated => _accessToken != null;
  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;

  void setTokens({String? accessToken, String? refreshToken}) {
    _accessToken = accessToken;
    if (refreshToken != null) _refreshToken = refreshToken;
  }

  void setAccessToken(String? token) => _accessToken = token;
  void close() => _client.close();

  Map<String, String> get _headers => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    if (_accessToken != null) 'Authorization': 'Bearer $_accessToken',
  };

  Future<LetNoteAuthTokens> register({
    required String email,
    String? username,
    required String password,
    required String displayName,
  }) async {
    final result = await _send(
      'POST',
      '/api/v1/auth/register',
      body: {
        if (email.isNotEmpty) 'email': email,
        if (username != null && username.isNotEmpty) 'username': username,
        'password': password,
        'displayName': displayName,
      },
      allowRefresh: false,
    );
    return _adopt(result);
  }

  Future<LetNoteAuthTokens> login({
    required String email,
    String? username,
    required String password,
  }) async {
    final result = await _send(
      'POST',
      '/api/v1/auth/login',
      body: {
        if (email.isNotEmpty) 'email': email,
        if (username != null && username.isNotEmpty) 'username': username,
        'password': password,
      },
      allowRefresh: false,
    );
    return _adopt(result);
  }

  Future<Map<String, dynamic>> profile() => _send('GET', '/api/v1/auth/me');

  /// Exchanges the stored refresh token for a fresh pair. Returns false when
  /// no valid refresh token exists (the caller should prompt for sign-in).
  Future<bool> refresh() async {
    final token = _refreshToken;
    if (token == null || token.isEmpty) return false;
    final inFlight = _refreshing;
    if (inFlight != null) return inFlight;
    _refreshing = () async {
      try {
        final result = await _send(
          'POST',
          '/api/v1/auth/refresh',
          body: {'refreshToken': token},
          allowRefresh: false,
        );
        _adopt(result);
        return true;
      } on LetNoteApiException {
        _accessToken = null;
        _refreshToken = null;
        return false;
      } finally {
        _refreshing = null;
      }
    }();
    return _refreshing!;
  }

  Future<void> logout() async {
    if (_accessToken != null) {
      try {
        await _send('POST', '/api/v1/auth/logout', allowRefresh: false);
      } on LetNoteApiException {
        // Sign-out is best-effort; local credentials are cleared regardless.
      }
    }
    _accessToken = null;
    _refreshToken = null;
  }

  Future<List<Map<String, dynamic>>> list(String resourceType) async {
    _validateResource(resourceType);
    final result = await _send('GET', '/api/v1/$resourceType');
    return (result['items'] as List<dynamic>? ?? const [])
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  Future<Map<String, dynamic>> save({
    required String resourceType,
    required String clientId,
    required Map<String, dynamic> data,
    int? baseRevision,
  }) {
    _validateResource(resourceType);
    return _send(
      'PUT',
      '/api/v1/$resourceType',
      body: {
        'clientId': clientId,
        'data': data,
        'baseRevision': ?baseRevision,
      },
    );
  }

  /// Pushes up to the server batch limit of upserts and deletes in one request.
  Future<Map<String, dynamic>> batch({
    required String resourceType,
    required List<Map<String, dynamic>> upserts,
    required List<String> deletes,
  }) {
    _validateResource(resourceType);
    return _send(
      'POST',
      '/api/v1/$resourceType/batch',
      body: {'upserts': upserts, 'deletes': deletes},
    );
  }

  Future<void> delete(String resourceType, String clientId) async {
    _validateResource(resourceType);
    await _send(
      'DELETE',
      '/api/v1/$resourceType/${Uri.encodeComponent(clientId)}',
      allowEmpty: true,
    );
  }

  /// Pulls changes after the supplied per-user sequence cursor.
  Future<Map<String, dynamic>> changes({
    int sinceSeq = 0,
    int limit = 500,
  }) async {
    final uri = Uri.parse(
      '$baseUrl/api/v1/sync/changes',
    ).replace(queryParameters: {'sinceSeq': '$sinceSeq', 'limit': '$limit'});
    return _sendUri('GET', uri);
  }

  Future<int> serverCursor() async {
    final result = await _send('GET', '/api/v1/sync/cursor');
    return (result['cursor'] as num?)?.toInt() ?? 0;
  }

  Future<Map<String, dynamic>> capabilities() => _send('GET', '/api/v1/meta');

  LetNoteAuthTokens _adopt(Map<String, dynamic> result) {
    final tokens = LetNoteAuthTokens.fromJson(result);
    _accessToken = tokens.accessToken;
    _refreshToken = tokens.refreshToken;
    return tokens;
  }

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    bool allowRefresh = true,
    bool allowEmpty = false,
  }) {
    return _sendUri(
      method,
      Uri.parse('$baseUrl$path'),
      body: body,
      allowRefresh: allowRefresh,
      allowEmpty: allowEmpty,
    );
  }

  Future<Map<String, dynamic>> _sendUri(
    String method,
    Uri uri, {
    Map<String, dynamic>? body,
    bool allowRefresh = true,
    bool allowEmpty = false,
    bool retried = false,
  }) async {
    final request = http.Request(method, uri)..headers.addAll(_headers);
    if (body != null) request.body = jsonEncode(body);
    final streamed = await _client.send(request).timeout(timeout);
    final response = await http.Response.fromStream(streamed);

    if (response.statusCode == 401 && allowRefresh && !retried) {
      // Access token expired: renew once, then replay the request.
      if (await refresh()) {
        return _sendUri(
          method,
          uri,
          body: body,
          allowRefresh: false,
          allowEmpty: allowEmpty,
          retried: true,
        );
      }
    }
    return _decode(response, allowEmpty: allowEmpty);
  }

  Map<String, dynamic> _decode(
    http.Response response, {
    bool allowEmpty = false,
  }) {
    dynamic value;
    try {
      value = response.body.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(response.body);
    } catch (_) {
      value = <String, dynamic>{'message': 'Invalid server response'};
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = value is Map
          ? (value['error'] ?? value['message'] ?? 'Request failed').toString()
          : 'Request failed';
      throw LetNoteApiException(response.statusCode, message);
    }
    if (allowEmpty && (value is Map && value.isEmpty)) {
      return <String, dynamic>{};
    }
    if (value is List) return {'items': value};
    if (value is Map<String, dynamic>) return value;
    return <String, dynamic>{};
  }

  void _validateResource(String type) {
    if (!supportedTypes.contains(type)) {
      throw ArgumentError.value(
        type,
        'resourceType',
        'Unsupported API resource',
      );
    }
  }
}
