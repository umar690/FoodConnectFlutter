import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/data_repository.dart';
import '../repositories/delivery_codes.dart';
import '../repositories/order_requests.dart';
import '../repositories/registration_repository.dart';
import '../utils/contact.dart';
import '../utils/payment.dart';
import '../utils/receipt.dart';
import 'app_sounds.dart';
import 'delivery_code.dart';
import 'rider_history_screen.dart';
import 'rider_login.dart';
import 'rider_order_popup.dart';
import 'rider_dialogs.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// The deliveries this rider said yes to, until the restaurant marks them delivered: where to
/// collect the food, where to take it, and a "Picked up" button that tells both sides.
class MyDeliveriesScreen extends StatelessWidget {
  const MyDeliveriesScreen({super.key});

  static bool _open = false;

  /// Opens it, unless it's already open.
  static Future<void> open(BuildContext context) async {
    if (_open) return;
    _open = true;
    try {
      await Navigator.push<void>(context, MaterialPageRoute(builder: (_) => const MyDeliveriesScreen()));
    } finally {
      _open = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final orders = RiderOrders.instance;
    return Scaffold(
      appBar: GradientAppBar(
        title: Text(tr('My deliveries')),
        actions: [
          if (MyRegistrations.instance.riderId case final id?)
            IconButton(
              tooltip: tr('Delivery history'),
              icon: const Icon(Icons.receipt_long_outlined),
              onPressed: () => RiderHistoryScreen.open(context, id),
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([orders.mine, orders.failed, orders.wrongLogin, MyRegistrations.instance]),
        builder: (context, _) {
          final id = MyRegistrations.instance.riderId;
          final mine = orders.mine.value;
          if (id != null && orders.wrongLogin.value) return RiderLogin.message(context);
          if (orders.failed.value && mine == null) {
            return StateMessage(
              icon: Icons.cloud_off,
              title: tr('Couldn’t load your deliveries'),
              body: tr('Please check your internet connection and try again.'),
              action: tr('Try again'),
              onAction: orders.retry,
            );
          }
          if (id != null && mine == null) return const Skeleton(SkeletonKind.riders);
          return DeliveryList(orders: OrderRequests.deliveriesOf(mine ?? const [], id ?? '', DateTime.now()));
        },
      ),
    );
  }
}

/// "My deliveries (2)" on the rider's own profile.
class MyDeliveriesButton extends StatelessWidget {
  const MyDeliveriesButton({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: RiderOrders.instance.mine,
    builder: (context, mine, _) {
      final id = MyRegistrations.instance.riderId ?? '';
      final n = OrderRequests.deliveriesOf(mine ?? const [], id, DateTime.now()).length;
      return FilledButton.icon(
        style: gradientButtonStyle(AppGradients.rider),
        onPressed: () => MyDeliveriesScreen.open(context),
        icon: const Icon(Icons.delivery_dining),
        label: OneLineText(n == 0 ? tr('My deliveries') : trf('My deliveries ({n})', {'n': n})),
      );
    },
  );
}

/// The delivery cards ([pickUp], [deliver] and [restaurant] are replaced in tests).
class DeliveryList extends StatelessWidget {
  const DeliveryList({
    super.key,
    required this.orders,
    this.pickUp = OrderRequests.pickUpAsRider,
    this.deliver = OrderRequests.deliverAsRider,
    this.restaurant = _restaurant,
  });

  final List<OrderRequest> orders;
  final Future<bool> Function(String id, String riderId) pickUp;
  final Future<bool> Function(OrderRequest o, Restaurant? r, String code) deliver;
  final Future<Restaurant?> Function(String id) restaurant;

  static Future<Restaurant?> _restaurant(String id) => RestaurantRepository.instance.restaurant(id);

  @override
  Widget build(BuildContext context) => orders.isEmpty
      ? StateMessage(
          icon: Icons.delivery_dining,
          title: tr('No deliveries right now'),
          body: tr(
            'When a restaurant picks you and you tap “I’m available”, the order shows here until it’s delivered.',
          ),
        )
      : ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            for (final o in orders)
              _DeliveryCard(key: ValueKey(o.id), order: o, pickUp: pickUp, deliver: deliver, restaurant: restaurant),
          ],
        );
}

/// "Main Bazaar, Model Town, Hasilpur": a restaurant's address in one line, or "".
String placeOf(Restaurant? r) => {
  for (final s in [r?.address, r?.area, r?.cityName])
    if ((s ?? '').trim().isNotEmpty) s!.trim(),
}.join(', ');

class _DeliveryCard extends StatefulWidget {
  const _DeliveryCard({
    super.key,
    required this.order,
    required this.pickUp,
    required this.deliver,
    required this.restaurant,
  });

  final OrderRequest order;
  final Future<bool> Function(String id, String riderId) pickUp;
  final Future<bool> Function(OrderRequest o, Restaurant? r, String code) deliver;
  final Future<Restaurant?> Function(String id) restaurant;

  @override
  State<_DeliveryCard> createState() => _DeliveryCardState();
}

class _DeliveryCardState extends State<_DeliveryCard> {
  /// For its address, map and phone; the card works without it (offline).
  Restaurant? _from;
  bool _busy = false;

  /// What the customer tells when they have the food.
  final _code = TextEditingController();
  String? _codeError;

  @override
  void initState() {
    super.initState();
    _loadRestaurant();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _delivered() async {
    final code = _code.text.trim();
    if (!DeliveryCodes.isValid(code)) {
      setState(() => _codeError = tr('The code has 4 digits'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _codeError = null;
    });
    String? error;
    var done = false;
    try {
      // The reward card needs the restaurant; without it only the stamp would be missing.
      final from = _from ?? await widget.restaurant(widget.order.restaurantId);
      done = await widget.deliver(widget.order, from, code);
      if (!done) error = tr('That isn’t the right code. Ask the customer to read it again.');
    } catch (e) {
      debugPrint('Delivered: $e');
      error = tr('Couldn’t save it. Check your internet and try again.');
    }
    if (done) AppSounds.success();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _codeError = error;
    });
    if (done) toast(context, tr('✅ Delivered. Thank you!'));
  }

  Future<void> _loadRestaurant() async {
    try {
      final r = await widget.restaurant(widget.order.restaurantId);
      if (mounted) setState(() => _from = r);
    } catch (e) {
      debugPrint('Delivery restaurant: $e');
    }
  }

  Future<void> _pickedUp() async {
    final o = widget.order;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('Do you have order {code}?', {'code': o.pickupCode ?? ''})),
        content: Text(tr('The restaurant and the customer will see that you’re on the way.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Not yet'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Yes, picked up'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    setState(() => _busy = true);
    String text;
    try {
      final mine = await widget.pickUp(o.id, o.riderId ?? '');
      if (mine) AppSounds.success();
      text = mine
          ? tr('🛵 On the way! The restaurant and customer can see it.')
          : tr('This order isn’t yours anymore. Ask the restaurant.');
    } catch (e) {
      debugPrint('Picked up: $e');
      text = tr('Couldn’t save it. Check your internet and try again.');
    }
    if (!mounted) return;
    setState(() => _busy = false);
    toast(context, text);
  }

  Widget _place({required String title, required List<String> lines, required List<Widget> actions}) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
    decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 4),
        Text(lines.join('\n'), style: const TextStyle(fontSize: 15, height: 1.4)),
        if (actions.isNotEmpty) Row(children: [for (final a in actions) Expanded(child: a)]),
      ],
    ),
  );

  Widget _action(IconData icon, String text, VoidCallback onPressed) =>
      TextButton.icon(onPressed: onPressed, icon: Icon(icon, size: 18), label: OneLineText(text));

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final r = _from;
    String? has(String? s) => (s ?? '').trim().isEmpty ? null : s!.trim();
    final address = has(o.deliveryAddress);
    final phone = has(o.customerPhone);
    final place = placeOf(r);
    final onTheWay = o.riderPickedUp;
    return Card(
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: onTheWay ? RiderColors.online(context) : AppColors.outline, width: onTheWay ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              trf('Order {code}', {'code': o.pickupCode ?? ''}),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              onTheWay
                  ? tr('🛵 You have the food. Take it to the customer.')
                  : o.isReady
                  ? tr('✅ Ready to collect now')
                  : tr('⏳ Being prepared'),
              style: TextStyle(
                color: onTheWay || o.isReady ? RiderColors.onlineText(context) : AppColors.textSecondary,
              ),
            ),
            if (!onTheWay)
              _place(
                title: tr('COLLECT FROM'),
                lines: ['🏪 ${o.restaurantName}', if (place.isNotEmpty) place],
                actions: [
                  if (r != null) _action(Icons.place_outlined, tr('Map'), () => Contact.openMap(context, r)),
                  if (has(r?.phoneNumber) != null)
                    _action(Icons.call, tr('Call'), () => Contact.dial(context, r!.phoneNumber)),
                ],
              ),
            _place(
              title: tr('DELIVER TO'),
              lines: [
                if (has(o.customerName) != null) '👤 ${has(o.customerName)}',
                if (address != null) '📍 $address',
                if (o.pin != null) tr('📌 Exact location shared'),
                if (!o.isDelivery) tr('📍 No address given. Ask the restaurant or call the customer.'),
                if (has(o.note) != null) '📝 ${has(o.note)}',
              ],
              actions: [
                if (o.isDelivery)
                  _action(
                    Icons.place_outlined,
                    tr('Map'),
                    () => Contact.openDelivery(context, pin: o.pin, address: address, city: r?.cityName),
                  ),
                if (phone != null) _action(Icons.call, tr('Call'), () => Contact.dial(context, phone)),
                if (phone != null)
                  _action(
                    Icons.chat,
                    'WhatsApp',
                    () => Contact.whatsApp(
                      context,
                      phone,
                      trf('Assalam-o-Alaikum, I’m your rider for order {code} from {restaurant}.', {
                        'code': o.pickupCode ?? '',
                        'restaurant': o.restaurantName,
                      }),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(o.lines.join('\n'), style: const TextStyle(fontSize: 15, height: 1.4)),
            const SizedBox(height: 4),
            Text(
              [Receipt.totalLine(o), ?Payment.line(o.payment)].join(' · '),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            if (!onTheWay) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                style: gradientButtonStyle(AppGradients.rider),
                onPressed: _busy ? null : _pickedUp,
                icon: const Icon(Icons.check_circle_outline),
                label: OneLineText(_busy ? tr('Sending…') : tr('Picked up')),
              ),
            ] else if (o.needsCode) ...[
              const SizedBox(height: 16),
              CodeField(controller: _code, label: tr('Customer’s delivery code'), error: _codeError, enabled: !_busy),
              const SizedBox(height: 10),
              FilledButton.icon(
                style: gradientButtonStyle(AppGradients.rider),
                onPressed: _busy ? null : _delivered,
                icon: const Icon(Icons.check_circle_outline),
                label: OneLineText(_busy ? tr('Sending…') : tr('Delivered')),
              ),
              const SizedBox(height: 8),
              Text(
                tr('Give the food first, then ask for the 4-digit code in their app. No code? The restaurant can mark it delivered.'),
                style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
              ),
            ] else ...[
              const SizedBox(height: 10),
              Text(
                tr('When the customer has the food, tell the restaurant so they can mark it delivered.'),
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
