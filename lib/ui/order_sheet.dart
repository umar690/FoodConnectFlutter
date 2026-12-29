import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../notifications/app_notifications.dart';
import '../notifications/owner_push.dart';
import '../repositories/account_repository.dart';
import '../repositories/customer_contact.dart';
import '../repositories/customer_reports.dart';
import '../repositories/last_order.dart';
import '../repositories/order_cart.dart';
import '../repositories/order_requests.dart';
import '../repositories/promo_codes.dart';
import '../repositories/reward_cards.dart';
import '../repositories/saved_addresses.dart';
import '../utils/contact.dart';
import '../utils/delivery_fees.dart';
import '../utils/formatters.dart';
import '../utils/order_time.dart';
import '../utils/payment.dart';
import '../utils/rider_safety.dart';
import 'app_sounds.dart';
import 'dish_sheet.dart';
import 'form_widgets.dart';
import 'order_cancel.dart';
import 'order_time_box.dart';
import 'promo_box.dart';
import 'reward_box.dart';
import 'rider_dialogs.dart';
import 'saved_addresses_screen.dart';
import 'theme.dart';
import 'widgets.dart' show toast;

/// The cart page: delivery or pick-up, quantities, the total, your details, then send on WhatsApp.
/// Nothing is ordered or paid inside the app.
Future<void> showOrderSheet(BuildContext context, Restaurant r) {
  final cart = OrderCarts.instance.forRestaurant(r.restaurantId);
  if (cart.isEmpty) return Future.value();
  return Navigator.push<void>(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => _OrderSheet(restaurant: r, cart: cart),
    ),
  );
}

class _OrderSheet extends StatefulWidget {
  const _OrderSheet({required this.restaurant, required this.cart});

  final Restaurant restaurant;
  final OrderCart cart;

  @override
  State<_OrderSheet> createState() => _OrderSheetState();
}

class _OrderSheetState extends State<_OrderSheet> {
  final _note = TextEditingController();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _scroll = ScrollController();
  final _detailsKey = GlobalKey();

  /// Delivered, or collected by the customer (then no address is asked or sent).
  late bool _delivery = widget.restaurant.deliveryAvailable != false;
  String _payment = Payment.cash;

  /// When the customer wants it; null for as soon as possible.
  DateTime? _later;
  bool _checked = false;
  bool _sending = false;

  /// The customer's exact place, once shared for this order or kept with the picked saved address.
  ({double lat, double lng, int meters})? _pin;
  bool _locating = false;
  String? _pinError;

  List<SavedAddress> _saved = const [];

  /// The saved address this order goes to, until it is changed by hand.
  SavedAddress? _picked;

  /// The longest WhatsApp waits for the order to reach the restaurant's app.
  static const _saveWait = Duration(seconds: 6);

  @override
  void initState() {
    super.initState();
    _prefill();
  }

  /// Filled in from the last order on this phone, then (empty ones) from the account profile.
  Future<void> _prefill() async {
    var c = await CustomerContact.load();
    final saved = await SavedAddresses.load();
    final repo = AccountRepository.instance;
    if (repo.isLoggedIn) {
      try {
        final p = await repo.getProfile();
        c = c.withProfile(name: p.name, phone: p.phone, address: p.deliveryLine());
      } catch (_) {
        // Type them by hand.
      }
    }
    if (!mounted) return;
    void fill(TextEditingController t, String v) {
      if (t.text.isEmpty && v.isNotEmpty) t.text = v;
    }

    fill(_name, c.name);
    fill(_phone, c.phone);
    fill(_address, c.address);
    setState(() {
      _saved = saved;
      // The last address again: with its exact location when it is a saved one.
      final same = _pin == null ? saved.where((a) => a.matches(_address.text)).firstOrNull : null;
      if (same != null) _use(same);
    });
  }

  void _use(SavedAddress a) {
    _picked = a;
    _address.text = a.address;
    _pinError = null;
    _pin = a.pin == null ? null : (lat: a.pin!.$1, lng: a.pin!.$2, meters: 0);
  }

  /// Changed by hand: it is another place now, so the saved exact location no longer fits.
  void _addressTyped() {
    final p = _picked;
    if (p != null && p.address != _address.text.trim()) {
      _picked = null;
      if (p.pin != null) _pin = null;
    }
    setState(() {});
  }

  Future<void> _saveAddress() async {
    final pin = _pin;
    final a = await showAddressForm(
      context,
      saved: _saved,
      address: _address.text.trim(),
      pin: pin == null ? null : (pin.lat, pin.lng),
    );
    if (a == null || !mounted) return;
    final saved = await SavedAddresses.load();
    if (!mounted) return;
    setState(() {
      _saved = saved;
      _picked = a;
      _address.text = a.address;
    });
    toast(context, tr('Address saved'));
  }

  Future<void> _manageAddresses() async {
    await SavedAddressesScreen.open(context);
    final saved = await SavedAddresses.load();
    if (!mounted) return;
    setState(() {
      _saved = saved;
      final p = _picked;
      if (p == null) return;
      final now = saved.where((a) => a.id == p.id).firstOrNull;
      // Deleted: the order still goes where it was going.
      if (now == null) {
        _picked = null;
      } else if (now.address != p.address || now.pin != p.pin) {
        _use(now);
      }
    });
  }

  /// Home, work and the others: one tap fills in the address.
  Widget _addressChips() => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Wrap(
      spacing: 8,
      children: [
        for (final a in _saved)
          ChoiceChip(
            avatar: Icon(addressIcon(a.kind), size: 18),
            showCheckmark: false,
            label: Text(a.label),
            selected: _picked?.id == a.id,
            onSelected: (_) => setState(() => _use(a)),
          ),
        ActionChip(label: Text(tr('Change')), onPressed: _manageAddresses),
      ],
    ),
  );

  @override
  void dispose() {
    _scroll.dispose();
    _note.dispose();
    _name.dispose();
    _phone.dispose();
    _address.dispose();
    super.dispose();
  }

  void _change(MenuItem item, int delta) {
    widget.cart.change(item, delta);
    if (widget.cart.isEmpty) {
      Navigator.pop(context);
    } else {
      setState(() {});
    }
  }

  Future<void> _sharePin() async {
    setState(() {
      _locating = true;
      _pinError = null;
    });
    final pin = await deliveryLocation((message) {
      if (mounted) setState(() => _pinError = message);
    });
    if (!mounted) return;
    setState(() {
      _locating = false;
      _pin = pin;
      _picked = null;
    });
    if (pin != null) unawaited(AppSounds.success());
  }

  /// How much more this delivery needs to reach the restaurant's minimum order (0 = enough). Not
  /// asked when a dish has no price yet: the real total isn't known.
  double get _missing => !_delivery || widget.cart.lines.any((l) => l.item.price <= 0)
      ? 0
      : widget.restaurant.missingForDelivery(widget.cart.total);

  (double, double)? get _place => _pin == null ? null : (_pin!.lat, _pin!.lng);

  /// What this delivery costs, when it is known.
  double? get _fee => _delivery ? DeliveryFees.feeFor(widget.restaurant, _place) : null;

  bool get _tooFar => _delivery && DeliveryFees.tooFar(widget.restaurant, _place);

  /// A blocked customer: says so, instead of opening WhatsApp with an order nobody will make.
  Future<bool> _maySend(String phone) async {
    final blocked = await CustomerReports.isBlocked(phone).timeout(_saveWait, onTimeout: () => false);
    if (!mounted) return false;
    if (!blocked) return true;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('You can’t order right now')),
        content: Text(
          tr(
            'Orders with this number or login weren’t collected, so ordering is switched off. If this is a mistake, '
            'write to cityfoodcart@gmail.com.',
          ),
        ),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
      ),
    );
    return false;
  }

  /// The code is checked once more just before sending: the restaurant may have changed or ended it.
  /// False when the price changed, so the customer sees the new total first. Without internet the
  /// code checked earlier is kept.
  Future<bool> _promoStillRight() async {
    final c = widget.cart, before = c.discount, code = c.promo?.code;
    if (c.reward != null) return _rewardStillRight();
    if (code == null || before <= 0) return true;
    PromoCode? fresh;
    try {
      fresh = await PromoLookup.find(widget.restaurant.restaurantId, code).timeout(_saveWait);
    } catch (_) {
      return true;
    }
    var problem = PromoBox.problem(fresh, c.total, DateTime.now());
    if (problem == null && fresh!.oncePerCustomer) {
      try {
        if (await PromoLookup.used(widget.restaurant.restaurantId, code, _phone.text).timeout(_saveWait)) {
          problem = PromoBox.usedAlready;
        }
      } catch (_) {
        // No internet: the server checks it again with the order.
      }
    }
    if (!mounted) return false;
    c.promo = problem == null ? fresh : null;
    if (problem == null && c.discount == before) return true;
    toast(context, problem ?? tr('The discount has changed. Check the new total, then send again.'));
    return false;
  }

  /// The same for a full reward card: still full, not on another order, and worth the same.
  Future<bool> _rewardStillRight() async {
    final c = widget.cart, before = c.discount;
    RewardStatus? now;
    try {
      now = await RewardLookup.status(widget.restaurant, freshPlan: true).timeout(_saveWait);
    } catch (_) {
      return true;
    }
    if (!mounted) return false;
    final can = now != null && now.canUse;
    c.reward = can ? now.plan : null;
    if (can && c.discount == before) return true;
    setState(() {});
    toast(
      context,
      can
          ? tr('The discount has changed. Check the new total, then send again.')
          : tr('Your reward can’t be used right now. Check the new total, then send again.'),
    );
    return false;
  }

  /// "Share my exact location", or what was shared with a way to check and remove it.
  Widget _pinBox() {
    final pin = _pin;
    if (pin == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton.icon(
            onPressed: _locating ? null : _sharePin,
            icon: const Icon(Icons.my_location),
            label: OneLineText(_locating ? tr('Finding you…') : tr('Share my exact location')),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _pinError ?? tr('Helps the rider find you. Use it only if you’re at the delivery place now.'),
              style: TextStyle(
                fontSize: 12,
                color: _pinError == null ? AppColors.textSecondary : Theme.of(context).colorScheme.error,
              ),
            ),
          ),
        ],
      );
    }
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6),
      decoration: BoxDecoration(color: RiderColors.onlineContainer(context), borderRadius: BorderRadius.circular(12)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${tr('📌 Exact location added')}\n'
              '${_picked?.pin == null ? trf('Within about {n} m', {'n': pin.meters}) : trf('Saved with {name}', {'name': _picked!.label})}',
              style: const TextStyle(height: 1.35),
            ),
          ),
          TextButton(
            onPressed: () => Contact.openDelivery(context, pin: Contact.latLng(pin.lat, pin.lng)),
            child: OneLineText(tr('Map')),
          ),
          TextButton(
            onPressed: () => setState(() {
              _pin = null;
              _picked = null;
            }),
            child: OneLineText(tr('Remove')),
          ),
        ],
      ),
    );
  }

  /// Saves the order for the restaurant's app, then opens WhatsApp. In that order: once WhatsApp
  /// is in front, an iPhone pauses this app, which could stop the order from being saved.
  Future<void> _send() async {
    if (_sending || _missing > 0 || _tooFar) return;
    final r = widget.restaurant;
    final c = widget.cart;
    final name = _name.text.trim(), phone = _phone.text.trim();
    final address = _delivery ? _address.text.trim() : '', note = _note.text.trim();
    final pin = _delivery ? _pin : null;
    if (!CustomerContact.isValidName(name) || !CustomerContact.isValidPhone(phone)) {
      setState(() => _checked = true);
      _showDetails();
      return;
    }
    // Delivery needs a place: an address or the shared location.
    if (_delivery && address.isEmpty && pin == null) {
      setState(() => _checked = true);
      _showDetails();
      return;
    }
    final later = _later;
    if (later != null && !OrderTime.isStillPossible(later, DateTime.now())) {
      setState(() => _later = null);
      toast(context, tr('That time is too close now. Please choose another one.'));
      return;
    }
    setState(() => _sending = true);
    if (!await _maySend(phone)) {
      if (mounted) setState(() => _sending = false);
      return;
    }
    if (!mounted) return;
    if (c.promo != null || c.reward != null) {
      final right = await _promoStillRight();
      if (!mounted) return;
      if (!right) {
        setState(() => _sending = false);
        return;
      }
    }
    // A pick-up keeps the saved address for next time.
    CustomerContact(name: name, phone: phone, address: _address.text.trim()).save();
    final customer = OrderCustomer(
      name: name,
      phone: phone,
      address: address,
      note: note,
      pin: pin == null ? null : (pin.lat, pin.lng),
    );
    // Pickup code: the restaurant gives the food only to the rider who tells it.
    final pickupCode = RiderSafety.newPickupCode();
    final fee = _fee;
    final message = c.message(
      pricesEstimated: r.menuIsSample,
      note: note,
      customerName: name,
      customerPhone: phone,
      address: address,
      mapLink: pin == null ? null : Contact.pinLink(Contact.latLng(pin.lat, pin.lng)),
      pickupCode: pickupCode,
      payment: _payment,
      deliveryFee: fee,
      forLater: later == null ? null : OrderTime.written(later, DateTime.now()),
    );
    // Still there if the customer closes this sheet while the order is being saved.
    final app = Navigator.of(context, rootNavigator: true).context;
    setState(() => _sending = true);
    // For the order card on Home (this phone, guests too).
    final sentAt = DateTime.now();
    // Restaurants with an owner login confirm it in the app too; the order card follows.
    final lines = List.of(c.lines);
    // Dishes less the discount; what the customer pays also has the delivery, when it's known.
    final total = c.payable, discount = c.discount, toPay = total + (fee ?? 0);
    final promo = discount > 0 ? c.promo : null;
    final rewardCost = discount > 0 ? c.reward?.orders ?? 0 : 0;
    // Logged in: keep it in "My orders".
    final historyId = AccountRepository.instance.addOrder(
      PastOrder.toMap(
        restaurantId: r.restaurantId,
        restaurantName: r.restaurantName,
        cartLines: [for (final l in lines) (name: l.item.orderName, quantity: l.quantity)],
        total: toPay,
      ),
    );
    final saved = LastOrder.instance
        .save(
          restaurantId: r.restaurantId,
          restaurantName: r.restaurantName,
          phone: r.phoneNumber,
          whatsapp: r.whatsappNumber,
          cartLines: lines,
          total: toPay,
          pickupCode: pickupCode,
          now: sentAt,
        )
        .then((_) => historyId == null ? null : LastOrder.instance.setHistoryId(sentAt, historyId))
        .then((_) => OrderRequests.create(
            r,
            lines,
            total,
            pickupCode,
            customer: customer,
            promoCode: promo?.code,
            promoOnce: promo?.oncePerCustomer ?? false,
            discount: discount,
            payment: _payment,
            rewardCost: rewardCost,
            scheduledFor: later,
            deliveryFee: fee,
          ),
        )
        .then((id) async {
          if (id == null) return;
          // The customer changed their mind while it was still being saved.
          if (LastOrder.instance.wasRemoved(sentAt)) return OrderCancel.takeBack(id);
          await LastOrder.instance.setRequestId(sentAt, id);
          await AlertServer.ping(id);
        });
    AppSounds.orderPlaced(r.restaurantName ?? '');
    // "Did they confirm?" 30 minutes later (replaces the reminder for an earlier order).
    AppNotifications.instance.scheduleOrderReminder(
      restaurantName: r.restaurantName ?? '',
      total: toPay,
      sentAt: sentAt,
      time: MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(sentAt),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      ),
    );
    try {
      await saved.timeout(_saveWait);
    } catch (e) {
      // Slow internet: saving goes on, and WhatsApp doesn't wait any longer.
      debugPrint('Order request: $e');
    }
    if (mounted) Navigator.pop(context);
    if (!app.mounted) return;
    Future<bool> openWhatsApp() => app.mounted ? Contact.whatsApp(app, r.whatsappNumber, message) : Future.value(false);
    OrderCancel.reopen = openWhatsApp;
    // Coming back from WhatsApp, the tabs ask whether it was sent. If it didn't open, ask now.
    if (!await openWhatsApp() && app.mounted) unawaited(OrderCancel.askIfSent(app));
  }

  /// Something is missing: bring the fields into view.
  void _showDetails() {
    final ctx = _detailsKey.currentContext;
    if (ctx == null) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    } else {
      Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300));
    }
  }

  void _clear() {
    widget.cart.clear();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.restaurant;
    final c = widget.cart;
    final estimated = r.menuIsSample;
    final gap = Container(height: 8, color: AppColors.surfaceVariant);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.surface,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.textPrimary,
          leading: IconButton(
            tooltip: tr('Close'),
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.close),
          ),
          titleSpacing: 4,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tr('Cart'),
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
              Text(
                r.restaurantName ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.normal, color: AppColors.textSecondary),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: tr('Clear order'),
              onPressed: _sending ? null : _clear,
              icon: const Icon(Icons.delete_outline),
            ),
            const SizedBox(width: 4),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Divider(height: 1, color: AppColors.outline),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _sending,
          child: ListView(
            controller: _scroll,
            padding: EdgeInsets.zero,
            children: [
              Container(
                color: AppColors.surfaceVariant,
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _deliveryOrPickup(),
                    const SizedBox(height: 10),
                    Text(_delivery ? _deliveryLine(r) : tr('You collect the food from the restaurant.')),
                  ],
                ),
              ),
              OrderTimeBox(restaurant: r, time: _later, onChanged: (t) => setState(() => _later = t)),
              gap,
              const SizedBox(height: 6),
              for (final line in c.lines) _line(line),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Divider(height: 1, color: AppColors.outline),
              ),
              InkWell(
                onTap: () => Navigator.pop(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
                  child: Row(
                    children: [
                      Icon(Icons.add, color: AppColors.textPrimary),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          tr('Add more items'),
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              gap,
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (PromoCodes.available(r)) ...[
                      PromoBox(restaurant: r, cart: c, phone: () => _phone.text, onChanged: () => setState(() {})),
                      RewardBox(restaurant: r, cart: c, onChanged: () => setState(() {})),
                      const SizedBox(height: 10),
                    ],
                    _sum(tr('Subtotal'), Formatters.pkr(c.total)),
                    if (c.discount > 0) ...[
                      const SizedBox(height: 8),
                      _sum(
                        c.reward != null
                            ? tr('Reward card discount')
                            : trf('Discount ({code})', {'code': c.promo!.code}),
                        '- ${Formatters.pkr(c.discount)}',
                        color: RiderColors.onlineText(context),
                      ),
                    ],
                    if (_delivery) ...[
                      const SizedBox(height: 8),
                      _sum(_deliveryLabel(r), _charge(r)),
                      if (DeliveryFees.byDistance(r) && _place == null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            tr('Depends on the distance. Share your exact location below to see your charge.'),
                            style: TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textSecondary),
                          ),
                        ),
                    ],
                    if (estimated)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: Text(
                            tr('Prices are estimates from a sample menu.'),
                            style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              gap,
              _payBox(),
              gap,
              Padding(
                key: _detailsKey,
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _details(context)),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _bottom(estimated),
      ),
    );
  }

  /// Two halves of a pill; the chosen one is white.
  Widget _deliveryOrPickup() {
    Widget half(IconData icon, String label, bool delivery) {
      final on = _delivery == delivery;
      return Expanded(
        child: Semantics(
          selected: on,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _delivery = delivery),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              height: 44,
              decoration: BoxDecoration(
                color: on ? AppColors.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(22),
                boxShadow: on ? const [BoxShadow(color: Color(0x22000000), blurRadius: 5)] : null,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 21, color: AppColors.textPrimary),
                  const SizedBox(width: 8),
                  Flexible(
                    child: OneLineText(
                      label,
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.outline, borderRadius: BorderRadius.circular(25)),
      child: Row(
        children: [
          half(Icons.two_wheeler, tr('Delivery'), true),
          half(Icons.storefront_outlined, tr('Pick-up'), false),
        ],
      ),
    );
  }

  /// Cash, Easypaisa or JazzCash: only passed on to the restaurant and the rider.
  Widget _payBox() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(tr('How will you pay?'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (final p in Payment.all)
              ChoiceChip(
                label: Text(Payment.label(p)),
                selected: _payment == p,
                onSelected: (_) => setState(() => _payment = p),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          Payment.advice(_payment, delivery: _delivery),
          style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
        ),
      ],
    ),
  );

  static String _deliveryLine(Restaurant r) => r.deliveryAvailable == null
      ? tr('Ask the restaurant whether they deliver')
      : r.isDeliveryConfirmed
      ? tr('The restaurant tells you the delivery time.')
      : tr('This restaurant says it doesn’t deliver. Choose pick-up, or ask them.');

  /// "Delivery (2.4 km)" once the distance counts and is known.
  String _deliveryLabel(Restaurant r) {
    final km = DeliveryFees.byDistance(r) ? DeliveryFees.distance(r, _place) : null;
    return km == null ? tr('Delivery') : '${tr('Delivery')} (${DeliveryFees.kmText(km)})';
  }

  String _charge(Restaurant r) {
    if (_tooFar) return tr('Too far');
    final c = _fee;
    return c == null
        ? DeliveryFees.amount(r) ?? tr('Ask the restaurant')
        : c == 0
        ? tr('Free')
        : Formatters.pkr(c);
  }

  Widget _sum(String label, String value, {Color? color}) => Row(
    children: [
      Expanded(
        child: Text(label, style: TextStyle(color: color ?? AppColors.textPrimary)),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(color: color ?? AppColors.textPrimary),
        ),
      ),
    ],
  );

  Widget _bottom(bool estimated) => Container(
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 12, offset: Offset(0, -3))],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: estimated ? tr('Estimated total') : tr('Total'),
                      children: [
                        if (_delivery && _fee != 0)
                          TextSpan(
                            text: ' ${_fee == null ? tr('(without delivery)') : tr('(with delivery)')}',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.normal,
                              color: AppColors.textSecondary,
                            ),
                          ),
                      ],
                    ),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                ),
                Text(
                  Formatters.pkr(widget.cart.payable + (_fee ?? 0)),
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_tooFar)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  trf('{restaurant} delivers up to {n}, and you’re {distance} away. Choose pick-up, or another place.', {
                    'restaurant': widget.restaurant.restaurantName ?? '',
                    'n': DeliveryFees.kmText(widget.restaurant.deliveryTiers.last.km),
                    'distance': DeliveryFees.kmText(DeliveryFees.distance(widget.restaurant, _place)!),
                  }),
                  style: TextStyle(height: 1.35, color: AppColors.textPrimary),
                ),
              )
            else if (_missing > 0)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(12)),
                child: Text(
                  trf('Delivery starts from {minimum}. Add {amount} more, or choose pick-up.', {
                    'minimum': Formatters.pkr(widget.restaurant.minOrderAmount!),
                    'amount': Formatters.pkr(_missing),
                  }),
                  style: TextStyle(height: 1.35, color: AppColors.textPrimary),
                ),
              ),
            FilledButton.icon(
              style: gradientButtonStyle(AppGradients.rider, minimumSize: const Size.fromHeight(50)),
              onPressed: _locating || _sending || _missing > 0 || _tooFar ? null : _send,
              icon: const Icon(Icons.chat),
              label: OneLineText(_sending ? tr('Sending…') : tr('Send order on WhatsApp')),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _line(CartLine line) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 64,
          height: 64,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.outline),
            borderRadius: BorderRadius.circular(14),
          ),
          child: DishPicture(line.item),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.item.itemName ?? '',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
              if (line.item.isDeal)
                Text(line.item.dealText, style: TextStyle(fontSize: 13, height: 1.3, color: AppColors.textSecondary)),
              const SizedBox(height: 8),
              Row(
                children: [
                  CartStepper(
                    quantity: line.quantity,
                    itemName: line.item.itemName,
                    onMinus: () => _change(line.item, -1),
                    onPlus: () => _change(line.item, 1),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      Formatters.pkr(line.total),
                      textAlign: TextAlign.end,
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  List<Widget> _details(BuildContext context) => [
    Text(tr('Your details'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
    const SizedBox(height: 8),
    TextField(
      controller: _name,
      maxLength: OrderRequests.maxName,
      textCapitalization: TextCapitalization.words,
      autofillHints: const [AutofillHints.name],
      onChanged: (_) => _checked ? setState(() {}) : null,
      decoration: InputDecoration(
        labelText: tr('Your name'),
        counterText: '',
        errorText: _checked && !CustomerContact.isValidName(_name.text) ? tr('Please type your name') : null,
      ),
    ),
    const SizedBox(height: 10),
    TextField(
      controller: _phone,
      maxLength: 20,
      keyboardType: TextInputType.phone,
      autofillHints: const [AutofillHints.telephoneNumber],
      onChanged: (_) => _checked ? setState(() {}) : null,
      decoration: InputDecoration(
        labelText: tr('Phone number'),
        hintText: '0300 1234567',
        counterText: '',
        errorText: _checked && !CustomerContact.isValidPhone(_phone.text)
            ? tr('Please type a phone number the restaurant can call, like 0300 1234567')
            : null,
        errorMaxLines: 2,
      ),
    ),
    const SizedBox(height: 10),
    if (_delivery) ...[
      if (_saved.isNotEmpty) _addressChips(),
      TextField(
        controller: _address,
        onChanged: (_) => _addressTyped(),
        maxLength: OrderRequests.maxAddress,
        minLines: 1,
        maxLines: 3,
        keyboardType: TextInputType.streetAddress,
        textCapitalization: TextCapitalization.sentences,
        autofillHints: const [AutofillHints.fullStreetAddress],
        decoration: InputDecoration(
          labelText: tr('Delivery address'),
          helperText: tr('House, street, area, nearby landmark'),
          errorText: _checked && _address.text.trim().isEmpty && _pin == null
              ? tr('Type your address, or share your exact location')
              : null,
          helperMaxLines: 2,
          counterText: '',
        ),
      ),
      const SizedBox(height: 10),
      _pinBox(),
      if (_picked == null && (_address.text.trim().isNotEmpty || _pin != null))
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _locating ? null : _saveAddress,
            icon: const Icon(Icons.bookmark_add_outlined),
            label: OneLineText(tr('Save this address')),
          ),
        ),
      const SizedBox(height: 12),
    ],
    TextField(
      controller: _note,
      maxLength: OrderRequests.maxNote,
      minLines: 1,
      maxLines: 3,
      keyboardType: TextInputType.multiline,
      textCapitalization: TextCapitalization.sentences,
      decoration: InputDecoration(labelText: tr('Note for the restaurant (optional)'), counterText: ''),
    ),
    const SizedBox(height: 4),
    Text(
      tr(
        '🔒 Your name, phone, address and location go only to this restaurant and the rider who brings your '
        'order. They are saved on this phone for your next order; the location only if you save it with an address.',
      ),
      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
    ),
    const SizedBox(height: 10),
    Text(
      tr(
        'WhatsApp opens with your order written for you. Check it, then tap send. The restaurant confirms '
        'the final price and delivery. You pay them directly.',
      ),
      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
    ),
  ];
}

/// The "- 2 +" control used on dishes and in the order sheet.
class CartStepper extends StatelessWidget {
  const CartStepper({
    super.key,
    required this.quantity,
    required this.itemName,
    required this.onMinus,
    required this.onPlus,
  });

  final int quantity;
  final String? itemName;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.primary),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: tr('Remove one'),
          visualDensity: VisualDensity.compact,
          onPressed: onMinus,
          icon: Icon(quantity == 1 ? Icons.delete_outline : Icons.remove, size: 18, color: AppColors.primary),
        ),
        Semantics(
          label: trf('{n} of {item} in your order', {'n': quantity, 'item': itemName ?? ''}),
          excludeSemantics: true,
          child: SizedBox(
            width: 22,
            child: Text(
              '$quantity',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
            ),
          ),
        ),
        IconButton(
          tooltip: tr('Add one more'),
          visualDensity: VisualDensity.compact,
          onPressed: quantity >= OrderCart.maxQuantity ? null : onPlus,
          icon: Icon(Icons.add, size: 18, color: AppColors.primary),
        ),
      ],
    ),
  );
}
