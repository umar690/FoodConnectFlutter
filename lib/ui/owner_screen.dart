import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/news_post.dart';
import '../notifications/order_alerts.dart';
import '../repositories/backend.dart';
import '../repositories/news_repository.dart';
import '../repositories/order_requests.dart';
import '../repositories/owner_repository.dart';
import '../utils/formatters.dart';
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          trf('Signed in as {email}', {'email': _repo.currentEmailUser?.email ?? ''}),
          style: TextStyle(color: AppColors.textSecondary),
        ),
        // Customers' WhatsApp orders to confirm here (live while open).
        if (list != null && list.any((r) => r.approvalStatus == Restaurant.statusApproved))
          OwnerNewOrders(
            restaurantIds: [
              for (final r in list)
                if (r.approvalStatus == Restaurant.statusApproved) r.restaurantId,
            ],
          ),
        const SizedBox(height: 12),
        Text(tr('My restaurants'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (list != null && list.isEmpty)
          Text(
            tr(
              'No restaurant is linked to this email yet. Register your restaurant with this email '
              '(More → Register your restaurant), or ask City Food Cart to add this email to your listing.',
            ),
          ),
        for (final r in list ?? const <Restaurant>[]) _restaurantCard(r),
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
    return Scaffold(
      appBar: GradientAppBar(
        title: Text(tr('Restaurant owner')),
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

/// The owner's "New orders": customers' WhatsApp orders from the app that wait for an answer,
/// followed live while the screen is open (a new one arrives with a sound and a buzz). Confirm asks
/// when it will be ready; the customer's order card shows the answer at once.
class OwnerNewOrders extends StatefulWidget {
  const OwnerNewOrders({super.key, required this.restaurantIds});

  final List<String> restaurantIds;

  @override
  State<OwnerNewOrders> createState() => _OwnerNewOrdersState();
}

class _OwnerNewOrdersState extends State<OwnerNewOrders> {
  final _subs = <StreamSubscription<List<OrderRequest>>>[];
  final _waiting = <String, List<OrderRequest>>{};
  final _shown = <String>{};
  bool _shownOnce = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _follow();
    // Keeps "5 min ago" current and drops orders older than a day.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(OwnerNewOrders old) {
    super.didUpdateWidget(old);
    if (old.restaurantIds.join(',') != widget.restaurantIds.join(',')) _follow();
  }

  @override
  void dispose() {
    _tick?.cancel();
    for (final s in _subs) {
      s.cancel();
    }
    super.dispose();
  }

  void _follow() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _waiting.clear();
    for (final id in widget.restaurantIds) {
      _subs.add(
        OrderRequests.watchWaiting(id).listen(
          (list) {
            if (!mounted) return;
            setState(() => _waiting[id] = list);
            _announceNew();
          },
          // Rules not published yet, or offline: the section stays empty.
          onError: (Object e) => debugPrint('New orders: $e'),
        ),
      );
    }
  }

  List<OrderRequest> get _orders => OrderRequests.recentNewestFirst(_waiting.values.expand((l) => l), DateTime.now());

  void _announceNew() {
    final orders = _orders;
    var fresh = false;
    for (final o in orders) {
      if (_shown.add(o.id) && _shownOnce) fresh = true;
    }
    _shownOnce = true;
    if (fresh) {
      SystemSound.play(SystemSoundType.alert);
      HapticFeedback.heavyImpact();
    }
    // Seen here: the background check won't announce these again.
    OrderAlerts.markSeen(orders);
  }

  String _ago(DateTime? at) {
    if (at == null) return tr('Just now');
    final m = DateTime.now().difference(at).inMinutes;
    if (m < 1) return tr('Just now');
    if (m < 60) return trf('{n} min ago', {'n': m});
    return MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(TimeOfDay.fromDateTime(at), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
  }

  Future<void> _confirm(OrderRequest o) async {
    var picked = 30;
    final minutes = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setInner) => AlertDialog(
          title: Text(trf('Confirm order {code}', {'code': o.pickupCode ?? ''})),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('When will it be ready?')),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in OrderRequests.readyChoices)
                    ChoiceChip(
                      label: Text(trf('{n} min', {'n': m})),
                      selected: picked == m,
                      onSelected: (_) => setInner(() => picked = m),
                    ),
                ],
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, picked), child: Text(tr('Confirm'))),
          ],
        ),
      ),
    );
    if (minutes == null || !mounted) return;
    await _respond(o, confirm: true, minutes: minutes);
  }

  Future<void> _decline(OrderRequest o) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('Can’t take order {code}?', {'code': o.pickupCode ?? ''})),
        content: Text(tr('The customer will see that you can’t take this order, so they can order somewhere else.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(tr('Can’t take it'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await _respond(o, confirm: false);
  }

  Future<void> _respond(OrderRequest o, {required bool confirm, int minutes = 0}) async {
    try {
      await OrderRequests.respond(o.id, confirm: confirm, readyInMinutes: minutes);
      if (mounted) {
        toast(
          context,
          confirm ? tr('Confirmed. The customer can see it now.') : tr('Done. The customer can see your answer.'),
        );
      }
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  Widget _card(OrderRequest o) => Card(
    margin: const EdgeInsets.symmetric(vertical: 6),
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: BorderSide(color: AppColors.primary, width: 1.5),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            trf('Order {code} · {restaurant}', {'code': o.pickupCode ?? '', 'restaurant': o.restaurantName}),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 2),
          Text(
            '${trn(o.itemCount, '1 item', '{n} items')} · ${Formatters.pkr(o.total)} · ${_ago(o.createdAt)}',
            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 10),
          Text(o.lines.join('\n'), style: const TextStyle(height: 1.35)),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(onPressed: () => _decline(o), child: Text(tr('Can’t take it'))),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(onPressed: () => _confirm(o), child: Text(tr('Confirm'))),
              ),
            ],
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final orders = _orders;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        Text(tr('New orders'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
          child: Text(
            tr(
              '💡 Orders customers send you on WhatsApp from the app show here. Match the order number with the '
              'WhatsApp message, tap Confirm and pick when it’ll be ready. The customer sees your answer at once. '
              'Keep this screen open at busy times: new orders appear with a sound.',
            ),
            style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
          ),
        ),
        if (orders.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(tr('No new orders right now.'), style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (final o in orders) _card(o),
      ],
    );
  }
}
