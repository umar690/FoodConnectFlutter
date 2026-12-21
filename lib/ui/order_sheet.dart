import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../notifications/app_notifications.dart';
import '../repositories/account_repository.dart';
import '../repositories/last_order.dart';
import '../repositories/order_cart.dart';
import '../repositories/order_requests.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/rider_safety.dart';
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

  /// The account's name, added to the WhatsApp message (logged in only).
  String? _customerName;

  @override
  void initState() {
    super.initState();
    _prefillFromProfile();
  }

  /// Logged in: start the note with the saved delivery address.
  Future<void> _prefillFromProfile() async {
    final repo = AccountRepository.instance;
    if (!repo.isLoggedIn) return;
    try {
      final p = await repo.getProfile();
      if (!mounted) return;
      _customerName = p.name.isEmpty ? null : p.name;
      final line = p.deliveryLine();
      if (line.isNotEmpty && _note.text.isEmpty) _note.text = line;
    } catch (_) {
      // Type the address by hand.
    }
  }

  @override
  void dispose() {
    _note.dispose();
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

  void _send() {
    final r = widget.restaurant;
    final c = widget.cart;
    // Pickup code: the restaurant gives the food only to the rider who tells it.
    final pickupCode = RiderSafety.newPickupCode();
    final message = c.message(
      pricesEstimated: r.menuIsSample,
      note: _note.text,
      customerName: _customerName,
      pickupCode: pickupCode,
    );
    Contact.whatsApp(context, r.whatsappNumber, message);
    // For the order card on Home (this phone, guests too).
    final sentAt = DateTime.now();
    // Restaurants with an owner login confirm it in the app too; the order card follows.
    final lines = List.of(c.lines);
    final total = c.total;
    LastOrder.instance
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
        .then((_) => OrderRequests.create(r, lines, total, pickupCode))
        .then((id) {
          if (id != null) LastOrder.instance.setRequestId(sentAt, id);
        });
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
    Navigator.pop(context);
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
            const SizedBox(height: 14),
            TextField(
              controller: _note,
              maxLength: 300,
              minLines: 1,
              maxLines: 4,
              keyboardType: TextInputType.multiline,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: tr('Delivery address or note (optional)'), counterText: ''),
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
              onPressed: _send,
              icon: const Icon(Icons.chat),
              label: Text(tr('Send order on WhatsApp')),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary),
              onPressed: _clear,
              icon: const Icon(Icons.delete_outline),
              label: Text(tr('Clear order')),
            ),
          ],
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
