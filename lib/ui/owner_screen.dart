import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../models/news_post.dart';
import '../repositories/backend.dart';
import '../repositories/news_repository.dart';
import '../repositories/owner_repository.dart';
import 'menu_editor_screen.dart';
import 'owner_details_screen.dart';
import 'restaurant_details_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner login. Owners sign in (or create a login) with the email given when the
/// restaurant was registered or set by the administrator, confirm that email once, and then
/// edit their restaurant's details, photos and menu, and send deals for News.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerScreen()));

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

enum _Step { login, verify, list }

class _OwnerScreenState extends State<OwnerScreen> with WidgetsBindingObserver {
  final _repo = OwnerRepository.instance;
  final _email = TextEditingController();
  final _password = TextEditingController();
  _Step _step = _Step.login;
  bool _busy = false;
  String? _error;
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
    super.dispose();
  }

  /// Back from the email app after confirming: refresh what's shown.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _step == _Step.verify) _checkVerified(false);
  }

  // ---- Sign in / create login ----

  Future<void> _submit(bool create) async {
    FocusScope.of(context).unfocus();
    final e = _email.text.trim();
    final p = _password.text;
    if (!OwnerAccess.isValidEmail(e)) return setState(() => _error = 'Enter a valid email address');
    if (!OwnerAccess.isValidPassword(p)) {
      return setState(() => _error = 'Password must be at least ${OwnerAccess.minPassword} characters');
    }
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
      setState(() => _busy = false);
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
    if (!OwnerAccess.isValidEmail(e)) return setState(() => _error = 'Enter a valid email address');
    try {
      await _repo.sendPasswordReset(e);
    } catch (_) {
      // Same message either way, so the screen doesn't reveal which emails have a login.
    }
    if (mounted) {
      toast(context, 'If ${OwnerAccess.normalizeEmail(e)} has a login, a password reset link has been sent to it.');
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
      if (mounted) toast(context, 'Couldn’t check: $e');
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
      if (userAsked) toast(context, 'Not confirmed yet. Tap the link in the email first.');
    }
  }

  Future<void> _resend() async {
    try {
      await _repo.sendVerification();
      if (mounted) toast(context, 'Confirmation link sent');
    } catch (e) {
      if (mounted) toast(context, 'Couldn’t send: $e');
    }
  }

  Future<void> _signOut() async {
    await _repo.signOut();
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
      setState(() {
        _restaurants = list;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _restaurants = [];
        _busy = false;
      });
      toast(context, 'Couldn’t load your restaurants: $e');
    }
  }

  // ---- Screens ----

  Widget _login() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text(
            'Log in with the email your restaurant was registered with to update its menu, prices, photos and '
            'details.'),
        const SizedBox(height: 16),
        TextField(
          controller: _email,
          keyboardType: TextInputType.emailAddress,
          autocorrect: false,
          autofillHints: const [AutofillHints.email],
          decoration: const InputDecoration(labelText: 'Email', border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _password,
          obscureText: true,
          autofillHints: const [AutofillHints.password],
          decoration: const InputDecoration(labelText: 'Password', border: OutlineInputBorder()),
          onSubmitted: (_) => _submit(false),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        const SizedBox(height: 16),
        FilledButton(onPressed: _busy ? null : () => _submit(false), child: const Text('Log in')),
        const SizedBox(height: 8),
        OutlinedButton(onPressed: _busy ? null : () => _submit(true), child: const Text('Create owner login')),
        TextButton(onPressed: _busy ? null : _forgot, child: const Text('Forgot password?')),
      ]);

  Widget _verify() => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('We sent a confirmation link to ${_repo.currentEmailUser?.email ?? ''}.\n\n'
            'Open that email (check Spam too), tap the link, then come back and tap “I’ve confirmed my email”.'),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: _busy ? null : () => _checkVerified(true), child: const Text('I’ve confirmed my email')),
        TextButton(onPressed: _busy ? null : _resend, child: const Text('Send the link again')),
      ]);

  Widget _list() {
    final list = _restaurants;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Signed in as ${_repo.currentEmailUser?.email ?? ''}', style: TextStyle(color: AppColors.textSecondary)),
      const SizedBox(height: 12),
      const Text('My restaurants', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      if (list != null && list.isEmpty)
        Text('No restaurant is linked to this email yet. Register your restaurant with this email '
            '(More → Register your restaurant), or ask City Food Cart to add this email to your listing.'),
      for (final r in list ?? const <Restaurant>[]) _restaurantCard(r),
    ]);
  }

  Widget _restaurantCard(Restaurant r) {
    final approved = r.approvalStatus == Restaurant.statusApproved;
    final name = r.restaurantName ?? '';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(ownerStatusText(r), style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(
              onPressed: () async {
                final saved = await OwnerDetailsScreen.open(context, r.restaurantId);
                if (saved == true && mounted) _loadRestaurants();
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('Edit info'),
            ),
            OutlinedButton.icon(
              onPressed: () => MenuEditorScreen.open(context, r.restaurantId, name, owner: true),
              icon: const Icon(Icons.restaurant_menu, size: 18),
              label: const Text('Edit menu'),
            ),
            if (approved)
              OutlinedButton.icon(
                onPressed: () => showOwnerDealDialog(context, r),
                icon: const Icon(Icons.local_offer_outlined, size: 18),
                label: const Text('Post a deal'),
              ),
            if (approved)
              TextButton(
                onPressed: () => RestaurantDetailsScreen.open(context, r.restaurantId),
                child: const Text('View page'),
              ),
          ]),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _step != _Step.login;
    return Scaffold(
      appBar: GradientAppBar(
        title: const Text('Restaurant owner'),
        actions: [
          if (signedIn) TextButton(onPressed: _signOut, child: const Text('Log out', style: TextStyle(color: Colors.white))),
        ],
      ),
      body: !Backend.isConfigured
          ? const StateMessage(
              icon: Icons.cloud_off,
              title: 'Owner login isn’t available',
              body: 'This build isn’t connected to Firebase.')
          : RefreshIndicator(
              onRefresh: () => _step == _Step.list ? _loadRestaurants() : _checkVerified(false),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (_busy) const LinearProgressIndicator(),
                const SizedBox(height: 8),
                switch (_step) {
                  _Step.login => _login(),
                  _Step.verify => _verify(),
                  _Step.list => _list(),
                },
              ]),
            ),
    );
  }
}

/// "`city` · Live in the app / Waiting for approval / Not approved".
String ownerStatusText(Restaurant r) {
  final city = (r.cityName ?? '').isEmpty ? '' : '${r.cityName} · ';
  return city +
      switch (r.approvalStatus) {
        Restaurant.statusApproved => 'Live in the app',
        Restaurant.statusRejected => 'Not approved',
        _ => 'Waiting for approval',
      };
}

/// A friendly message for a failed owner sign-in or sign-up.
String ownerAuthError(Object e) {
  if (e is NotConfiguredException) return 'This build isn’t connected to Firebase.';
  if (e is FirebaseAuthException) {
    switch (e.code) {
      case 'email-already-in-use':
        return 'This email already has a login. Use Log in, or Forgot password.';
      case 'weak-password':
        return 'Password must be at least ${OwnerAccess.minPassword} characters';
      case 'invalid-email':
        return 'Enter a valid email address';
      case 'invalid-credential':
      case 'wrong-password':
      case 'user-not-found':
      case 'user-disabled':
        return 'Email or password is wrong. No login yet? Tap Create owner login.';
    }
    return 'Couldn’t sign in: ${e.message ?? e.code}';
  }
  return 'Couldn’t sign in: $e';
}

/// "Post a deal": a deal for City Food Cart to check and publish in News for the restaurant's
/// city (sent hidden, see isOwnerDeal in firestore.rules).
Future<void> showOwnerDealDialog(BuildContext context, Restaurant r) async {
  final sent = await showDialog<bool>(context: context, builder: (_) => _OwnerDealDialog(r));
  if (sent == true && context.mounted) {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deal sent'),
        content: const Text('Thanks! It will appear in News once City Food Cart approves it.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK'))],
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
      toast(context, 'Couldn’t send: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = _title.text.trim(), b = _body.text.trim();
    return AlertDialog(
      title: Text('Deal from ${widget.r.restaurantName ?? ''}'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('City Food Cart checks your deal, then shows it in News for your city and notifies customers there.',
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: NewsPost.maxTitle,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Deal title, e.g. 20% off all pizzas this weekend',
              border: const OutlineInputBorder(),
              errorText: _submitted && t.length < NewsPost.minTitle ? 'Add a short title' : null,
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
              labelText: 'Details: what, price, dates, conditions',
              border: const OutlineInputBorder(),
              errorText: _submitted && b.isEmpty ? 'Add the details' : null,
            ),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
        FilledButton(onPressed: _sending ? null : _send, child: Text(_sending ? 'Sending…' : 'Send')),
      ],
    );
  }
}
