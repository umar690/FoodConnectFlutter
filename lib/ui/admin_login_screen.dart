import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../repositories/admin_repository.dart';
import '../repositories/backend.dart';
import 'admin_dashboard_screen.dart';
import 'theme.dart';

/// Email/password sign-in for administrators. The account must also be listed in the
/// Firestore "Admins" collection; no credentials are stored in the app.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AdminLoginScreen()));

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false, _hidePassword = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Already signed in as an administrator? Go straight to the dashboard.
    if (AdminRepository.instance.currentEmailUser != null) _checkExisting();
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _checkExisting() async {
    setState(() => _busy = true);
    try {
      final admin = await AdminRepository.instance.isCurrentAdmin();
      if (!mounted) return;
      setState(() => _busy = false);
      if (admin) _openDashboard();
    } catch (_) {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openDashboard() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => const AdminDashboardScreen()));

  Future<void> _signIn() async {
    FocusScope.of(context).unfocus();
    final email = _email.text.trim();
    final password = _password.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Wrong email or password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AdminRepository.instance.signIn(email, password);
      if (!mounted) return;
      _password.clear();
      _openDashboard();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = switch (e) {
          NotAdminException() => 'This account isn’t an administrator.',
          NotConfiguredException() => 'Firebase isn’t available on this device.',
          FirebaseAuthException(code: 'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-email') =>
            'Wrong email or password.',
          FirebaseAuthException(code: 'too-many-requests') =>
            'Too many attempts. Please wait a few minutes and try again.',
          FirebaseAuthException(code: 'network-request-failed') => 'No internet connection. Please try again.',
          _ => 'Couldn’t sign in: $e',
        };
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: GradientAppBar(title: const Text('Administrator Login')),
      body: AutofillGroup(
        child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(24),
            children: [
          Icon(Icons.admin_panel_settings_outlined, size: 64, color: AppColors.primary),
          const SizedBox(height: 12),
          const Text(
            'For City Food Cart staff. Sign in with the administrator email and password set up in Firebase.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 24),
          TextField(
            controller: _email,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email, AutofillHints.username],
            autocorrect: false,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _password,
            enabled: !_busy,
            obscureText: _hidePassword,
            autofillHints: const [AutofillHints.password],
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _signIn(),
            decoration: InputDecoration(
              labelText: 'Password',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: _hidePassword ? 'Show password' : 'Hide password',
                icon: Icon(_hidePassword ? Icons.visibility_outlined : Icons.visibility_off_outlined),
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : _signIn,
            child: Text(_busy ? 'Signing in…' : 'Sign in'),
          ),
        ]),
      ),
    );
  }
}
