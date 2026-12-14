import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:let_note/auth/local_auth_service.dart';
import 'package:let_note/core/network/letnote_api_client.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class _MemorySessionStorage implements AuthSessionStorage {
  final Map<String, String> _values = {};

  @override
  Future<void> delete(String key) async => _values.remove(key);

  @override
  Future<String?> read(String key) async => _values[key];

  @override
  Future<void> write(String key, String value) async => _values[key] = value;
}

void main() {
  late Database db;
  late _MemorySessionStorage storage;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
    storage = _MemorySessionStorage();
    db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    await db.execute('''CREATE TABLE local_users (
      id TEXT PRIMARY KEY,
      remote_id TEXT,
      full_name TEXT NOT NULL,
      username TEXT NOT NULL COLLATE NOCASE UNIQUE,
      email TEXT,
      password_hash TEXT NOT NULL,
      password_salt TEXT NOT NULL,
      password_iterations INTEGER NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1,
      last_login_at TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL DEFAULT ''
    )''');
  });

  tearDown(() => db.close());

  test('offline SQLite register, login, restore, and logout with username', () async {
    final service = LocalAuthService(
      apiClient: LetNoteApiClient(baseUrl: ''),
      databaseProvider: () async => db,
      storage: storage,
    );

    expect(await service.hasLocalAccount(), isFalse);

    final registered = await service.register(
      fullName: 'Alice Local',
      username: 'alice_local',
      password: 'password123',
    );
    expect(registered.username, 'alice_local');
    expect(registered.canSync, isFalse);
    expect(await service.hasLocalAccount(), isTrue);

    final restored = await service.restoreSession();
    expect(restored?.userId, registered.userId);

    await service.clearSession();
    expect(await service.restoreSession(), isNull);

    final loggedIn = await service.login(
      username: 'ALICE_LOCAL',
      password: 'password123',
    );
    expect(loggedIn.userId, registered.userId);
    expect(loggedIn.fullName, 'Alice Local');
    expect(loggedIn.lastLoginAt, isNotNull);

    await expectLater(
      service.login(username: 'alice_local', password: 'wrong-password'),
      throwsA(isA<LocalAuthException>()),
    );
  });

  test('offline SQLite supports email identity and multiple accounts', () async {
    final service = LocalAuthService(
      apiClient: LetNoteApiClient(baseUrl: ''),
      databaseProvider: () async => db,
      storage: storage,
    );

    await service.register(
      fullName: 'User One',
      username: 'user_one',
      password: 'password123',
    );
    await service.clearSession();

    final second = await service.register(
      fullName: 'User Two',
      username: 'two@example.com',
      password: 'password456',
    );
    expect(second.username, 'two@example.com');

    final loggedInSecond = await service.login(
      username: 'TWO@EXAMPLE.COM',
      password: 'password456',
    );
    expect(loggedInSecond.userId, second.userId);
  });

  test('online login syncs tokens to SQLite and falls back offline', () async {
    var serverUp = true;
    final mockHttp = MockClient((request) async {
      if (!serverUp) {
        throw http.ClientException('Connection refused', request.url);
      }
      if (request.url.path == '/api/v1/auth/login') {
        return http.Response(
          jsonEncode({
            'accessToken': 'access-1',
            'refreshToken': 'refresh-1',
            'tokenType': 'Bearer',
            'expiresIn': 3600,
            'userId': '00000000-0000-0000-0000-000000000001',
            'email': 'remote@example.com',
            'username': 'remote_user',
            'displayName': 'Remote User',
            'lastLoginAt': '2026-12-14T00:00:00Z',
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      if (request.url.path == '/api/v1/auth/logout') {
        return http.Response('', 204);
      }
      return http.Response('{}', 404);
    });

    final api = LetNoteApiClient(
      baseUrl: 'http://localhost:8086',
      client: mockHttp,
    );
    final service = LocalAuthService(
      apiClient: api,
      databaseProvider: () async => db,
      storage: storage,
    );

    final onlineSession = await service.login(
      username: 'remote_user',
      password: 'StrongPass123',
    );
    expect(onlineSession.canSync, isTrue);
    expect(onlineSession.apiEmail, 'remote@example.com');
    expect(onlineSession.username, 'remote_user');

    await service.clearSession();
    expect(api.accessToken, isNull);

    // Server goes offline; SQLite cached credentials still authenticate locally.
    serverUp = false;
    final offlineSession = await service.login(
      username: 'remote@example.com',
      password: 'StrongPass123',
    );
    expect(offlineSession.userId, '00000000-0000-0000-0000-000000000001');
    expect(offlineSession.canSync, isFalse);
  });

  test('demo login creates and restores guest session', () async {
    final service = LocalAuthService(
      apiClient: LetNoteApiClient(baseUrl: ''),
      databaseProvider: () async => db,
      storage: storage,
    );

    final demo = await service.loginAsDemo();
    expect(demo.isDemo, isTrue);
    expect(demo.canSync, isFalse);

    final restored = await service.restoreSession();
    expect(restored?.isDemo, isTrue);
    expect(restored?.userId, demo.userId);
  });
}
