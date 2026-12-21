import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/news_post.dart';
import '../notifications/app_notifications.dart';
import '../repositories/backend.dart';
import '../repositories/news_repository.dart';
import '../repositories/owner_mode.dart';
import '../repositories/owner_repository.dart';
import 'menu_editor_screen.dart';
import 'owner_dashboard.dart';
import 'owner_details_screen.dart';
import 'restaurant_details_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner login, then the owner's own restaurant app. Owners sign in (or create a login)
/// with the email given when the restaurant was registered or set by the administrator, and
/// confirm that email once. From then on the app opens here instead of the customer screens
/// (until they log out): their restaurant's orders, today's numbers, "Taking orders", riders,
/// menu, details and deals.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key, this.root = false});

  /// The app's first screen (owner mode): no back arrow; logging out goes to the customer app.
  final bool root;

  static bool _rootShown = false;

  static Future<void> open(BuildContext context) => _rootShown
      ? Future.value() // Owner mode: already here.
      : Navigator.push(context, MaterialPageRoute(builder: (_) => const OwnerScreen()));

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
  Restaurant? _selected;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.root) {
      OwnerScreen._rootShown = true;
      // Notifications can open now (a new order is shown right here).
      AppNotifications.instance.attachShell(_noop);
    }
    if (_repo.currentEmailUser != null) WidgetsBinding.instance.addPostFrameCallback((_) => _checkVerified(false));
  }

  static void _noop() {}

  @override
  void dispose() {
    if (widget.root) {
      OwnerScreen._rootShown = false;
      AppNotifications.instance.detachShell(_noop);
    }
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
    if (!OwnerAccess.isValidEmail(e)) return setState(() => _error = tr('Enter a valid email address'));
    if (!OwnerAccess.isValidPassword(p)) {
      return setState(() => _error = trf('Password must be at least {n} characters', {'n': OwnerAccess.minPassword}));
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
    if (!OwnerAccess.isValidEmail(e)) return setState(() => _error = tr('Enter a valid email address'));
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
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Log out?')),
        content: Text(tr('The app goes back to the customer screens. Log in again to see your orders.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Log out'))),
        ],
      ),
    );
    if (yes != true) return;
    await _repo.signOut();
    await OwnerMode.set(false);
    if (!mounted) return;
    _openCustomerApp();
  }

  /// Back to the customer screens (the tabs), as the only screen.
  void _openCustomerApp() =>
      Navigator.of(context)
          .pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const MainShell()), (_) => false);

  Future<void> _loadRestaurants() async {
    setState(() => _busy = true);
    try {
      final list = await _repo.myRestaurants();
      if (!mounted) return;
      // Owner mode: from now on the app opens to the owner's restaurant.
      await OwnerMode.set(list.isNotEmpty);
      if (!mounted) return;
      if (list.isNotEmpty && !widget.root) {
        // Signed in from the customer app: this becomes the app's first screen.
        Navigator.of(context)
            .pushAndRemoveUntil(MaterialPageRoute<void>(builder: (_) => const OwnerScreen(root: true)), (_) => false);
        return;
      }
      final want = _selected?.restaurantId ?? await OwnerMode.selected();
      if (!mounted) return;
      setState(() {
        _restaurants = list;
        _selected = list.isEmpty ? null : list.firstWhere((r) => r.restaurantId == want, orElse: () => list.first);
        _busy = false;
      });
    } catch (e) {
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
      TextField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        autocorrect: false,
        autofillHints: const [AutofillHints.email],
        decoration: InputDecoration(labelText: tr('Email'), border: const OutlineInputBorder()),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _password,
        obscureText: true,
        autofillHints: const [AutofillHints.password],
        decoration: InputDecoration(labelText: tr('Password'), border: const OutlineInputBorder()),
        onSubmitted: (_) => _submit(false),
      ),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
        ),
      const SizedBox(height: 16),
      FilledButton(onPressed: _busy ? null : () => _submit(false), child: Text(tr('Log in'))),
      const SizedBox(height: 8),
      OutlinedButton(onPressed: _busy ? null : () => _submit(true), child: Text(tr('Create owner login'))),
      TextButton(onPressed: _busy ? null : _forgot, child: Text(tr('Forgot password?'))),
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
      FilledButton(onPressed: _busy ? null : () => _checkVerified(true), child: Text(tr('I’ve confirmed my email'))),
      TextButton(onPressed: _busy ? null : _resend, child: Text(tr('Resend link'))),
    ],
  );

  Widget _list() {
    final list = _restaurants;
    final selected = _selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          trf('Signed in as {email}', {'email': _repo.currentEmailUser?.email ?? ''}),
          style: TextStyle(color: AppColors.textSecondary),
        ),
        // Owners with more than one restaurant pick one.
        if (list != null && list.length > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final r in list)
                  ChoiceChip(
                    label: Text(r.restaurantName ?? ''),
                    selected: r.restaurantId == selected?.restaurantId,
                    onSelected: (_) {
                      setState(() => _selected = r);
                      OwnerMode.setSelected(r.restaurantId);
                    },
                  ),
              ],
            ),
          ),
        // The restaurant's orders, today, taking orders (approved restaurants only).
        if (selected != null && selected.approvalStatus == Restaurant.statusApproved)
          OwnerDashboard(key: ValueKey(selected.restaurantId), restaurant: selected),
        if (list != null && list.isEmpty) ...[
          const SizedBox(height: 12),
          Text(
            tr(
              'No restaurant is linked to this email yet. Register your restaurant with this email '
              '(More → Register your restaurant), or ask City Food Cart to add this email to your listing.',
            ),
          ),
          if (widget.root) ...[
            const SizedBox(height: 12),
            FilledButton(onPressed: _openCustomerApp, child: Text(tr('Open City Food Cart'))),
          ],
        ],
        if (selected != null) ...[
          const SizedBox(height: 20),
          Text(tr('Your restaurant'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          _restaurantCard(selected),
        ],
      ],
    );
  }

  Widget _restaurantCard(Restaurant r) {
    final approved = r.approvalStatus == Restaurant.statusApproved;
    final name = r.restaurantName ?? '';
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(ownerStatusText(r), style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                OutlinedButton.icon(
                  onPressed: () async {
                    final saved = await OwnerDetailsScreen.open(context, r.restaurantId);
                    if (saved == true && mounted) _loadRestaurants();
                  },
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: Text(tr('Edit info')),
                ),
                OutlinedButton.icon(
                  onPressed: () => MenuEditorScreen.open(context, r.restaurantId, name, owner: true),
                  icon: const Icon(Icons.restaurant_menu, size: 18),
                  label: Text(tr('Edit menu')),
                ),
                if (approved)
                  OutlinedButton.icon(
                    onPressed: () => showOwnerDealDialog(context, r),
                    icon: const Icon(Icons.local_offer_outlined, size: 18),
                    label: Text(tr('Post a deal')),
                  ),
                if (approved)
                  TextButton(
                    onPressed: () => RestaurantDetailsScreen.open(context, r.restaurantId),
                    child: Text(tr('View page')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signedIn = _step != _Step.login;
    final name = _step == _Step.list ? _selected?.restaurantName : null;
    return Scaffold(
      appBar: GradientAppBar(
        automaticallyImplyLeading: !widget.root,
        title: Text((name ?? '').isEmpty ? tr('Restaurant owner') : name!),
        actions: [
          if (signedIn)
            TextButton(
              onPressed: _signOut,
              child: Text(tr('Log out'), style: const TextStyle(color: Colors.white)),
            ),
        ],
      ),
      body: !Backend.isConfigured
          ? StateMessage(
              icon: Icons.cloud_off,
              title: tr('Owner login isn’t available'),
              body: tr('This build isn’t connected to Firebase.'),
            )
          : RefreshIndicator(
              onRefresh: () => _step == _Step.list ? _loadRestaurants() : _checkVerified(false),
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_busy) const LinearProgressIndicator(),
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
  if (e is FirebaseAuthException) {
    switch (e.code) {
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
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('OK')))],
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
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context, false), child: Text(tr('Cancel'))),
        FilledButton(onPressed: _sending ? null : _send, child: Text(_sending ? tr('Sending…') : tr('Send'))),
      ],
    );
  }
}
