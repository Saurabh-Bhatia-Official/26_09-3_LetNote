import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/theme/app_theme.dart';
import 'presentation/providers/theme_provider.dart';
import 'auth/auth_gate.dart';
import 'core/database/database_bootstrap.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize SQLite for the current platform.
  await initializeDatabaseFactory();

  runApp(const ProviderScope(child: LetNoteApp()));
}

class LetNoteApp extends ConsumerStatefulWidget {
  const LetNoteApp({super.key});

  @override
  ConsumerState<LetNoteApp> createState() => _LetNoteAppState();
}

class _LetNoteAppState extends ConsumerState<LetNoteApp> {
  @override
  void initState() {
    super.initState();
    unawaited(ref.read(themeProvider.notifier).loadPreferences());
  }

  @override
  Widget build(BuildContext context) {
    final themeState = ref.watch(themeProvider);

    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(themeState.accentColor),
      darkTheme: AppTheme.darkTheme(themeState.accentColor),
      themeMode: themeState.themeMode,
      themeAnimationDuration: const Duration(milliseconds: 420),
      themeAnimationCurve: Curves.easeInOutCubic,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: TextScaler.linear(themeState.fontScale)),
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AuthGate(),
    );
  }
}
