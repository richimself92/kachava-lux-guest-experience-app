import 'package:flutter/material.dart';

import '../../core/admin_theme.dart';
import '../../core/auth_strings.dart';
import '../../core/staff_sign_in_port.dart';
import '../../data/admin_api_client.dart';
import '../../domain/admin_access_denied.dart';
import 'sign_in_screen.dart';

enum _Phase { checking, signedOut, signedIn }

/// Shows the Command Center only to signed-in staff (ADR-014). With
/// [enabled] false (local silent login) it shows [child] at once.
class StaffSignInGate extends StatefulWidget {
  const StaffSignInGate({
    super.key,
    required this.api,
    required this.enabled,
    required this.isEs,
    required this.child,
  });

  final AdminApiClient api;
  final bool enabled;
  final bool isEs;
  final Widget child;

  @override
  State<StaffSignInGate> createState() => _StaffSignInGateState();
}

class _StaffSignInGateState extends State<StaffSignInGate> {
  late _Phase _phase = widget.enabled ? _Phase.checking : _Phase.signedIn;
  bool _busy = false;
  bool _signingOut = false;
  String? _error;

  AuthStrings get _s => AuthStrings(widget.isEs);

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) return;
    widget.api.session.addListener(_onSession);
    _restore();
  }

  @override
  void dispose() {
    widget.api.session.removeListener(_onSession);
    super.dispose();
  }

  /// The session ended (expired token): reopen it silently or sign in again.
  void _onSession() {
    if (_signingOut || _phase != _Phase.signedIn) return;
    if (!widget.api.session.isAuthenticated) _restore();
  }

  Future<void> _restore() async {
    var open = false;
    try {
      open = await widget.api.restoreSession();
    } on AdminAccessDenied catch (_) {
      _error = _s.notRegistered;
    } catch (_) {
      _error = _s.failed;
    }
    if (mounted)
      setState(() => _phase = open ? _Phase.signedIn : _Phase.signedOut);
  }

  Future<void> _signIn() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.api.signInWithMicrosoft();
      _phase = _Phase.signedIn;
    } on StaffSignInCancelled {
      // Closed the popup: stay on the sign-in screen.
    } on AdminAccessDenied catch (_) {
      _error = _s.notRegistered;
    } catch (_) {
      _error = _s.failed;
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _signOut() async {
    _signingOut = true;
    await widget.api.signOut();
    _signingOut = false;
    if (mounted) setState(() => _phase = _Phase.signedOut);
  }

  @override
  Widget build(BuildContext context) {
    if (_phase == _Phase.signedIn) {
      return StaffSignOutScope(
          onSignOut: widget.enabled ? _signOut : null, child: widget.child);
    }
    return MaterialApp(
      title: 'Kachava Lux · Command Center',
      debugShowCheckedModeBanner: false,
      theme: KachavaAdminTheme.build(),
      home: SignInScreen(
        strings: _s,
        checking: _phase == _Phase.checking,
        busy: _busy,
        error: _error,
        onSignIn: _signIn,
      ),
    );
  }
}

/// Lets the shell offer "Sign out" (null in the local silent mode).
class StaffSignOutScope extends InheritedWidget {
  const StaffSignOutScope(
      {super.key, required this.onSignOut, required super.child});

  final VoidCallback? onSignOut;

  static VoidCallback? of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<StaffSignOutScope>()
      ?.onSignOut;

  @override
  bool updateShouldNotify(StaffSignOutScope oldWidget) =>
      onSignOut != oldWidget.onSignOut;
}
