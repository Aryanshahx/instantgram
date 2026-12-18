import 'package:firebase_auth/firebase_auth.dart';
import '../../../core/services/account_family.dart';
import '../../settings/presentation/accounts_screen.dart' show afterLoginChoice;
import 'package:flutter/material.dart';

import '../../shell/main_shell.dart';
import '../../splash/presentation/splash_screen.dart';
import '../data/auth_service.dart';
import 'login_screen.dart';
import 'google_profile_gate.dart';
import 'permission_gate.dart';

/// Shows Login when signed out, the main app when signed in.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService.instance.authStateChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const SplashScreen();
        }
        final user = snap.data;
        if (user == null) return const LoginScreen();
        // v0.17: notifications + lock screen calls must be allowed
        final choice = _AccountChoiceGate(key: ValueKey('choice-${user.uid}'), uid: user.uid);
        if (user.providerData.any((p) => p.providerId == 'google.com')) {
          return GoogleProfileGate(key: ValueKey('google-profile-${user.uid}'), user: user, child: choice);
        }
        return choice;
      },
    );
  }
}

/// Resolve an email login before permissions, feed subscriptions or calls start.
class _AccountChoiceGate extends StatefulWidget {
  const _AccountChoiceGate({super.key, required this.uid});
  final String uid;
  @override
  State<_AccountChoiceGate> createState() => _AccountChoiceGateState();
}

class _AccountChoiceGateState extends State<_AccountChoiceGate> {
  late bool _ready;
  bool _failed = false;
  @override
  void initState() {
    super.initState();
    final family = AccountFamily.instance;
    _ready = !family.askAfterLogin && family.wantUid.isEmpty;
    if (!_ready) WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }
  Future<void> _run() async {
    if (!mounted) return;
    setState(() => _failed = false);
    try {
      await afterLoginChoice(context, widget.uid, rethrowRefreshError: true);
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }
  @override
  Widget build(BuildContext context) => _ready
      ? PermissionGate(key: ValueKey('gate-${widget.uid}'),
          child: MainShell(key: ValueKey(widget.uid), uid: widget.uid))
      : Scaffold(body: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (_failed) ...[
            const Text('Could not load your accounts. Check your connection.'),
            TextButton(onPressed: _run, child: const Text('Try again')),
            TextButton(onPressed: () => AuthService.instance.signOut(), child: const Text('Sign out')),
          ] else ...[
            const CircularProgressIndicator(), const SizedBox(height: 16), const Text('Finding your accounts…'),
          ],
        ])));
}
