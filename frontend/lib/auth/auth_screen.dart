import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:ui' as ui;
import 'auth_provider.dart';
import '../core/constants/app_constants.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  late final AnimationController _introController;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;
  bool _create = false;
  bool _showPassword = false;
  bool _cardHovered = false;
  bool? _hasLocalAccount;

  bool get _remoteConfigured => AppConstants.apiBaseUrl.isNotEmpty;

  String? _validateIdentity(String? value) {
    final identity = value?.trim() ?? '';
    if (identity.contains('@')) {
      return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(identity)
          ? null
          : 'Enter a valid email address';
    }
    return RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(identity)
        ? null
        : 'Use a valid email or 3–24 letters, numbers or underscores';
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (!_create) {
      return password.isEmpty ? 'Enter your password' : null;
    }
    final minLength = _remoteConfigured ? 10 : 8;
    if (password.length < minLength) {
      return 'Password must contain at least $minLength characters';
    }
    if (_remoteConfigured &&
        (!RegExp(r'[A-Za-z]').hasMatch(password) ||
            !RegExp(r'\d').hasMatch(password))) {
      return 'Password must include at least one letter and one digit';
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
    _fade = CurvedAnimation(parent: _introController, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, .08), end: Offset.zero)
        .animate(
          CurvedAnimation(parent: _introController, curve: Curves.easeOutCubic),
        );
    _checkLocalAccount();
  }

  Future<void> _checkLocalAccount() async {
    final hasAccount = await ref.read(localAuthServiceProvider).hasLocalAccount();
    if (!mounted) return;
    setState(() => _hasLocalAccount = hasAccount);
  }

  @override
  void dispose() {
    _introController.dispose();
    _name.dispose();
    _username.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final notifier = ref.read(authProvider.notifier);
    if (_create) {
      await notifier.register(_name.text, _username.text, _password.text);
    } else {
      await notifier.login(_username.text, _password.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final authState = ref.watch(authProvider);
    final loading = authState.isLoading;
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: isDark
                      ? [
                          colors.surface,
                          colors.surfaceContainerHighest,
                          colors.surface,
                        ]
                      : [
                          colors.surfaceContainerLow,
                          colors.surface,
                          colors.surfaceContainerLow,
                        ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -90,
            right: -70,
            child: _GlowOrb(
              color: colors.primary.withValues(alpha: .13),
              size: 260,
            ),
          ),
          Positioned(
            bottom: -110,
            left: -80,
            child: _GlowOrb(
              color: colors.secondary.withValues(alpha: .12),
              size: 300,
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 28,
                ),
                child: FadeTransition(
                  opacity: _fade,
                  child: SlideTransition(
                    position: _slide,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 980),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 720;
                          return MouseRegion(
                            onEnter: (_) => setState(() => _cardHovered = true),
                            onExit: (_) => setState(() => _cardHovered = false),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              transform: Matrix4.translationValues(
                                0,
                                _cardHovered ? -3 : 0,
                                0,
                              ),
                              decoration: BoxDecoration(
                                color: theme.cardColor.withValues(alpha: .96),
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: _cardHovered
                                      ? colors.primary.withValues(alpha: .4)
                                      : theme.dividerColor.withValues(
                                          alpha: .65,
                                        ),
                                  width: _cardHovered ? 1.4 : 1,
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: _cardHovered
                                          ? (isDark ? .28 : .12)
                                          : (isDark ? .22 : .08),
                                    ),
                                    blurRadius: _cardHovered ? 50 : 40,
                                    offset: Offset(0, _cardHovered ? 22 : 16),
                                  ),
                                ],
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: wide
                                  ? Row(
                                      children: [
                                        Expanded(
                                          flex: 5,
                                          child: _buildWelcomePanel(colors),
                                        ),
                                        Expanded(
                                          flex: 5,
                                          child: _buildFormPanel(
                                            theme,
                                            colors,
                                            loading,
                                          ),
                                        ),
                                      ],
                                    )
                                  : Column(
                                      children: [
                                        _buildCompactBrand(colors),
                                        _buildFormPanel(theme, colors, loading),
                                      ],
                                    ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomePanel(ColorScheme colors) {
    return Container(
      constraints: const BoxConstraints(minHeight: 590),
      padding: const EdgeInsets.all(42),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [colors.primary, colors.secondary, colors.tertiary],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              _logoTile(),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  AppConstants.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 23,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .2,
                  ),
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppConstants.authHeadline,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 39,
                  height: 1.12,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                AppConstants.authDescription,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: .86),
                  fontSize: 16,
                  height: 1.55,
                ),
              ),
              const SizedBox(height: 30),
              _FeatureLine(
                icon: Icons.offline_bolt_rounded,
                title: AppConstants.authOfflineFeature,
                subtitle: _remoteConfigured
                    ? 'Saved locally and synced to your server.'
                    : 'Your notes stay on this device.',
              ),
              const SizedBox(height: 18),
              _FeatureLine(
                icon: Icons.lock_outline_rounded,
                title: AppConstants.authPrivacyFeature,
                subtitle: _remoteConfigured
                    ? 'Protected server account with a local offline copy.'
                    : 'Private local account; no server required.',
              ),
              const SizedBox(height: 18),
              _FeatureLine(
                icon: Icons.auto_graph_rounded,
                title: AppConstants.authOverviewFeature,
                subtitle: 'See your notes and activity at a glance.',
              ),
            ],
          ),
          Text(
            AppConstants.appTagline.toUpperCase(),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: .75),
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 2.1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompactBrand(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 18),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colors.primary.withValues(alpha: .10),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(child: _logoTile(size: 40, light: false)),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  AppConstants.appName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: colors.primary,
                  ),
                ),
                Text(
                  AppConstants.appTagline.toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.1,
                    color: colors.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFormPanel(ThemeData theme, ColorScheme colors, bool loading) {
    final authState = ref.watch(authProvider);
    final compact = MediaQuery.sizeOf(context).width < 420;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        compact ? 22 : 36,
        34,
        compact ? 22 : 36,
        32,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colors.tertiary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _remoteConfigured
                          ? 'AUTOMATIC SERVER SYNC'
                          : 'OFFLINE MODE',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: colors.tertiary,
                        letterSpacing: 1.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(.04, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey(_create),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _create ? 'Create your account' : 'Welcome back',
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -.7,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _create
                            ? _remoteConfigured
                                  ? 'Create a server account with a private local copy.'
                                  : 'Set up your private space on this device.'
                            : 'Sign in to continue where you left off.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.hintColor,
                          height: 1.45,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                if (_create) ...[
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Full name',
                      prefixIcon: Icon(Icons.badge_outlined),
                    ),
                    validator: (v) => (v == null || v.trim().length < 2)
                        ? 'Enter your full name'
                        : null,
                  ),
                  const SizedBox(height: 15),
                ],
                TextFormField(
                  controller: _username,
                  textInputAction: TextInputAction.next,
                  autocorrect: false,
                  decoration: InputDecoration(
                    labelText: _remoteConfigured
                        ? 'Email or username'
                        : 'Username or email',
                    prefixIcon: const Icon(Icons.alternate_email_rounded),
                    helperText: _remoteConfigured
                        ? 'A configured Spring API account will sync automatically.'
                        : '3–24 letters, numbers or underscore, or an email',
                  ),
                  validator: _validateIdentity,
                ),
                const SizedBox(height: 15),
                TextFormField(
                  controller: _password,
                  obscureText: !_showPassword,
                  textInputAction: _create
                      ? TextInputAction.next
                      : TextInputAction.done,
                  onFieldSubmitted: (_) {
                    if (!_create) _submit();
                  },
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    helperText: _create
                        ? (_remoteConfigured
                              ? 'At least 10 characters with a letter and a digit'
                              : 'At least 8 characters')
                        : null,
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                      icon: Icon(
                        _showPassword
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                      ),
                    ),
                  ),
                  validator: _validatePassword,
                ),
                if (!_create &&
                    !_remoteConfigured &&
                    _hasLocalAccount == false) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.primaryContainer.withValues(alpha: .45),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: colors.primary,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'No local account on this device yet.',
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                        TextButton(
                          onPressed: loading
                              ? null
                              : () {
                                  ref.invalidate(authProvider);
                                  setState(() {
                                    _create = true;
                                    _formKey.currentState?.reset();
                                  });
                                },
                          child: const Text('Create one'),
                        ),
                      ],
                    ),
                  ),
                ],
                if (_create) ...[
                  const SizedBox(height: 15),
                  TextFormField(
                    controller: _confirm,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Confirm password',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                    validator: (v) =>
                        v != _password.text ? 'Passwords do not match' : null,
                  ),
                ],
                if (authState.hasError) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 19,
                          color: colors.onErrorContainer,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            authState.error.toString(),
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: loading ? null : _submit,
                    style:
                        FilledButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ).copyWith(
                          elevation: WidgetStateProperty.resolveWith(
                            (states) =>
                                states.contains(WidgetState.hovered) ? 3 : 0,
                          ),
                          overlayColor: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.hovered)
                                ? colors.onPrimary.withValues(alpha: .10)
                                : null,
                          ),
                        ),
                    child: loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _create
                                    ? 'Create my account'
                                    : 'Login securely',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(width: 9),
                              const Icon(Icons.arrow_forward_rounded, size: 19),
                            ],
                          ),
                  ),
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: loading
                      ? null
                      : () async {
                          await ref
                              .read(authProvider.notifier)
                              .continueAsDemo();
                          if (!mounted) return;
                          final state = ref.read(authProvider);
                          state.whenOrNull(
                            error: (error, _) =>
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(error.toString()),
                                    behavior: SnackBarBehavior.floating,
                                  ),
                                ),
                          );
                        },
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: const Text('Try demo without signing in'),
                  style:
                      OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ).copyWith(
                        overlayColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.hovered)
                              ? colors.primary.withValues(alpha: .08)
                              : null,
                        ),
                      ),
                ),
                const SizedBox(height: 5),
                Text(
                  'No username or password needed. Demo data stays on this device.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.hintColor,
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: loading
                        ? null
                        : () {
                            ref.invalidate(authProvider);
                            setState(() {
                              _create = !_create;
                              _formKey.currentState?.reset();
                              _password.clear();
                              _confirm.clear();
                            });
                          },
                    child: Text(
                      _create
                          ? 'Already have an account?  Login'
                          : 'New to ${AppConstants.appName}?  Create account',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.phone_android_rounded,
                      size: 15,
                      color: theme.hintColor,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        _remoteConfigured
                            ? 'Stored locally • Automatically synced when online'
                            : 'No internet • No server • Stored locally',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.hintColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _logoTile({double size = 54, bool light = true}) => Container(
    width: size,
    height: size,
    padding: EdgeInsets.all(size * .12),
    decoration: BoxDecoration(
      color: light ? Colors.white : Colors.transparent,
      borderRadius: BorderRadius.circular(size * .25),
    ),
    child: Image.asset(
      AppConstants.logoIconPath,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => Icon(
        Icons.sticky_note_2_rounded,
        size: size * .72,
        color: light ? Theme.of(context).colorScheme.primary : null,
      ),
    ),
  );
}

class _FeatureLine extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _FeatureLine({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  State<_FeatureLine> createState() => _FeatureLineState();
}

class _FeatureLineState extends State<_FeatureLine> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
    onEnter: (_) => setState(() => _hovered = true),
    onExit: (_) => setState(() => _hovered = false),
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      transform: Matrix4.translationValues(_hovered ? 3 : 0, 0, 0),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: _hovered ? .14 : .05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.white.withValues(alpha: _hovered ? .18 : .06),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .17),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(widget.icon, color: Colors.white, size: 21),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  widget.subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: .80),
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _GlowOrb extends StatelessWidget {
  final Color color;
  final double size;
  const _GlowOrb({required this.color, required this.size});
  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ImageFiltered(
      imageFilter: ui.ImageFilter.blur(sigmaX: 48, sigmaY: 48),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    ),
  );
}
