import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:uuid/uuid.dart';
import '../core/constants/app_constants.dart';
import '../core/network/letnote_api_client.dart';
import '../data/datasources/database_helper.dart';
import 'auth_session.dart';

/// Minimal key-value store abstraction for persisted auth sessions.
abstract class AuthSessionStorage {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class SecureAuthSessionStorage implements AuthSessionStorage {
  const SecureAuthSessionStorage([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Local-first authentication with an optional configured Spring account.
/// Demo and unconfigured builds never make an HTTP request.
class LocalAuthService {
  LocalAuthService({
    LetNoteApiClient? apiClient,
    Future<Database> Function()? databaseProvider,
    AuthSessionStorage? storage,
  }) : _api = apiClient ?? LetNoteApiClient.shared,
       _databaseProvider =
           databaseProvider ?? (() => DatabaseHelper.instance.database),
       _storage = storage ?? const SecureAuthSessionStorage();

  static const _sessionKey = 'letnote_local_session_v2';
  static const int _iterations = 120000;
  static final RegExp _usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,24}$');
  static final RegExp _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

  final LetNoteApiClient _api;
  final Future<Database> Function() _databaseProvider;
  final AuthSessionStorage _storage;

  Future<bool> hasLocalAccount() async {
    try {
      final db = await _databaseProvider();
      final rows = await db.query(
        'local_users',
        columns: ['id'],
        where: 'is_active = 1',
        limit: 1,
      );
      return rows.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<AuthSession?> restoreSession() async {
    final raw = await _storage.read(_sessionKey);
    if (raw == null) return null;
    try {
      final session = AuthSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
      if (session.isDemo) {
        return session;
      }
      final db = await _databaseProvider();
      final users = await db.query(
        'local_users',
        columns: ['id', 'is_active'],
        where: 'id = ?',
        whereArgs: [session.userId],
        limit: 1,
      );
      if (users.isEmpty || users.first['is_active'] == 0) {
        await _storage.delete(_sessionKey);
        return null;
      }
      if (session.apiAccessToken != null || session.apiRefreshToken != null) {
        _api.setTokens(
          accessToken: session.apiAccessToken,
          refreshToken: session.apiRefreshToken,
        );
      }
      return session;
    } catch (_) {
      await _storage.delete(_sessionKey);
      return null;
    }
  }

  Future<void> saveSession(AuthSession session) =>
      _storage.write(_sessionKey, jsonEncode(session.toJson()));

  Future<void> clearSession() async {
    try {
      await _api.logout();
    } catch (_) {
      // Offline or unreachable servers must never block local sign-out.
      _api.setTokens(accessToken: null, refreshToken: null);
    }
    await _storage.delete(_sessionKey);
  }

  /// Persists tokens renewed by a silent refresh during background sync so the
  /// app can restore them on the next launch.
  Future<AuthSession?> persistRefreshedTokens(AuthSession session) async {
    if (session.isDemo || !_api.isAuthenticated) return null;
    final updated = session.copyWith(
      apiAccessToken: _api.accessToken,
      apiRefreshToken: _api.refreshToken,
    );
    await saveSession(updated);
    return updated;
  }

  Future<AuthSession> loginAsDemo() async {
    final id = const Uuid().v4();
    final session = AuthSession(
      userId: id,
      fullName: AppConstants.demoDisplayName,
      username: 'guest-${id.substring(0, 8)}',
      isDemo: true,
    );
    await saveSession(session);
    return session;
  }

  Future<AuthSession> register({
    required String fullName,
    required String username,
    required String password,
  }) async {
    final cleanName = fullName.trim();
    final cleanIdentity = username.trim();
    if (cleanName.length < 2) {
      throw const LocalAuthException('Enter your full name.');
    }
    final validUsername = _usernamePattern.hasMatch(cleanIdentity);
    final validEmail = _emailPattern.hasMatch(cleanIdentity);
    if (!validUsername && !validEmail) {
      throw const LocalAuthException(
        'Use a valid email or 3–24 letters, numbers or underscores.',
      );
    }
    if (password.length < 8) {
      throw const LocalAuthException(
        'Password must contain at least 8 characters.',
      );
    }

    final db = await _databaseProvider();
    final normalizedEmail = validEmail ? cleanIdentity.toLowerCase() : null;
    final derivedUsername = validUsername ? cleanIdentity : cleanIdentity;
    final existing = await db.query(
      'local_users',
      where: normalizedEmail != null
          ? 'username = ? COLLATE NOCASE OR email = ? COLLATE NOCASE'
          : 'username = ? COLLATE NOCASE',
      whereArgs: normalizedEmail != null
          ? [cleanIdentity, normalizedEmail]
          : [cleanIdentity],
      limit: 1,
    );
    if (existing.isNotEmpty) {
      throw const LocalAuthException(
        'An account with that username or email already exists on this device.',
      );
    }

    LetNoteAuthTokens? remoteAccount;
    final remoteEmail = _emailForUsername(cleanIdentity);
    final remoteUsername = validUsername ? cleanIdentity.toLowerCase() : null;
    if (_api.isConfigured) {
      if (password.length < 10) {
        throw const LocalAuthException(
          'A server account requires a password of at least 10 characters.',
        );
      }
      if (!RegExp(r'[A-Za-z]').hasMatch(password) ||
          !RegExp(r'\d').hasMatch(password)) {
        throw const LocalAuthException(
          'Password must include at least one letter and one digit.',
        );
      }
      try {
        remoteAccount = await _api.register(
          email: remoteEmail,
          username: remoteUsername,
          password: password,
          displayName: cleanName,
        );
      } on LetNoteApiException catch (error) {
        throw LocalAuthException(error.message);
      } catch (error) {
        throw LocalAuthException(
          'Could not reach server to create account: $error',
        );
      }
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final salt = _randomSalt();
    final hash = await compute(_derivePasswordHash, {
      'password': password,
      'salt': base64UrlEncode(salt),
      'iterations': _iterations,
    });
    final id = remoteAccount?.userId ?? _randomId();
    final storedEmail = remoteAccount?.email ?? normalizedEmail;
    await db.insert('local_users', {
      'id': id,
      'remote_id': remoteAccount?.userId,
      'full_name': cleanName,
      'username': derivedUsername,
      'email': storedEmail,
      'password_hash': base64UrlEncode(hash),
      'password_salt': base64UrlEncode(salt),
      'password_iterations': _iterations,
      'is_active': 1,
      'last_login_at': remoteAccount?.lastLoginAt ?? now,
      'created_at': now,
      'updated_at': now,
    });
    final session = AuthSession(
      userId: id,
      fullName: cleanName,
      username: derivedUsername,
      apiAccessToken: remoteAccount?.accessToken,
      apiRefreshToken: remoteAccount?.refreshToken,
      apiEmail: remoteAccount?.email,
      lastLoginAt: remoteAccount?.lastLoginAt ?? now,
    );
    await saveSession(session);
    return session;
  }

  Future<AuthSession> login({
    required String username,
    required String password,
  }) async {
    final cleanIdentity = username.trim();
    if (cleanIdentity.isEmpty || password.isEmpty) {
      throw const LocalAuthException('Enter your username and password.');
    }

    final db = await _databaseProvider();
    final emailCandidate = _emailForUsername(cleanIdentity);
    final rows = await db.query(
      'local_users',
      where:
          'username = ? COLLATE NOCASE OR email = ? COLLATE NOCASE OR email = ? COLLATE NOCASE',
      whereArgs: [cleanIdentity, cleanIdentity, emailCandidate],
      limit: 1,
    );
    final usernameOnly = !cleanIdentity.contains('@') ? cleanIdentity : null;

    LetNoteAuthTokens? remoteAccount;
    if (rows.isNotEmpty) {
      final row = rows.first;
      if (row['is_active'] == 0) {
        throw const LocalAuthException('This account is disabled.');
      }
      final storedEmail = (row['email'] as String?) ?? emailCandidate;
      final passwordMatches = await _verifyPassword(row, password);
      if (!passwordMatches) {
        if (_api.isConfigured) {
          try {
            remoteAccount = await _api.login(
              email: storedEmail,
              username: usernameOnly ?? (row['username'] as String?),
              password: password,
            );
          } catch (_) {
            throw const LocalAuthException('Invalid username or password.');
          }
          if (row['remote_id'] != null &&
              row['remote_id'] != remoteAccount.userId) {
            throw const LocalAuthException('Invalid username or password.');
          }
          await _updateLocalPassword(db, row['id'].toString(), password);
        } else {
          throw const LocalAuthException('Invalid username or password.');
        }
      } else if (_api.isConfigured) {
        try {
          remoteAccount = await _api.login(
            email: storedEmail,
            username: usernameOnly ?? (row['username'] as String?),
            password: password,
          );
        } on LetNoteApiException catch (error) {
          if (error.statusCode == 401) {
            try {
              remoteAccount = await _api.register(
                email: storedEmail,
                username: usernameOnly ?? (row['username'] as String?),
                password: password,
                displayName: row['full_name'].toString(),
              );
            } catch (_) {
              // Offline-created accounts with shorter passwords stay usable
              // locally even if the server rejects automatic promotion.
            }
          }
        } catch (_) {
          // A temporarily unavailable server never locks the local SQLite account.
        }
      }

      final now = DateTime.now().toUtc().toIso8601String();
      final effectiveLastLogin = remoteAccount?.lastLoginAt ?? now;
      await db.update(
        'local_users',
        {
          if (remoteAccount != null) 'remote_id': remoteAccount.userId,
          if (remoteAccount != null) 'email': remoteAccount.email,
          'last_login_at': effectiveLastLogin,
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [row['id']],
      );

      final session = AuthSession(
        userId: row['id'].toString(),
        fullName: row['full_name'].toString(),
        username: row['username'].toString(),
        apiAccessToken: remoteAccount?.accessToken,
        apiRefreshToken: remoteAccount?.refreshToken,
        apiEmail: remoteAccount?.email ?? (row['email'] as String?),
        lastLoginAt: effectiveLastLogin,
      );
      await saveSession(session);
      return session;
    }

    if (_api.isConfigured) {
      try {
        remoteAccount = await _api.login(
          email: emailCandidate,
          username: usernameOnly,
          password: password,
        );
      } on LetNoteApiException catch (error) {
        if (error.isUnauthorized) {
          throw const LocalAuthException('Invalid username or password.');
        }
        throw LocalAuthException(error.message);
      } catch (error) {
        throw LocalAuthException(
          'Could not sign in to the configured server: $error',
        );
      }

      final matchingRemoteUser = await db.query(
        'local_users',
        where: 'remote_id = ? OR id = ?',
        whereArgs: [remoteAccount.userId, remoteAccount.userId],
        limit: 1,
      );
      final now = DateTime.now().toUtc().toIso8601String();
      final effectiveLastLogin = remoteAccount.lastLoginAt ?? now;
      if (matchingRemoteUser.isNotEmpty) {
        final row = matchingRemoteUser.first;
        if (!await _verifyPassword(row, password)) {
          await _updateLocalPassword(db, row['id'].toString(), password);
        }
        await db.update(
          'local_users',
          {
            'email': remoteAccount.email,
            'last_login_at': effectiveLastLogin,
            'updated_at': now,
          },
          where: 'id = ?',
          whereArgs: [row['id']],
        );
        final session = AuthSession(
          userId: row['id'].toString(),
          fullName: row['full_name'].toString(),
          username: row['username'].toString(),
          apiAccessToken: remoteAccount.accessToken,
          apiRefreshToken: remoteAccount.refreshToken,
          apiEmail: remoteAccount.email,
          lastLoginAt: effectiveLastLogin,
        );
        await saveSession(session);
        return session;
      }

      final fallbackName = cleanIdentity.contains('@')
          ? cleanIdentity.split('@').first
          : cleanIdentity;
      final displayName = remoteAccount.displayName.isEmpty
          ? fallbackName
          : remoteAccount.displayName;
      final storedUsername =
          (remoteAccount.username != null &&
              remoteAccount.username!.trim().isNotEmpty)
          ? remoteAccount.username!.trim()
          : cleanIdentity;
      final id = remoteAccount.userId;
      final salt = _randomSalt();
      final hash = await compute(_derivePasswordHash, {
        'password': password,
        'salt': base64UrlEncode(salt),
        'iterations': _iterations,
      });
      await db.insert('local_users', {
        'id': id,
        'remote_id': id,
        'full_name': displayName,
        'username': storedUsername,
        'email': remoteAccount.email,
        'password_hash': base64UrlEncode(hash),
        'password_salt': base64UrlEncode(salt),
        'password_iterations': _iterations,
        'is_active': 1,
        'last_login_at': effectiveLastLogin,
        'created_at': now,
        'updated_at': now,
      });
      final session = AuthSession(
        userId: id,
        fullName: displayName,
        username: storedUsername,
        apiAccessToken: remoteAccount.accessToken,
        apiRefreshToken: remoteAccount.refreshToken,
        apiEmail: remoteAccount.email,
        lastLoginAt: effectiveLastLogin,
      );
      await saveSession(session);
      return session;
    }

    throw const LocalAuthException('Invalid username or password.');
  }

  Future<void> _updateLocalPassword(
    Database db,
    String userId,
    String password,
  ) async {
    final salt = _randomSalt();
    final hash = await compute(_derivePasswordHash, {
      'password': password,
      'salt': base64UrlEncode(salt),
      'iterations': _iterations,
    });
    await db.update(
      'local_users',
      {
        'password_hash': base64UrlEncode(hash),
        'password_salt': base64UrlEncode(salt),
        'password_iterations': _iterations,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      where: 'id = ?',
      whereArgs: [userId],
    );
  }

  Future<bool> _verifyPassword(
    Map<String, Object?> row,
    String password,
  ) async {
    final salt = base64Url.decode(row['password_salt'] as String);
    final expected = base64Url.decode(row['password_hash'] as String);
    final actual = await compute(_derivePasswordHash, {
      'password': password,
      'salt': base64UrlEncode(salt),
      'iterations': row['password_iterations'] as int,
    });
    return _constantTimeEquals(actual, expected);
  }

  String _emailForUsername(String username) => username.contains('@')
      ? username.trim().toLowerCase()
      : '${username.trim().toLowerCase()}@letnote.local';

  List<int> _randomSalt() =>
      List<int>.generate(16, (_) => Random.secure().nextInt(256));
  String _randomId() => List<int>.generate(
    16,
    (_) => Random.secure().nextInt(256),
  ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}

class LocalAuthException implements Exception {
  final String message;
  const LocalAuthException(this.message);
  @override
  String toString() => message;
}

List<int> _derivePasswordHash(Map<String, Object> input) {
  final password = input['password'] as String;
  final salt = base64Url.decode(input['salt'] as String);
  final iterations = input['iterations'] as int;
  final hmac = Hmac(sha256, utf8.encode(password));
  final first = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  var u = first;
  var result = List<int>.from(first);
  for (var i = 1; i < iterations; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < result.length; j++) {
      result[j] ^= u[j];
    }
  }
  return result;
}
