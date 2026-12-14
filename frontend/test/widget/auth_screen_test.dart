import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:let_note/auth/auth_provider.dart';
import 'package:let_note/auth/auth_screen.dart';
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

Future<void> _waitForAuth(
  WidgetTester tester,
  ProviderContainer container,
) async {
  for (var i = 0; i < 60; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pump(const Duration(milliseconds: 50));
    final state = container.read(authProvider);
    if (!state.isLoading && state.asData?.value != null) {
      return;
    }
  }
}

void main() {
  late Database db;
  late LocalAuthService authService;

  setUpAll(sqfliteFfiInit);

  setUp(() async {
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
    authService = LocalAuthService(
      apiClient: LetNoteApiClient(baseUrl: ''),
      databaseProvider: () async => db,
      storage: _MemorySessionStorage(),
    );
  });

  tearDown(() => db.close());

  testWidgets('AuthScreen allows local registration and username login', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [localAuthServiceProvider.overrideWithValue(authService)],
        child: const MaterialApp(home: AuthScreen()),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(find.text('No local account on this device yet.'), findsOneWidget);

    await tester.tap(find.text('Create one'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), 'Test User');
    await tester.enterText(fields.at(1), 'local_tester');
    await tester.enterText(fields.at(2), 'password123');
    await tester.enterText(fields.at(3), 'password123');

    await tester.ensureVisible(find.text('Create my account'));
    await tester.tap(find.text('Create my account'));

    final container = ProviderScope.containerOf(
      tester.element(find.byType(AuthScreen)),
    );
    await _waitForAuth(tester, container);
    await tester.pumpAndSettle();

    final session = container.read(authProvider).asData?.value;
    expect(session, isNotNull);
    expect(session!.username, 'local_tester');

    await tester.runAsync(() => container.read(authProvider.notifier).logout());
    await tester.pumpAndSettle();
    expect(container.read(authProvider).asData?.value, isNull);

    // Log back in directly with username & password without a backend.
    await tester.tap(find.text('Already have an account?  Login'));
    await tester.pumpAndSettle();

    final loginFields = find.byType(TextFormField);
    expect(loginFields, findsNWidgets(2));
    await tester.enterText(loginFields.at(0), 'local_tester');
    await tester.enterText(loginFields.at(1), 'password123');

    await tester.ensureVisible(find.text('Login securely'));
    await tester.tap(find.text('Login securely'));
    await _waitForAuth(tester, container);
    await tester.pumpAndSettle();

    final loggedInSession = container.read(authProvider).asData?.value;
    expect(loggedInSession, isNotNull);
    expect(loggedInSession!.username, 'local_tester');
  });
}
