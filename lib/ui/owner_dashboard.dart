import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../notifications/order_alerts.dart';
import '../notifications/owner_push.dart';
import '../repositories/backend.dart';
import '../repositories/customer_reports.dart';
import '../repositories/data_repository.dart';
import '../repositories/order_requests.dart';
import '../repositories/owner_repository.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/order_time.dart';
import '../utils/payment.dart';
import '../utils/receipt.dart';
import '../utils/rider_message.dart';
import 'app_sounds.dart';
import 'delivery_code.dart';
import 'holiday_card.dart';
import 'order_problem.dart';
import 'receipt_screen.dart';
import 'rider_dialogs.dart';
import 'sales_screen.dart';
import 'tap_guide.dart';
import 'theme.dart';
import 'widgets.dart';

/// The owner's restaurant at a glance: "Taking orders" on/off, today's numbers, and the orders
/// (new, preparing, done) with the customer's details, rider picking and the next step. Followed
/// live while open; a new order arrives with a sound and a buzz.
class OwnerDashboard extends StatefulWidget {
  const OwnerDashboard({super.key, required this.restaurant, this.onWaiting});

  final Restaurant restaurant;

  /// How many new orders wait for an answer (the Orders tab badge).
  final ValueChanged<int>? onWaiting;

  @override
  State<OwnerDashboard> createState() => _OwnerDashboardState();
}

class _OwnerDashboardState extends State<OwnerDashboard> {
  final _subs = <StreamSubscription<List<OrderRequest>>>[];

  /// The restaurant's orders: those waiting for an answer, and each of the last 7 days.
  final _lists = <String, List<OrderRequest>>{};
  final _shown = <String>{};

  /// Order id to the rider asked and not answered yet, to hear the answer once.
  final _askedRiders = <String, String?>{};

  /// Orders with a rider: whether the food was picked up when last seen.
  final _onTheWay = <String, bool>{};

  /// Orders whose problem was shown already.
  final _problems = <String>{};

  /// Orders customers didn't take, as this restaurant reported them.
  List<CustomerReport> _reports = const [];

  /// Orders for later whose "start now" was given already.
  final _due = <String>{};
  OrderTab _tab = OrderTab.newOrders;
  late bool _taking = widget.restaurant.acceptingOrders;
  bool _savingSwitch = false;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _follow();
    _loadReports();
    // Keeps "5 min ago" current and moves day-old new orders to Done.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (!mounted) return;
      setState(() {});
      _announceDue();
    });
  }

  @override
  void didUpdateWidget(OwnerDashboard old) {
    super.didUpdateWidget(old);
    if (old.restaurant.restaurantId != widget.restaurant.restaurantId) {
      _taking = widget.restaurant.acceptingOrders;
      _reports = const [];
      _follow();
      _loadReports();
    }
  }

  @override
  void dispose() {
    _tick?.cancel();
    _stop();
    super.dispose();
  }

  Future<void> _loadReports() async {
    if (!Backend.isConfigured) return;
    final id = widget.restaurant.restaurantId;
    try {
      final list = await CustomerReports.ofRestaurant(id);
      if (mounted && id == widget.restaurant.restaurantId) setState(() => _reports = list);
    } catch (e) {
      // Offline, or the rules aren't published yet: only the hint is missing.
      debugPrint('Customer reports: $e');
    }
  }

  void _stop() {
    for (final s in _subs) {
      s.cancel();
    }
    _subs.clear();
  }

  void _follow() {
    _stop();
    _lists.clear();
    final id = widget.restaurant.restaurantId;
    void into(String key, Stream<List<OrderRequest>> stream) {
      _subs.add(
        stream.listen(
          (list) {
            if (!mounted) return;
            setState(() => _lists[key] = list);
            _announceNew();
            _announceRiders();
            _announceProblems();
            _announceDue();
          },
          // Offline, or the rules aren't published yet: what loaded stays.
          onError: (Object e) => debugPrint('Owner orders: $e'),
        ),
      );
    }

    into('waiting', OrderRequests.watchWaiting(id));
    for (final day in OrderRequests.lastDays(DateTime.now(), OrderRequests.historyDays)) {
      into(day, OrderRequests.watchDay(id, day));
    }
  }

  List<OrderRequest> get _all => OrderRequests.merge(_lists.values);

  void _announceNew() {
    final now = DateTime.now();
    final waiting = OrderRequests.inTab(_all, OrderTab.newOrders, now);
    widget.onWaiting?.call(waiting.length);
    var fresh = 0;
    for (final o in waiting) {
      final justNow = o.createdAt == null || now.difference(o.createdAt!) < const Duration(minutes: 2);
      if (_shown.add(o.id) && justNow) fresh++;
    }
    if (fresh > 0) AppSounds.newOrder(fresh);
    // Seen here: the background check won't announce these again.
    OrderAlerts.markSeen(waiting);
  }

  /// A picked rider just answered: a sound and what they said.
  void _announceRiders() {
    for (final o in _all) {
      if (!OrderRequests.canAssignRider(o.status) || !o.hasRider) continue;
      if (o.riderPickedUp) {
        if (_onTheWay[o.id] == false) {
          AppSounds.orderStep(
            trf('🛍️ {rider} picked up order {code}', {'rider': o.riderName ?? '', 'code': o.pickupCode ?? ''}),
            tr('It’s on the way to the customer.'),
          );
        }
        _onTheWay[o.id] = true;
        continue;
      }
      _onTheWay[o.id] = false;
      final answered = o.riderAccepted || o.riderDeclined;
      final waited = _askedRiders[o.id] == o.riderId;
      if (!answered) {
        _askedRiders[o.id] = o.riderId;
      } else if (waited) {
        _askedRiders.remove(o.id);
        final values = {'rider': o.riderName ?? '', 'code': o.pickupCode ?? ''};
        AppSounds.orderStep(
          o.riderAccepted
              ? trf('✅ {rider} accepted order {code}', values)
              : trf('❌ {rider} can’t take order {code}', values),
          o.riderAccepted ? tr('They’re coming to collect it.') : tr('Open Orders and pick another rider.'),
        );
      }
    }
  }

  /// An order made for later: time to start cooking it.
  void _announceDue() {
    final now = DateTime.now();
    for (final o in _all) {
      final t = o.scheduledFor;
      if (!o.isConfirmed || t == null || !OrderTime.isDue(t, now) || !_due.add(o.id)) continue;
      AppSounds.orderStep(
        trf('⏰ Start order {code} now', {'code': o.pickupCode ?? ''}),
        trf('The customer wants it at {time}.', {'time': OrderTime.label(t, now)}),
      );
    }
  }

  /// A customer just reported a problem: a sound and what it is.
  void _announceProblems() {
    final now = DateTime.now();
    for (final o in _all) {
      if (!o.hasOpenProblem || !_problems.add(o.id)) continue;
      final at = o.problemAt;
      if (at == null || now.difference(at) >= const Duration(minutes: 2)) continue;
      AppSounds.orderStep(
        trf('🚩 Problem with order {code}', {'code': o.pickupCode ?? ''}),
        OrderRequests.problemLabel(o.problem),
      );
    }
  }

  Future<void> _solve(OrderRequest o) async {
    final ok = await _ask(
      trf('Order {code}', {'code': o.pickupCode ?? ''}),
      tr('Did you call the customer and sort it out? They will see that it is solved.'),
      tr('Mark as solved'),
    );
    if (ok == true) await _save(() => OrderRequests.solveProblem(o.id), tr('Marked as solved'));
  }

  // ---- Taking orders ----

  Future<void> _setTaking(bool taking) async {
    final before = _taking;
    setState(() {
      _taking = taking;
      _savingSwitch = true;
    });
    try {
      await OwnerRepository.instance.setAcceptingOrders(widget.restaurant.restaurantId, taking);
      widget.restaurant.acceptingOrders = taking;
      if (mounted) {
        toast(
          context,
          taking
              ? tr('You’re taking orders again.')
              : tr('Paused. Customers can’t send orders until you turn it back on.'),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _taking = before);
        toast(context, trf('Couldn’t save: {error}', {'error': e}));
      }
    } finally {
      if (mounted) setState(() => _savingSwitch = false);
    }
  }

  // ---- Order actions ----

  Future<void> _confirm(OrderRequest o) async {
    final later = o.scheduledFor;
    if (later != null && later.isAfter(DateTime.now())) {
      final yes = await _ask(
        trf('Confirm order {code}', {'code': o.pickupCode ?? ''}),
        trf('The customer wants it at {time}. Confirm only if you can make it for then.', {
          'time': OrderTime.label(later, DateTime.now()),
        }),
        tr('Confirm'),
      );
      if (yes != true || !mounted) return;
      await _save(
        () => OrderRequests.respond(
          o.id,
          confirm: true,
          readyInMinutes: OrderTime.minutesUntil(later, DateTime.now()),
        ),
        tr('Confirmed. The customer can see it now.'),
      );
      if (mounted) setState(() => _tab = OrderTab.active);
      return;
    }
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
            TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, picked), child: OneLineText(tr('Confirm'))),
          ],
        ),
      ),
    );
    if (minutes == null || !mounted) return;
    await _save(
      () => OrderRequests.respond(o.id, confirm: true, readyInMinutes: minutes),
      tr('Confirmed. The customer can see it now.'),
    );
    if (mounted) setState(() => _tab = OrderTab.active);
  }

  Future<void> _decline(OrderRequest o) async {
    final reason = await showDeclineDialog(context, o);
    if (reason == null || !mounted) return;
    await _save(
      () => OrderRequests.respond(o.id, confirm: false, reason: reason),
      tr('Done. The customer can see your answer.'),
    );
  }

  /// Ready, then delivered (delivered asks first: it ends the order). Ready also tells the rider:
  /// their WhatsApp chat opens with the order written, after picking one if there's none yet.
  Future<void> _moveOn(OrderRequest o, String status) async {
    String? code;
    if (status == OrderRequests.statusDelivered) {
      final typed = await showDeliveredDialog(context, order: o.pickupCode ?? '', askCode: o.needsCode);
      if (typed == null || !mounted) return;
      code = typed.isEmpty ? null : typed;
    }
    final ready = status == OrderRequests.statusReady;
    final tellRider = ready && o.hasRider && (o.riderPhone ?? '').isNotEmpty;
    // No address: the customer collects it, so no rider is needed.
    final needsRider = ready && !o.hasRider && o.isDelivery;
    final saved = await _save(
      () => status == OrderRequests.statusDelivered
          ? OrderRequests.deliver(o, widget.restaurant, code: code)
          : OrderRequests.setStatus(o.id, status),
      !ready
          ? tr('Delivered. It’s in Done now.')
          : tellRider
          ? tr('Marked ready. Tap send in WhatsApp to tell the rider.')
          : needsRider
          ? tr('Marked ready. Now pick the rider.')
          : tr('Marked ready. The customer can see it.'),
    );
    if (!saved || !mounted) return;
    if (tellRider) await _tellRider(o, ready: true);
    if (needsRider) await _pickRider(o, ready: true);
  }

  /// The customer didn't take the food: ends the order and tells the administrator.
  Future<void> _notTaken(OrderRequest o) async {
    final reason = await showNotTakenDialog(context, o);
    if (reason == null || !mounted) return;
    final saved = await _save(
      () => OrderRequests.notTaken(o, reason),
      tr('Saved. City Food Cart can see it and may block this customer.'),
    );
    if (saved) await _loadReports();
  }

  /// Opens the rider's WhatsApp chat with the order written; the owner taps send.
  Future<void> _tellRider(OrderRequest o, {required bool ready, DeliveryRider? rider}) async {
    final number = rider != null
        ? RiderRepository.whatsAppOf(rider)
        : await RiderRepository.instance.whatsAppNumber(o.riderId, fallback: o.riderPhone);
    if (!mounted) return;
    final readyAt = o.readyAt;
    final message = RiderMessage.build(
      o,
      widget.restaurant,
      ready: ready,
      readyBy: readyAt == null ? null : _time(readyAt),
    );
    await Contact.whatsApp(context, number, message);
  }

  /// Riders taking orders in the restaurant's city; the one picked is shown to the customer and
  /// gets the order on WhatsApp.
  Future<void> _pickRider(OrderRequest o, {required bool ready}) async {
    final r = widget.restaurant;
    List<DeliveryRider> riders;
    try {
      riders = await RiderRepository.instance.publicRiders(r.cityId);
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t load riders: {error}', {'error': e}));
      return;
    }
    if (!mounted) return;
    if (riders.isEmpty) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('No riders available')),
          content: Text(
            trf(
              'No verified riders are taking orders in {city} right now. Deliver it yourself, or try again in a few '
              'minutes.',
              {'city': r.cityName ?? ''},
            ),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
        ),
      );
      return;
    }
    final rider = await showDialog<DeliveryRider>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(trf('Rider for order {code}', {'code': o.pickupCode ?? ''})),
        children: [
          for (final d in riders)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, d),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(d.riderName ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                        Text(
                          [
                            if ((d.vehicleType ?? '').isNotEmpty) d.vehicleType!,
                            if ((d.vehicleNumber ?? '').isNotEmpty) d.vehicleNumber!,
                            if ((d.phoneNumber ?? '').isNotEmpty) d.phoneNumber!,
                          ].join(' · '),
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      ],
                    ),
                  ),
                  if (d.riderId == o.riderId) Icon(Icons.check_circle, color: AppColors.primary),
                ],
              ),
            ),
        ],
      ),
    );
    if (rider == null || !mounted) return;
    try {
      await OrderRequests.assignRider(o.id, rider);
      unawaited(AlertServer.ping(o.id));
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t save: {error}', {'error': e}));
      return;
    }
    if (!mounted) return;
    // Behind WhatsApp, for when the owner comes back.
    final back = showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('{rider} is your rider', {'rider': rider.riderName ?? ''})),
        content: Text(
          trf(
            'WhatsApp opens with order {code}, the map links and the dishes written for the rider. Tap send there. '
            'Give the food only to this rider.',
            {'code': o.pickupCode ?? ''},
          ),
        ),
        actions: [
          TextButton(onPressed: () => Contact.dial(ctx, rider.phoneNumber), child: OneLineText(tr('Call'))),
          TextButton(
            onPressed: () => _tellRider(o, ready: ready, rider: rider),
            child: OneLineText(tr('Send again')),
          ),
          FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK'))),
        ],
      ),
    );
    await _tellRider(o, ready: ready, rider: rider);
    await back;
  }

  Future<bool?> _ask(String title, String body, String yes) => showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
        FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(yes)),
      ],
    ),
  );

  /// Whether it was saved.
  Future<bool> _save(Future<void> Function() action, String done) async {
    try {
      await action();
      if (mounted) toast(context, done);
      return true;
    } on WrongCodeException {
      if (mounted) toast(context, tr('That isn’t the customer’s code. Ask them again, or leave it empty.'));
      return false;
    } on OrderGoneException {
      if (mounted) toast(context, tr('This order isn’t there any more. The customer may have cancelled it.'));
      return false;
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t save: {error}', {'error': e}));
      return false;
    }
  }

  // ---- UI ----

  String _time(DateTime t) => MaterialLocalizations.of(context)
      .formatTimeOfDay(TimeOfDay.fromDateTime(t), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));

  String _ago(DateTime? at, DateTime now) {
    if (at == null) return tr('Just now');
    final m = now.difference(at).inMinutes;
    if (m < 1) return tr('Just now');
    if (m < 60) return trf('{n} min ago', {'n': m});
    if (OrderRequests.dayKey(at) == OrderRequests.dayKey(now)) return _time(at);
    return '${MaterialLocalizations.of(context).formatShortMonthDay(at)}, ${_time(at)}';
  }

  Widget _openCard() {
    final green = RiderColors.onlineText(context);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: _taking ? green : AppColors.textSecondary, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _taking ? tr('🟢 Taking orders') : tr('🔴 Not taking orders'),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _taking
                        ? tr('Customers can send you orders now. Turn off when you close or get too busy.')
                        : tr('Customers see you’re not taking orders and can’t send any. Turn on when you’re ready.'),
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
            Switch(value: _taking, onChanged: _savingSwitch ? null : _setTaking),
          ],
        ),
      ),
    );
  }

  Widget _stats(OrderSummary s) {
    Widget stat(String value, String label, {Color? color}) => Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color ?? AppColors.textPrimary),
            ),
          ),
          Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
      child: Row(
        children: [
          stat('${s.orders}', tr('Orders')),
          stat(Formatters.pkr(s.sales), tr('Sales'), color: AppColors.primary),
          stat('${s.waiting}', tr('Waiting')),
        ],
      ),
    );
  }

  Widget _badge(OrderRequest o, DateTime now) {
    final green = RiderColors.onlineText(context);
    final (String text, Color bg, Color fg) = switch (o.status) {
      OrderRequests.statusSent when OrderRequests.isRecent(o.createdAt, now) => (
        tr('New'),
        AppColors.primaryContainer,
        AppColors.primaryDark,
      ),
      OrderRequests.statusSent => (tr('No answer'), AppColors.surfaceVariant, AppColors.textSecondary),
      OrderRequests.statusConfirmed => (tr('Preparing'), AppColors.primaryContainer, AppColors.primaryDark),
      OrderRequests.statusReady => (tr('Ready'), RiderColors.onlineContainer(context), green),
      OrderRequests.statusDelivered => (tr('Delivered'), RiderColors.onlineContainer(context), green),
      OrderRequests.statusCancelled => (tr('Cancelled'), AppColors.surfaceVariant, AppColors.textSecondary),
      OrderRequests.statusNotTaken => (tr('Not taken'), AppColors.surfaceVariant, AppColors.danger),
      _ => (tr('Declined'), AppColors.surfaceVariant, AppColors.textSecondary),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: fg),
      ),
    );
  }

  Widget _orderCard(OrderRequest o, DateTime now) {
    final isNew = OrderRequests.tabOf(o, now) == OrderTab.newOrders;
    final active = OrderRequests.canAssignRider(o.status);
    final next = OrderRequests.nextStatus(o.status);
    final readyAt = o.readyAt;
    final hasPhone = (o.customerPhone ?? '').isNotEmpty;
    final before = isNew || active ? CustomerReports.about(o, _reports) : 0;
    Widget line(String text, {bool bold = false, Color? color}) => Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: bold ? 15 : 14,
          height: 1.3,
          fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          color: color ?? AppColors.textPrimary,
        ),
      ),
    );
    return Card(
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: isNew ? AppColors.primary : AppColors.outline, width: isNew ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    trf('Order {code}', {'code': o.pickupCode ?? ''}),
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                _badge(o, now),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              [
                trn(o.itemCount, '1 item', '{n} items'),
                Formatters.pkr(o.toPay),
                _ago(o.createdAt, now),
                if (readyAt != null && o.scheduledFor == null) trf('ready by {time}', {'time': _time(readyAt)}),
              ].join(' · '),
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            if (o.scheduledFor != null && !OrderRequests.isFinished(o.status))
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  '🕗 ${trf('For later: {time}', {'time': OrderTime.label(o.scheduledFor!, now)})}',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
              ),
            if (o.isDeclined && OrderRequests.declineLabel(o.declineReason) != null)
              line(
                trf('Your answer: {reason}', {'reason': OrderRequests.declineLabel(o.declineReason)}),
                color: AppColors.textSecondary,
              ),
            if (o.usesReward)
              line(
                trf('🎁 Reward card: {amount} off {subtotal}', {
                  'amount': Formatters.pkr(o.discount),
                  'subtotal': Formatters.pkr(o.subtotal),
                }),
                color: AppColors.primaryDark,
              ),
            if (o.hasDiscount)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: line(
                  trf('🏷️ Promo code {code}: {amount} off {subtotal}', {
                    'code': o.promoCode!,
                    'amount': Formatters.pkr(o.discount),
                    'subtotal': Formatters.pkr(o.subtotal),
                  }),
                  color: AppColors.primaryDark,
                ),
              ),
            if ((o.deliveryFee ?? 0) > 0)
              line(trf('🛵 With {amount} for the delivery', {'amount': Formatters.pkr(o.deliveryFee!)})),
            if (Payment.line(o.payment) case final pay?) line('💵 $pay'),
            if (before > 0)
              line(
                trn(
                  before,
                  '⚠️ This customer didn’t take an order from you before. Call them first.',
                  '⚠️ This customer didn’t take {n} orders from you before. Call them first.',
                ),
                bold: true,
                color: AppColors.danger,
              ),
            if (o.isNotTaken)
              line(
                trf('Not taken: {reason}', {'reason': OrderRequests.notTakenLabel(o.notTakenReason)}),
                color: AppColors.textSecondary,
              ),
            if (o.isDelivered && o.deliveryCode != null)
              line(tr('🔐 Delivered with the customer’s code'), color: RiderColors.onlineText(context)),
            if (o.problem != null) OrderProblemBox(o, onSolve: () => _solve(o)),
            // Customer
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  line(
                    (o.customerName ?? '').isEmpty
                        ? tr('👤 Customer details are in the WhatsApp message')
                        : '👤 ${o.customerName}',
                    bold: true,
                  ),
                  if (hasPhone) line('📞 ${o.customerPhone}', color: AppColors.textSecondary),
                  if (o.isDelivery)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: line(
                            [
                              if ((o.deliveryAddress ?? '').isNotEmpty) '📍 ${o.deliveryAddress}',
                              if (o.pin != null) tr('📌 Exact location shared'),
                            ].join('\n'),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => Contact.openDelivery(
                            context,
                            pin: o.pin,
                            address: o.deliveryAddress,
                            city: widget.restaurant.cityName,
                          ),
                          icon: const Icon(Icons.place_outlined, size: 18),
                          label: OneLineText(tr('Map')),
                        ),
                      ],
                    ),
                  if ((o.note ?? '').isNotEmpty) line('📝 ${o.note}'),
                  if (hasPhone) ...[
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => Contact.dial(context, o.customerPhone),
                            icon: const Icon(Icons.call, size: 18),
                            label: OneLineText(tr('Call')),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () => Contact.whatsApp(
                              context,
                              o.customerPhone,
                              trf(
                                'Assalam-o-Alaikum, this is {restaurant} about your order {code} from City Food Cart.',
                                {'restaurant': o.restaurantName, 'code': o.pickupCode ?? ''},
                              ),
                            ),
                            icon: const Icon(Icons.chat, size: 18),
                            label: const OneLineText('WhatsApp'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(o.lines.join('\n'), style: const TextStyle(fontSize: 15, height: 1.4)),
            // Rider
            if (o.hasRider)
              Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: RiderColors.onlineContainer(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(trf('🛵 Rider: {rider}', {'rider': o.riderLine})),
                          if (active || o.riderAccepted)
                            Text(
                              o.riderPickedUp
                                  ? tr('🛍️ Picked up, on the way to the customer')
                                  : o.riderAccepted
                                  ? tr('✅ Accepted, coming for the order')
                                  : o.riderDeclined
                                  ? tr('❌ Can’t take it. Pick another rider.')
                                  : tr('⏳ No answer in the app yet'),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: o.riderDeclined ? FontWeight.bold : FontWeight.normal,
                                color: o.riderDeclined ? Theme.of(context).colorScheme.error : AppColors.textSecondary,
                              ),
                            ),
                        ],
                      ),
                    ),
                    if ((o.riderPhone ?? '').isNotEmpty)
                      TextButton(onPressed: () => Contact.dial(context, o.riderPhone), child: OneLineText(tr('Call'))),
                    if ((o.riderPhone ?? '').isNotEmpty && active)
                      TextButton(
                        onPressed: () => _tellRider(o, ready: o.isReady),
                        child: OneLineText(tr('Send details')),
                      ),
                  ],
                ),
              ),
            if (isNew) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(onPressed: () => _decline(o), child: OneLineText(tr('Can’t take it'))),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(onPressed: () => _confirm(o), child: OneLineText(tr('Confirm'))),
                  ),
                ],
              ),
            ],
            if (active) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _pickRider(o, ready: o.isReady),
                      child: OneLineText(o.hasRider ? tr('Change rider') : tr('Pick rider')),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: next == null ? null : () => _moveOn(o, next),
                      child: OneLineText(next == OrderRequests.statusReady ? tr('Mark ready') : tr('Mark delivered')),
                    ),
                  ),
                ],
              ),
            ],
            if (Receipt.canShow(o))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: () => ReceiptScreen.open(context, Receipt.of(o, restaurant: widget.restaurant)),
                      icon: const Icon(Icons.receipt_long_outlined, size: 18),
                      label: OneLineText(tr('Receipt')),
                    ),
                    if (active)
                      TextButton(
                        style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                        onPressed: () => _notTaken(o),
                        child: OneLineText(tr('Customer didn’t take it')),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final all = _all;
    final inTab = OrderRequests.inTab(all, _tab, now);
    final shown = _tab == OrderTab.done ? OrderRequests.openFirst(inTab) : inTab;
    final reported = all.where((o) => o.hasOpenProblem).toList();
    int count(OrderTab t) => OrderRequests.inTab(all, t, now).length;
    String label(OrderTab t, String text) {
      final n = count(t);
      return n > 0 && t != OrderTab.done ? '$text ($n)' : text;
    }

    const title = TextStyle(fontSize: 18, fontWeight: FontWeight.bold);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GuideTarget('owner_open', child: _openCard()),
        HolidayCard(restaurant: widget.restaurant),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(child: Text(tr('Today'), style: title)),
            TextButton.icon(
              onPressed: () => SalesScreen.open(context, widget.restaurant),
              icon: const Icon(Icons.receipt_long_outlined, size: 20),
              label: OneLineText(tr('Sales report')),
            ),
          ],
        ),
        _stats(OrderRequests.today(all, now)),
        if (reported.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: BorderSide(color: AppColors.danger, width: 1.5),
                minimumSize: const Size.fromHeight(48),
              ),
              onPressed: () => setState(() => _tab = OrderRequests.tabOf(reported.first, now)),
              icon: const Icon(Icons.outlined_flag),
              label: OneLineText(
                trn(reported.length, '1 customer reported a problem', '{n} customers reported a problem'),
              ),
            ),
          ),
        const SizedBox(height: 20),
        Text(tr('Orders'), style: title),
        const SizedBox(height: 8),
        SegmentedButton<OrderTab>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment(value: OrderTab.newOrders, label: Text(label(OrderTab.newOrders, tr('New')))),
            ButtonSegment(value: OrderTab.active, label: Text(label(OrderTab.active, tr('Preparing')))),
            ButtonSegment(value: OrderTab.done, label: Text(tr('Done'))),
          ],
          selected: {_tab},
          onSelectionChanged: (s) => setState(() => _tab = s.first),
        ),
        if (all.isEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
            child: Text(
              tr(
                '💡 Orders customers send you from the app show here with their name, phone and address. Confirm '
                'and pick a ready time, pick a rider, then mark it ready and delivered. The customer sees every '
                'step. Keep this screen open at busy times: new orders appear with a sound.',
              ),
              style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
            ),
          ),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 20, 12, 8),
            child: Text(
              switch (_tab) {
                OrderTab.newOrders => tr('No new orders right now.'),
                OrderTab.active => tr('Nothing being prepared. Confirmed orders show here until they’re delivered.'),
                OrderTab.done => tr('Delivered, declined and cancelled orders from the last 7 days show here.'),
              },
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, height: 1.35),
            ),
          ),
        for (final o in shown) _orderCard(o, now),
        _weekCard(OrderRequests.week(all, now)),
      ],
    );
  }

  /// "Last 7 days": orders, sales, average a day, and the best-selling dishes.
  Widget _weekCard(WeekSummary w) {
    final muted = TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary);
    Widget stat(String value, String label, {Color? color}) => Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color ?? AppColors.textPrimary),
            ),
          ),
          Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Text(tr('Last 7 days'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
          decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  stat('${w.orders}', tr('Orders')),
                  stat(Formatters.pkr(w.sales), tr('Sales'), color: AppColors.primary),
                  stat(Formatters.pkr(w.sales / OrderRequests.historyDays), tr('Per day')),
                ],
              ),
              const SizedBox(height: 12),
              Text(tr('🏆 Best sellers'), style: const TextStyle(fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              if (w.topDishes.isEmpty)
                Text(tr('Your best-selling dishes show here once you confirm some orders.'), style: muted)
              else
                for (final (i, (name, n)) in w.topDishes.indexed)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Row(
                      children: [
                        SizedBox(width: 22, child: Text('${i + 1}.', style: muted)),
                        Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis)),
                        Text('× $n', style: const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Asks the restaurant why it can't take an order; the customer reads it. Gives back one of
/// [OrderRequests.declineReasons], or null when it keeps the order.
Future<String?> showDeclineDialog(BuildContext context, OrderRequest o) => _pickReason(
  context,
  title: trf('Can’t take order {code}?', {'code': o.pickupCode ?? ''}),
  question: tr('Why? The customer will see your answer.'),
  reasons: [
    for (final id in OrderRequests.declineReasons)
      // A customer who collects the food is never too far away.
      if (id != 'far' || o.isDelivery) (id, OrderRequests.declineLabel(id) ?? tr('Another reason')),
  ],
  yes: tr('Can’t take it'),
);

/// Asks what happened with food the customer didn't take. Gives back one of
/// [OrderRequests.notTakenReasons], or null on Cancel.
Future<String?> showNotTakenDialog(BuildContext context, OrderRequest o) => _pickReason(
  context,
  title: trf('Order {code} not taken?', {'code': o.pickupCode ?? ''}),
  question: tr(
    'What happened? This ends the order and tells City Food Cart, who can block customers that send fake orders. '
    'Call the customer first.',
  ),
  reasons: [for (final id in OrderRequests.notTakenReasons) (id, OrderRequests.notTakenLabel(id))],
  yes: tr('End order'),
);

Future<String?> _pickReason(
  BuildContext context, {
  required String title,
  required String question,
  required List<(String, String)> reasons,
  required String yes,
}) {
  String? picked;
  return showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setInner) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(question),
            const SizedBox(height: 8),
            for (final (id, label) in reasons)
              ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                horizontalTitleGap: 8,
                leading: Icon(
                  picked == id ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: picked == id ? AppColors.primary : AppColors.textSecondary,
                ),
                title: Text(label, style: const TextStyle(fontSize: 15)),
                selected: picked == id,
                onTap: () => setInner(() => picked = id),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          FilledButton(
            onPressed: picked == null ? null : () => Navigator.pop(ctx, picked),
            child: OneLineText(yes),
          ),
        ],
      ),
    ),
  );
}
