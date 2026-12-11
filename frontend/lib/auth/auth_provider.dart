import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'local_auth_service.dart';
import 'auth_session.dart';

final localAuthServiceProvider = Provider<LocalAuthService>((ref) => LocalAuthService());

class AuthNotifier extends AsyncNotifier<AuthSession?> {
  @override
  Future<AuthSession?> build() => ref.read(localAuthServiceProvider).restoreSession();

  Future<void> login(String username, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(localAuthServiceProvider).login(
      username: username.trim(), password: password));
  }

  Future<void> register(String name, String username, String password) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => ref.read(localAuthServiceProvider).register(
      fullName: name.trim(), username: username.trim(), password: password));
  }

  Future<void> logout() async {
    await ref.read(localAuthServiceProvider).clearSession();
    state = const AsyncData(null);
  }
}

final authProvider = AsyncNotifierProvider<AuthNotifier, AuthSession?>(AuthNotifier.new);
