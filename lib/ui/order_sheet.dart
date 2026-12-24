import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../notifications/app_notifications.dart';
import '../notifications/owner_push.dart';
import '../repositories/account_repository.dart';
import '../repositories/customer_contact.dart';
import '../repositories/last_order.dart';
import '../repositories/order_cart.dart';
import '../repositories/order_requests.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/rider_safety.dart';
import 'app_sounds.dart';
import 'form_widgets.dart';
import 'rider_dialogs.dart';
import 'theme.dart';

/// The "Your order" sheet: change quantities, add a delivery note, send on WhatsApp.
/// Nothing is ordered or paid inside the app.
Future<void> showOrderSheet(BuildContext context, Restaurant r) {
  final cart = OrderCarts.instance.forRestaurant(r.restaurantId);
  if (cart.isEmpty) return Future.value();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _OrderSheet(restaurant: r, cart: cart),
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
  bool _checked = false;
  bool _sending = false;

  /// The customer's exact place, once shared for this order (never kept for the next one).
  ({double lat, double lng, int meters})? _pin;
  bool _locating = false;
  String? _pinError;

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
  }

  @override
  void dispose() {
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
    });
    if (pin != null) unawaited(AppSounds.success());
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
              '${tr('📌 Exact location added')}\n${trf('Within about {n} m', {'n': pin.meters})}',
              style: const TextStyle(height: 1.35),
            ),
          ),
          TextButton(
            onPressed: () => Contact.openDelivery(context, pin: Contact.latLng(pin.lat, pin.lng)),
            child: OneLineText(tr('Map')),
          ),
          TextButton(onPressed: () => setState(() => _pin = null), child: OneLineText(tr('Remove'))),
        ],
      ),
    );
  }

  /// Saves the order for the restaurant's app, then opens WhatsApp. In that order: once WhatsApp
  /// is in front, an iPhone pauses this app, which could stop the order from being saved.
  Future<void> _send() async {
    if (_sending) return;
    final r = widget.restaurant;
    final c = widget.cart;
    final name = _name.text.trim(), phone = _phone.text.trim();
    final address = _address.text.trim(), note = _note.text.trim();
    if (!CustomerContact.isValidName(name) || !CustomerContact.isValidPhone(phone)) {
      setState(() => _checked = true);
      return;
    }
    CustomerContact(name: name, phone: phone, address: address).save();
    final pin = _pin;
    final customer = OrderCustomer(
      name: name,
      phone: phone,
      address: address,
      note: note,
      pin: pin == null ? null : (pin.lat, pin.lng),
    );
    // Pickup code: the restaurant gives the food only to the rider who tells it.
    final pickupCode = RiderSafety.newPickupCode();
    final message = c.message(
      pricesEstimated: r.menuIsSample,
      note: note,
      customerName: name,
      customerPhone: phone,
      address: address,
      mapLink: pin == null ? null : Contact.pinLink(Contact.latLng(pin.lat, pin.lng)),
      pickupCode: pickupCode,
    );
    // Still there if the customer closes this sheet while the order is being saved.
    final app = Navigator.of(context, rootNavigator: true).context;
    setState(() => _sending = true);
    // For the order card on Home (this phone, guests too).
    final sentAt = DateTime.now();
    // Restaurants with an owner login confirm it in the app too; the order card follows.
    final lines = List.of(c.lines);
    final total = c.total;
    final saved = LastOrder.instance
        .save(
          restaurantId: r.restaurantId,
          restaurantName: r.restaurantName,
          phone: r.phoneNumber,
          whatsapp: r.whatsappNumber,
          cartLines: lines,
          total: total,
          pickupCode: pickupCode,
          now: sentAt,
        )
        .then((_) => OrderRequests.create(r, lines, total, pickupCode, customer: customer))
        .then((id) async {
          if (id == null) return;
          await LastOrder.instance.setRequestId(sentAt, id);
          await AlertServer.ping(id);
        });
    AppSounds.orderPlaced(r.restaurantName ?? '');
    // "Did they confirm?" 30 minutes later (replaces the reminder for an earlier order).
    AppNotifications.instance.scheduleOrderReminder(
      restaurantName: r.restaurantName ?? '',
      total: c.total,
      sentAt: sentAt,
      time: MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(sentAt),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      ),
    );
    // Logged in: keep it in "My orders".
    AccountRepository.instance.addOrder(
      PastOrder.toMap(
        restaurantId: r.restaurantId,
        restaurantName: r.restaurantName,
        cartLines: [for (final l in c.lines) (name: l.item.itemName ?? '', quantity: l.quantity)],
        total: c.total,
      ),
    );
    try {
      await saved.timeout(_saveWait);
    } catch (e) {
      // Slow internet: saving goes on, and WhatsApp doesn't wait any longer.
      debugPrint('Order request: $e');
    }
    if (app.mounted) unawaited(Contact.whatsApp(app, r.whatsappNumber, message));
    if (mounted) Navigator.pop(context);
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
    final t = Theme.of(context).textTheme;
    return Padding(
      // Keep the note field and Send button above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: AbsorbPointer(
        absorbing: _sending,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                tr('Your order'),
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              Text(
                trf('from {restaurant}', {'restaurant': r.restaurantName ?? ''}),
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 12),
              for (final line in c.lines) _line(t, line),
              Divider(height: 17, color: AppColors.outline),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      estimated ? tr('Estimated total') : tr('Total'),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Text(
                    Formatters.pkr(c.total),
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primary),
                  ),
                ],
              ),
              if (estimated)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    tr('Prices are estimates from a sample menu.'),
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ),
              const SizedBox(height: 18),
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
              TextField(
                controller: _address,
                maxLength: OrderRequests.maxAddress,
                minLines: 1,
                maxLines: 3,
                keyboardType: TextInputType.streetAddress,
                textCapitalization: TextCapitalization.sentences,
                autofillHints: const [AutofillHints.fullStreetAddress],
                decoration: InputDecoration(
                  labelText: tr('Delivery address (optional)'),
                  helperText: tr('House, street, area, nearby landmark. Leave empty to pick up.'),
                  helperMaxLines: 2,
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              _pinBox(),
              const SizedBox(height: 12),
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
                  'order. All but the location are saved on this phone for your next order.',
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
              const SizedBox(height: 14),
              FilledButton.icon(
                style: gradientButtonStyle(AppGradients.rider),
                onPressed: _locating ? null : _send,
                icon: const Icon(Icons.chat),
                label: OneLineText(_sending ? tr('Sending…') : tr('Send order on WhatsApp')),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
                onPressed: _clear,
                icon: const Icon(Icons.delete_outline),
                label: OneLineText(tr('Clear order')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _line(TextTheme t, CartLine line) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(line.item.itemName ?? '', style: t.bodyLarge)),
        CartStepper(
          quantity: line.quantity,
          itemName: line.item.itemName,
          onMinus: () => _change(line.item, -1),
          onPlus: () => _change(line.item, 1),
        ),
        SizedBox(
          width: 92,
          child: Text(
            Formatters.pkr(line.total),
            textAlign: TextAlign.end,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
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
          icon: Icon(Icons.remove, size: 18, color: AppColors.primary),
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
