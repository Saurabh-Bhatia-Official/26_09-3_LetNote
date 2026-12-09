import 'dart:convert';
import 'dart:math';
import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:sqflite/sqflite.dart';
import '../data/datasources/database_helper.dart';
import 'auth_session.dart';

/// Local-only authentication. It never makes an HTTP request and works offline.
class LocalAuthService {
  static const _storage = FlutterSecureStorage();
  static const _sessionKey = 'letnote_local_session_v2';
  static const int _iterations = 120000;

  Future<AuthSession?> restoreSession() async {
    final raw = await _storage.read(key: _sessionKey);
    if (raw == null) return null;
    try {
      final session = AuthSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      final db = await DatabaseHelper.instance.database;
      final users = await db.query(
        'local_users',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [session.userId],
        limit: 1,
      );
      if (users.isEmpty) {
        await _storage.delete(key: _sessionKey);
        return null;
      }
      return session;
    } catch (_) {
      await _storage.delete(key: _sessionKey);
      return null;
    }
  }

  Future<void> saveSession(AuthSession session) =>
      _storage.write(key: _sessionKey, value: jsonEncode(session.toJson()));

  Future<void> clearSession() => _storage.delete(key: _sessionKey);

  Future<AuthSession> register({
    required String fullName,
    required String username,
    required String password,
  }) async {
    final cleanName = fullName.trim();
    final cleanUsername = username.trim();
    if (cleanName.length < 2) throw const LocalAuthException('Enter your full name.');
    if (!RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(cleanUsername)) {
      throw const LocalAuthException('Username must be 3–24 characters and contain only letters, numbers, or underscore.');
    }
    if (password.length < 8) throw const LocalAuthException('Password must contain at least 8 characters.');

    final db = await DatabaseHelper.instance.database;
    final users = await db.query('local_users', limit: 1);
    if (users.isNotEmpty) {
      throw const LocalAuthException('A local account already exists on this device. Please log in with that username.');
    }
    final existing = await db.query('local_users', where: 'username = ? COLLATE NOCASE', whereArgs: [cleanUsername], limit: 1);
    if (existing.isNotEmpty) throw const LocalAuthException('That username is already taken.');

    final salt = _randomSalt();
    final hash = await compute(_derivePasswordHash, {'password': password, 'salt': base64UrlEncode(salt), 'iterations': _iterations});
    final id = _randomId();
    await db.insert('local_users', {
      'id': id,
      'full_name': cleanName,
      'username': cleanUsername,
      'password_hash': base64UrlEncode(hash),
      'password_salt': base64UrlEncode(salt),
      'password_iterations': _iterations,
      'created_at': DateTime.now().toUtc().toIso8601String(),
    });
    final session = AuthSession(userId: id, fullName: cleanName, username: cleanUsername);
    await saveSession(session);
    return session;
  }

  Future<AuthSession> login({required String username, required String password}) async {
    final db = await DatabaseHelper.instance.database;
    final rows = await db.query('local_users', where: 'username = ? COLLATE NOCASE', whereArgs: [username.trim()], limit: 1);
    if (rows.isEmpty) throw const LocalAuthException('Invalid username or password.');
    final row = rows.first;
    final salt = base64Url.decode(row['password_salt'] as String);
    final expected = base64Url.decode(row['password_hash'] as String);
    final actual = await compute(_derivePasswordHash, {'password': password, 'salt': base64UrlEncode(salt), 'iterations': row['password_iterations'] as int});
    if (!_constantTimeEquals(actual, expected)) {
      throw const LocalAuthException('Invalid username or password.');
    }
    final session = AuthSession(
      userId: row['id'].toString(),
      fullName: row['full_name'].toString(),
      username: row['username'].toString(),
    );
    await saveSession(session);
    return session;
  }

  List<int> _randomSalt() => List<int>.generate(16, (_) => Random.secure().nextInt(256));
  String _randomId() => List<int>.generate(16, (_) => Random.secure().nextInt(256)).map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) { diff |= a[i] ^ b[i]; }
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
    for (var j = 0; j < result.length; j++) { result[j] ^= u[j]; }
  }
  return result;
}
