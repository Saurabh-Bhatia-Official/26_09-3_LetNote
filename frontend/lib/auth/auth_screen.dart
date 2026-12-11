import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'auth_provider.dart';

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

  @override
  void initState() {
    super.initState();
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
    _fade = CurvedAnimation(parent: _introController, curve: Curves.easeOut);
    _slide = Tween<Offset>(begin: const Offset(0, .08), end: Offset.zero)
        .animate(CurvedAnimation(parent: _introController, curve: Curves.easeOutCubic));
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
    if (!mounted) return;
    final state = ref.read(authProvider);
    state.whenOrNull(
      error: (error, _) => ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          behavior: SnackBarBehavior.floating,
          margin: const EdgeInsets.all(16),
        ),
      ),
    );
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
                      ? [const Color(0xFF101827), const Color(0xFF17243A), const Color(0xFF111827)]
                      : [const Color(0xFFF0F4FF), const Color(0xFFF8F7FF), const Color(0xFFEAF7F6)],
                ),
              ),
            ),
          ),
          Positioned(top: -90, right: -70, child: _GlowOrb(color: colors.primary.withValues(alpha: .13), size: 260)),
          Positioned(bottom: -110, left: -80, child: _GlowOrb(color: colors.secondary.withValues(alpha: .12), size: 300)),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
                child: FadeTransition(
                  opacity: _fade,
                  child: SlideTransition(
                    position: _slide,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 980),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final wide = constraints.maxWidth >= 720;
                          return Container(
                            decoration: BoxDecoration(
                              color: theme.cardColor.withValues(alpha: .96),
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(color: theme.dividerColor.withValues(alpha: .55)),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withValues(alpha: isDark ? .22 : .08), blurRadius: 42, offset: const Offset(0, 18)),
                              ],
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: wide
                                ? Row(
                                    children: [
                                      Expanded(flex: 5, child: _buildWelcomePanel(colors)),
                                      Expanded(flex: 5, child: _buildFormPanel(theme, colors, loading)),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      _buildCompactBrand(colors),
                                      _buildFormPanel(theme, colors, loading),
                                    ],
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
          colors: [colors.primary, const Color(0xFF5B62D6), const Color(0xFF278F91)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(children: [
            _logoTile(),
            const SizedBox(width: 12),
            const Text('LetNote', style: TextStyle(color: Colors.white, fontSize: 23, fontWeight: FontWeight.w800, letterSpacing: .2)),
          ]),
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Your thoughts.\nYour space.', style: TextStyle(color: Colors.white, fontSize: 39, height: 1.12, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            Text('A calm, organised place for ideas, plans and everything worth remembering.', style: TextStyle(color: Colors.white.withValues(alpha: .86), fontSize: 16, height: 1.55)),
            const SizedBox(height: 30),
            const _FeatureLine(icon: Icons.offline_bolt_rounded, title: 'Works completely offline', subtitle: 'Your notes stay on this device.'),
            const SizedBox(height: 18),
            const _FeatureLine(icon: Icons.lock_outline_rounded, title: 'Private by design', subtitle: 'Local account. No server sign-in.'),
            const SizedBox(height: 18),
            const _FeatureLine(icon: Icons.auto_graph_rounded, title: 'A clearer overview', subtitle: 'See your notes and activity at a glance.'),
          ]),
          Text('CAPTURE • ORGANISE • FOCUS', style: TextStyle(color: Colors.white.withValues(alpha: .75), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 2.1)),
        ],
      ),
    );
  }

  Widget _buildCompactBrand(ColorScheme colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(28, 28, 28, 18),
      child: Row(children: [
        Container(
          width: 52, height: 52,
          decoration: BoxDecoration(color: colors.primary.withValues(alpha: .10), borderRadius: BorderRadius.circular(16)),
          child: Center(child: _logoTile(size: 40, light: false)),
        ),
        const SizedBox(width: 13),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('LetNote', style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: colors.primary)),
          Text('YOUR OFFLINE WORKSPACE', style: TextStyle(fontSize: 10, letterSpacing: 1.5, color: colors.onSurfaceVariant, fontWeight: FontWeight.w700)),
        ]),
      ]),
    );
  }

  Widget _buildFormPanel(ThemeData theme, ColorScheme colors, bool loading) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(34, 38, 34, 34),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(children: [
              Container(width: 8, height: 8, decoration: BoxDecoration(color: const Color(0xFF20A779), shape: BoxShape.circle)),
              const SizedBox(width: 8),
              Text('OFFLINE MODE', style: theme.textTheme.labelSmall?.copyWith(color: const Color(0xFF15956B), letterSpacing: 1.5, fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 20),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              transitionBuilder: (child, animation) => FadeTransition(opacity: animation, child: SlideTransition(position: Tween<Offset>(begin: const Offset(.04, 0), end: Offset.zero).animate(animation), child: child)),
              child: Column(key: ValueKey(_create), crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_create ? 'Create your account' : 'Welcome back', style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -.7)),
                const SizedBox(height: 8),
                Text(_create ? 'Set up your private space on this device.' : 'Sign in to continue where you left off.', style: theme.textTheme.bodyMedium?.copyWith(color: theme.hintColor, height: 1.45)),
              ]),
            ),
            const SizedBox(height: 28),
            if (_create) ...[
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Full name', prefixIcon: Icon(Icons.badge_outlined)),
                validator: (v) => (v == null || v.trim().length < 2) ? 'Enter your full name' : null,
              ),
              const SizedBox(height: 15),
            ],
            TextFormField(
              controller: _username,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Username', prefixIcon: Icon(Icons.alternate_email_rounded), helperText: '3–24 characters • letters, numbers or underscore'),
              validator: (v) => (v == null || !RegExp(r'^[a-zA-Z0-9_]{3,24}$').hasMatch(v.trim())) ? 'Use 3–24 letters, numbers or underscores' : null,
            ),
            const SizedBox(height: 15),
            TextFormField(
              controller: _password,
              obscureText: !_showPassword,
              textInputAction: _create ? TextInputAction.next : TextInputAction.done,
              onFieldSubmitted: (_) { if (!_create) _submit(); },
              decoration: InputDecoration(
                labelText: 'Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(onPressed: () => setState(() => _showPassword = !_showPassword), icon: Icon(_showPassword ? Icons.visibility_off_rounded : Icons.visibility_rounded)),
              ),
              validator: (v) => (v == null || v.length < 8) ? 'Password must contain at least 8 characters' : null,
            ),
            if (_create) ...[
              const SizedBox(height: 15),
              TextFormField(
                controller: _confirm,
                obscureText: true,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: const InputDecoration(labelText: 'Confirm password', prefixIcon: Icon(Icons.verified_user_outlined)),
                validator: (v) => v != _password.text ? 'Passwords do not match' : null,
              ),
            ],
            if (ref.watch(authProvider).hasError) ...[
              const SizedBox(height: 14),
              Text(ref.watch(authProvider).error.toString(), style: TextStyle(color: colors.error), textAlign: TextAlign.center),
            ],
            const SizedBox(height: 24),
            SizedBox(
              height: 54,
              child: FilledButton(
                onPressed: loading ? null : _submit,
                style: FilledButton.styleFrom(shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), elevation: 0),
                child: loading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Row(mainAxisAlignment: MainAxisAlignment.center, children: [Text(_create ? 'Create my account' : 'Login securely', style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(width: 9), const Icon(Icons.arrow_forward_rounded, size: 19)]),
              ),
            ),
            const SizedBox(height: 16),
            Center(
              child: TextButton(
                onPressed: loading ? null : () {
                  ref.invalidate(authProvider);
                  setState(() {
                  _create = !_create;
                  _formKey.currentState?.reset();
                  _password.clear();
                  _confirm.clear();
                  });
                },
                child: Text(_create ? 'Already have an account?  Login' : 'New to LetNote?  Create account', style: TextStyle(fontWeight: FontWeight.w700, color: colors.primary)),
              ),
            ),
            const SizedBox(height: 10),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.phone_android_rounded, size: 15, color: theme.hintColor),
              const SizedBox(width: 6),
              Text('No internet • No server • Stored locally', style: theme.textTheme.labelSmall?.copyWith(color: theme.hintColor)),
            ]),
          ],
        ),
      ),
    );
  }

  Widget _logoTile({double size = 54, bool light = true}) => Container(
    width: size, height: size,
    padding: EdgeInsets.all(size * .12),
    decoration: BoxDecoration(color: light ? Colors.white : Colors.transparent, borderRadius: BorderRadius.circular(size * .25)),
    child: Image.asset('assets/images/logo_icon.png', fit: BoxFit.contain, errorBuilder: (_, __, ___) => Icon(Icons.sticky_note_2_rounded, size: size * .72, color: light ? const Color(0xFF4C55C8) : null)),
  );
}

class _FeatureLine extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const _FeatureLine({required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) => Row(children: [
    Container(width: 42, height: 42, decoration: BoxDecoration(color: Colors.white.withValues(alpha: .16), borderRadius: BorderRadius.circular(13)), child: Icon(icon, color: Colors.white, size: 21)),
    const SizedBox(width: 13),
    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
      const SizedBox(height: 3),
      Text(subtitle, style: TextStyle(color: Colors.white.withValues(alpha: .78), fontSize: 12)),
    ])),
  ]);
}

class _GlowOrb extends StatelessWidget {
  final Color color;
  final double size;
  const _GlowOrb({required this.color, required this.size});
  @override
  Widget build(BuildContext context) => IgnorePointer(child: Container(width: size, height: size, decoration: BoxDecoration(shape: BoxShape.circle, color: color)));
}
