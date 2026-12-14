import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'local_auth_service.dart';
import 'auth_session.dart';

final localAuthServiceProvider = Provider<LocalAuthService>(
  (ref) => LocalAuthService(),
);

class AuthNotifier extends AsyncNotifier<AuthSession?> {
  @override
  Future<AuthSession?> build() =>
      ref.read(localAuthServiceProvider).restoreSession();

  Future<void> login(String username, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref
          .read(localAuthServiceProvider)
          .login(username: username.trim(), password: password),
    );
  }

  Future<void> register(String name, String username, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref
          .read(localAuthServiceProvider)
          .register(
            fullName: name.trim(),
            username: username.trim(),
            password: password,
          ),
    );
  }

  Future<void> continueAsDemo() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(
      () => ref.read(localAuthServiceProvider).loginAsDemo(),
    );
  }

  Future<void> logout() async {
    await ref.read(localAuthServiceProvider).clearSession();
    state = const AsyncData(null);
  }

  /// Applies a session whose access/refresh tokens were renewed by a silent
  /// refresh (used by background sync). Rebuilds only if values changed.
  void replaceSession(AuthSession session) {
    final current = state.asData?.value;
    if (current == null) return;
    if (current.apiAccessToken == session.apiAccessToken &&
        current.apiRefreshToken == session.apiRefreshToken) {
      return;
    }
    state = AsyncData(session);
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthSession?>(
  AuthNotifier.new,
);
