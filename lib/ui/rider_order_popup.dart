import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../notifications/app_notifications.dart';
import '../repositories/backend.dart';
import '../repositories/order_requests.dart';
import '../repositories/registration_repository.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import 'app_sounds.dart';
import 'theme.dart';
import 'widgets.dart';

/// On a rider's phone: follows the orders restaurants picked them for, while the app is open, and
/// shows each one in a popup that stays until they answer (or the restaurant picks someone else).
class RiderOrders with WidgetsBindingObserver {
  RiderOrders._();

  static final instance = RiderOrders._();

  final _lists = <String, List<OrderRequest>>{};
  final _subs = <StreamSubscription<List<OrderRequest>>>[];

  /// The orders waiting for this rider's answer, oldest first.
  final waiting = ValueNotifier<List<OrderRequest>>(const []);

  String? _riderId;
  bool _started = false;
  bool _showing = false;

  /// Following stopped with an error (offline, or signed in as someone else): tried again on return.
  bool _broken = false;

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    MyRegistrations.instance.addListener(_sync);
    _sync();
  }

  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
    MyRegistrations.instance.removeListener(_sync);
    _unfollow();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (_broken) {
      _unfollow();
      _sync();
    }
    _showNext();
  }

  void _unfollow() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
    _lists.clear();
    _riderId = null;
    _broken = false;
    waiting.value = const [];
  }

  /// Follows the rider profile registered on this phone, if there is one.
  Future<void> _sync() async {
    final id = MyRegistrations.instance.riderId;
    if (id == _riderId) return;
    _unfollow();
    if (id == null || !Backend.isConfigured) return;
    _riderId = id;
    try {
      await Backend.withUser();
    } catch (e) {
      _broken = true;
      return;
    }
    if (!_started || _riderId != id || _subs.isNotEmpty) return;
    for (final status in const [OrderRequests.statusConfirmed, OrderRequests.statusReady]) {
      _subs.add(
        OrderRequests.watchRider(id, status).listen(
          (list) {
            _lists[status] = list;
            waiting.value = OrderRequests.forRider(OrderRequests.merge(_lists.values), id, DateTime.now());
            _showNext();
          },
          onError: (Object e) {
            debugPrint('Rider orders: $e');
            _broken = true;
          },
        ),
      );
    }
  }

  /// One popup at a time; the next order's follows when it closes.
  Future<void> _showNext() async {
    if (_showing) return;
    _showing = true;
    try {
      while (_started && waiting.value.isNotEmpty) {
        final context = AppNotifications.navigatorKey.currentContext;
        final id = _riderId;
        if (context == null || !context.mounted || id == null) return;
        await showRiderOrder(context, waiting, id);
        // Let the closing animation finish (and never spin if something closed it at once).
        await Future<void>.delayed(const Duration(milliseconds: 400));
      }
    } finally {
      _showing = false;
    }
  }
}

/// The popup for the first of the [waiting] orders. It can't be dismissed: it closes when the rider
/// answers, or when the order is no longer in [waiting].
Future<void> showRiderOrder(
  BuildContext context,
  ValueNotifier<List<OrderRequest>> waiting,
  String riderId, {
  Future<bool> Function(String id, String riderId, {required bool accept}) answer = OrderRequests.answerAsRider,
}) => showGeneralDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: Colors.black54,
  transitionDuration: const Duration(milliseconds: 420),
  pageBuilder: (_, _, _) =>
      _RiderOrderCard(order: waiting.value.first, waiting: waiting, riderId: riderId, answer: answer),
  transitionBuilder: (_, a, _, child) => FadeTransition(
    opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
    child: ScaleTransition(
      scale: Tween(
        begin: 0.85,
        end: 1.0,
      ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  ),
);

class _RiderOrderCard extends StatefulWidget {
  const _RiderOrderCard({required this.order, required this.waiting, required this.riderId, required this.answer});

  final OrderRequest order;
  final ValueNotifier<List<OrderRequest>> waiting;
  final String riderId;
  final Future<bool> Function(String id, String riderId, {required bool accept}) answer;

  @override
  State<_RiderOrderCard> createState() => _RiderOrderCardState();
}

class _RiderOrderCardState extends State<_RiderOrderCard> {
  /// Rings again until answered, but not for ever.
  static const _ringEvery = Duration(seconds: 20);
  static const _maxRings = 6;
  static const _goneAfter = Duration(milliseconds: 1500);

  late OrderRequest _order = widget.order;
  Timer? _ring;
  Timer? _gone;
  bool _busy = false;
  bool _closed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.waiting.addListener(_changed);
    AppSounds.riderOrder(_order.restaurantName);
    _ring = Timer.periodic(_ringEvery, (t) {
      if (t.tick >= _maxRings) t.cancel();
      if (!_busy) AppSounds.riderOrder(_order.restaurantName);
    });
  }

  @override
  void dispose() {
    _ring?.cancel();
    _gone?.cancel();
    widget.waiting.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (!mounted || _busy) return;
    _gone?.cancel();
    for (final o in widget.waiting.value) {
      if (o.id == _order.id) {
        setState(() => _order = o);
        return;
      }
    }
    // An order marked ready leaves one list just before it joins the other: look again shortly.
    _gone = Timer(_goneAfter, () {
      if (!mounted || _busy || _isWaiting) return;
      _close(tr('This order isn’t waiting for you anymore.'));
    });
  }

  bool get _isWaiting => widget.waiting.value.any((o) => o.id == _order.id);

  void _close(String text) {
    if (_closed) return;
    _closed = true;
    final navigator = Navigator.of(context);
    toast(navigator.context, text);
    final route = ModalRoute.of(context);
    if (route == null || route.isCurrent) {
      navigator.pop();
    } else {
      // Another popup is on top of it.
      navigator.removeRoute(route);
    }
  }

  Future<void> _answer(bool accept) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final mine = await widget.answer(_order.id, widget.riderId, accept: accept);
      if (!mounted) return;
      // The followed list may still hold the unanswered copy for a moment.
      widget.waiting.value = [
        for (final o in widget.waiting.value)
          if (o.id != _order.id) o,
      ];
      if (mine) AppSounds.success();
      _close(
        !mine
            ? tr('This order isn’t waiting for you anymore.')
            : accept
            ? tr('✅ Accepted. The restaurant and customer can see you’re coming.')
            : tr('The restaurant knows you can’t take it.'),
      );
    } catch (e) {
      debugPrint('Rider answer: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = tr('Couldn’t send your answer. Check your internet and try again.');
      });
      _changed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = _order;
    final address = (o.deliveryAddress ?? '').trim();
    final soft = TextStyle(fontSize: 14, height: 1.35, color: AppColors.textSecondary);
    return PopScope(
      canPop: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
                    decoration: BoxDecoration(gradient: AppGradients.rider),
                    child: Column(
                      children: [
                        const Icon(Icons.delivery_dining, size: 56, color: Colors.white),
                        const SizedBox(height: 6),
                        Text(
                          tr('🛵 New delivery for you!'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          trf('Order {code} from {restaurant}', {
                            'code': o.pickupCode ?? '',
                            'restaurant': o.restaurantName,
                          }),
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 4),
                        Text(o.isReady ? tr('✅ Ready to collect now') : tr('⏳ Being prepared'), style: soft),
                        const SizedBox(height: 12),
                        if ((o.customerName ?? '').isNotEmpty) Text('👤 ${o.customerName}'),
                        if (address.isNotEmpty)
                          Row(
                            children: [
                              Expanded(child: Text('📍 $address')),
                              TextButton(
                                onPressed: () => Contact.openAddress(context, address),
                                child: OneLineText(tr('Map')),
                              ),
                            ],
                          )
                        else
                          Text(tr('📍 No address given. Ask the restaurant or call the customer.')),
                        if ((o.note ?? '').isNotEmpty) Text('📝 ${o.note}'),
                        const SizedBox(height: 10),
                        Text(o.lines.join('\n'), style: const TextStyle(height: 1.4)),
                        const SizedBox(height: 4),
                        Text(
                          trf('Total: {amount}', {'amount': Formatters.pkr(o.total)}),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        Text(tr('The restaurant and the customer see your answer.'), style: soft),
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                          ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: gradientButtonStyle(AppGradients.rider),
                          onPressed: _busy ? null : () => _answer(true),
                          icon: const Icon(Icons.check_circle_outline),
                          label: OneLineText(_busy ? tr('Sending…') : tr('I’m available')),
                        ),
                        const SizedBox(height: 6),
                        OutlinedButton(
                          onPressed: _busy ? null : () => _answer(false),
                          child: OneLineText(tr('Can’t take it')),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
