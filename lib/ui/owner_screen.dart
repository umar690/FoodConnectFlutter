import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/news_post.dart';
import '../repositories/account_repository.dart';
import '../repositories/backend.dart';
import '../repositories/login_guard.dart';
import '../repositories/news_repository.dart';
import '../repositories/owner_mode.dart';
import '../repositories/owner_repository.dart';
import '../utils/account_checks.dart';
import 'cart_refresh.dart';
import 'form_widgets.dart';
import 'owner_home.dart';
import 'rider_login.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner login. Owners sign in (or create a login) with the email given when the
/// restaurant was registered or set by the administrator, and confirm that email once. Then the
/// app switches to their own restaurant app ([OwnerHome]) and opens there until they log out.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key});

  /// The owner app is already open (owner mode): show its Orders tab instead.
  static Future<void> open(BuildContext context) => OwnerHome.showOrders()
      ? Future.value()
      : Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerScreen()));

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

enum _Step { login, verify, list }

class _OwnerScreenState extends State<OwnerScreen> with WidgetsBindingObserver {
  final _repo = OwnerRepository.instance;
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _again = TextEditingController();
  _Step _step = _Step.login;
  bool _busy = false;

  /// "Create owner login" was tapped: the password is typed twice.
  bool _creating = false;
  String? _error, _emailError, _passwordError, _againError;
  List<Restaurant>? _restaurants;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (_repo.currentEmailUser != null) WidgetsBinding.instance.addPostFrameCallback((_) => _checkVerified(false));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _email.dispose();
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  /// Back from the email app after confirming: refresh what's shown.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _step == _Step.verify) _checkVerified(false);
  }

  // ---- Sign in / create login ----

  /// Switches the form between logging in and creating a login.
  void _setCreating(bool creating) => setState(() {
    _creating = creating;
    _again.clear();
    _error = _emailError = _passwordError = _againError = null;
  });

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final create = _creating;
    final e = _email.text.trim();
    final p = _password.text;
    setState(() {
      _error = null;
      _emailError = AccountChecks.emailError(e, isNew: create);
      _passwordError = create
          ? AccountChecks.newPasswordError(p, e)
          : OwnerAccess.isValidPassword(p)
          ? null
          : trf('Password must be at least {n} characters', {'n': OwnerAccess.minPassword});
      _againError = create ? AccountChecks.repeatError(p, _again.text) : null;
    });
    if (_emailError != null || _passwordError != null || _againError != null) return;
    if (!await RiderLogin.okToSwitch(context) || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (create) {
        await _repo.createAccount(e, p);
      } else {
        await _repo.signIn(e, p);
      }
      if (!mounted) return;
      _password.clear();
      _again.clear();
      setState(() {
        _busy = false;
        _creating = false;
      });
      await _checkVerified(false);
    } catch (ex) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = ownerAuthError(ex);
      });
    }
  }

  Future<void> _forgot() async {
    final e = _email.text.trim();
    if (!OwnerAccess.isValidEmail(e)) return setState(() => _emailError = tr('Type your email above first'));
    setState(() => _emailError = null);
    try {
      await _repo.sendPasswordReset(e);
    } catch (_) {
      // Same message either way, so the screen doesn't reveal which emails have a login.
    }
    if (mounted) {
      toast(
        context,
        trf('If {email} has a login, a password reset link has been sent to it.', {
          'email': OwnerAccess.normalizeEmail(e),
        }),
      );
    }
  }

  // ---- Email confirmation ----

  Future<void> _checkVerified(bool userAsked) async {
    setState(() => _busy = true);
    bool verified;
    try {
      verified = await _repo.refresh();
    } catch (e) {
      verified = _repo.currentEmailUser?.emailVerified ?? false;
      if (mounted) toast(context, trf('Couldn’t check: {error}', {'error': e}));
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (_repo.currentEmailUser == null) {
      setState(() => _step = _Step.login);
    } else if (verified) {
      setState(() => _step = _Step.list);
      _loadRestaurants();
    } else {
      setState(() => _step = _Step.verify);
      if (userAsked) toast(context, tr('Not confirmed yet. Tap the link in the email first.'));
    }
  }

  Future<void> _resend() async {
    try {
      await _repo.sendVerification();
      if (mounted) toast(context, tr('Confirmation link sent'));
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t send: {error}', {'error': e}));
    }
  }

  Future<void> _signOut() async {
    await _repo.signOut();
    await OwnerMode.set(false);
    if (mounted) {
      setState(() {
        _step = _Step.login;
        _restaurants = null;
        _error = null;
      });
    }
  }

  Future<void> _loadRestaurants() async {
    setState(() => _busy = true);
    try {
      final list = await _repo.myRestaurants();
      if (!mounted) return;
      // Owner mode: from now on the app opens to the owner's restaurant.
      await OwnerMode.set(list.isNotEmpty);
      if (!mounted) return;
      if (list.isNotEmpty) {
        final want = await OwnerMode.selected();
        if (!mounted) return;
        final first = list.firstWhere((r) => r.restaurantId == want, orElse: () => list.first);
        OwnerHome.switchTo(context, list, first);
        return;
      }
      setState(() {
        _restaurants = list;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      // Logged in another way (e.g. a saved login) while the lock is on: the rules refuse it.
      if (isPermissionDenied(e) && await LoginGuard.isLocked(_repo.currentEmailUser?.email)) {
        await _signOut();
        if (mounted) {
          setState(() {
            _busy = false;
            _error = LoginGuard.lockedMessage();
          });
        }
        return;
      }
      if (!mounted) return;
      setState(() {
        _restaurants = [];
        _busy = false;
      });
      toast(context, trf('Couldn’t load your restaurants: {error}', {'error': e}));
    }
  }

  // ---- Screens ----

  Widget _login() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        tr(
          'Log in with the email your restaurant was registered with to update its menu, prices, photos and '
          'details.',
        ),
      ),
      const SizedBox(height: 16),
      EmailField(controller: _email, outlined: true, errorText: _emailError),
      const SizedBox(height: 12),
      PasswordField(
        controller: _password,
        outlined: true,
        errorText: _passwordError,
        newPassword: _creating,
        helperText: _creating ? tr('8 or more characters, with letters and numbers') : null,
        textInputAction: _creating ? TextInputAction.next : TextInputAction.done,
        onSubmitted: _creating ? null : (_) => _submit(),
      ),
      if (_creating) ...[
        const SizedBox(height: 12),
        PasswordField(
          controller: _again,
          outlined: true,
          label: tr('Type the password again'),
          errorText: _againError,
          newPassword: true,
          onSubmitted: (_) => _submit(),
        ),
      ],
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy ? null : _submit,
        child: OneLineText(_creating ? tr('Create owner login') : tr('Log in')),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: _busy ? null : () => _setCreating(!_creating),
        child: OneLineText(_creating ? tr('I already have a login') : tr('Create owner login')),
      ),
      if (!_creating) TextButton(onPressed: _busy ? null : _forgot, child: OneLineText(tr('Forgot password?'))),
    ],
  );

  Widget _verify() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        trf(
          'We sent a confirmation link to {email}.\n\n'
          'Open that email (check Spam too), tap the link, then come back and tap “I’ve confirmed my email”.',
          {'email': _repo.currentEmailUser?.email ?? ''},
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _busy ? null : () => _checkVerified(true),
        child: OneLineText(tr('I’ve confirmed my email')),
      ),
      TextButton(onPressed: _busy ? null : _resend, child: OneLineText(tr('Resend link'))),
    ],
  );

  Widget _list() {
    final list = _restaurants;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          trf('Signed in as {email}', {'email': _repo.currentEmailUser?.email ?? ''}),
          style: TextStyle(color: AppColors.textSecondary),
        ),
        if (list == null && _busy) const Skeleton(SkeletonKind.rows),
        if (list != null && list.isEmpty) ...[
          const SizedBox(height: 12),
          Text(
            tr(
              'No restaurant is linked to this email yet. Register your restaurant with this email '
              '(Account → Register your restaurant), or ask City Food Cart to add this email to your listing.',
            ),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _step != _Step.login;
    return Scaffold(
      appBar: GradientAppBar(
        title: Text(tr('Restaurant owner')),
        actions: [
          if (signedIn)
            TextButton(
              onPressed: _signOut,
              child: OneLineText(tr('Log out'), style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: !Backend.isConfigured
          ? StateMessage(
              icon: Icons.cloud_off,
              title: tr('Owner login isn’t available'),
              body: tr('This build isn’t connected to Firebase.'),
            )
          : CartRefresh(
              onRefresh: () => _step == _Step.list ? _loadRestaurants() : _checkVerified(false),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_busy && !(_step == _Step.list && _restaurants == null)) const LinearProgressIndicator(),
                  const SizedBox(height: 8),
                  switch (_step) {
                    _Step.login => _login(),
                    _Step.verify => _verify(),
                    _Step.list => _list(),
                  },
                ],
              ),
            ),
    );
  }
}

/// "`city` · Live in the app / Waiting for approval / Not approved".
String ownerStatusText(Restaurant r) {
  final city = (r.cityName ?? '').isEmpty ? '' : '${r.cityName} · ';
  return city +
      switch (r.approvalStatus) {
        Restaurant.statusApproved => tr('Live in the app'),
        Restaurant.statusRejected => tr('Not approved'),
        _ => tr('Waiting for approval'),
      };
}

/// A friendly message for a failed owner sign-in or sign-up.
String ownerAuthError(Object e) {
  if (e is NotConfiguredException) return tr('This build isn’t connected to Firebase.');
  if (e is LoginLockedException || e is WrongPasswordException) return e.toString();
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'network-request-failed':
        return tr(AccountRepository.errNetwork);
      case 'too-many-requests':
        return tr(AccountRepository.errTooMany);
      case 'email-already-in-use':
        return tr('This email already has a login. Use Log in, or Forgot password.');
      case 'weak-password':
        return trf('Password must be at least {n} characters', {'n': OwnerAccess.minPassword});
      case 'invalid-email':
        return tr('Enter a valid email address');
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'user-disabled':
        return tr('Email or password is wrong. No login yet? Tap Create owner login.');
    }
    return trf('Couldn’t sign in: {error}', {'error': e.message ?? e.code});
  }
  return trf('Couldn’t sign in: {error}', {'error': e});
}

/// "Post a deal": a deal for City Food Cart to check and publish in News for the restaurant's
/// city (sent hidden, see isOwnerDeal in firestore.rules).
Future<void> showOwnerDealDialog(BuildContext context, Restaurant r) async {
  final sent = await showDialog<bool>(context: context, builder: (_) => _OwnerDealDialog(r));
  if (sent == true && context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Deal sent')),
        content: Text(tr('Thanks! It will appear in News once City Food Cart approves it.')),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
      ),
    );
  }
}

class _OwnerDealDialog extends StatefulWidget {
  const _OwnerDealDialog(this.r);
  final Restaurant r;

  @override
  State<_OwnerDealDialog> createState() => _OwnerDealDialogState();
}

class _OwnerDealDialogState extends State<_OwnerDealDialog> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  bool _submitted = false;
  bool _sending = false;

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = _title.text.trim(), b = _body.text.trim();
    setState(() => _submitted = true);
    if (t.length < NewsPost.minTitle || b.isEmpty) return;
    setState(() => _sending = true);
    try {
      await NewsRepository.instance.submitOwnerDeal(widget.r, t, b);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      toast(context, trf('Couldn’t send: {error}', {'error': e}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _title.text.trim(), b = _body.text.trim();
    return AlertDialog(
      title: Text(trf('Deal from {restaurant}', {'restaurant': widget.r.restaurantName ?? ''})),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tr('City Food Cart checks your deal, then shows it in News for your city and notifies customers there.'),
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              maxLength: NewsPost.maxTitle,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr('Deal title, e.g. 20% off all pizzas this weekend'),
                border: const OutlineInputBorder(),
                errorText: _submitted && t.length < NewsPost.minTitle ? tr('Add a short title') : null,
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _body,
              maxLength: NewsPost.maxBody,
              minLines: 3,
              maxLines: 6,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: tr('Details: what, price, dates, conditions'),
                border: const OutlineInputBorder(),
                errorText: _submitted && b.isEmpty ? tr('Add the details') : null,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context, false), child: OneLineText(tr('Cancel'))),
        FilledButton(onPressed: _sending ? null : _send, child: OneLineText(_sending ? tr('Sending…') : tr('Send'))),
      ],
    );
  }
}
