import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/opening_hours.dart';
import '../utils/order_time.dart';
import 'theme.dart';

/// The cart's "When do you want it?": as soon as possible, or a time the customer picks.
class OrderTimeBox extends StatelessWidget {
  const OrderTimeBox({super.key, required this.restaurant, required this.time, required this.onChanged, this.now});

  final Restaurant restaurant;
  final DateTime? time;
  final ValueChanged<DateTime?> onChanged;
  final DateTime? now;

  Future<void> _pick(BuildContext context) async {
    final at = now ?? DateTime.now();
    final slots = OrderTime.slots(at, restaurant.openingTime, restaurant.closingTime);
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .6),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                tr('Choose a time'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
            ),
            if (slots.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                child: Text(tr('There are no times to choose right now.')),
              )
            else
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: slots.length,
                  itemBuilder: (_, i) => ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                    title: Text(OrderTime.label(slots[i], at)),
                    trailing: slots[i] == time ? Icon(Icons.check_circle, color: AppColors.primary) : null,
                    onTap: () => Navigator.pop(ctx, slots[i]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    final at = now ?? DateTime.now();
    final t = time;
    final closed = OpeningHours.isOpenAt(restaurant.openingTime, restaurant.closingTime, at) == false;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('When do you want it?'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(tr('As soon as possible')),
                selected: t == null,
                onSelected: (_) => onChanged(null),
              ),
              ChoiceChip(
                avatar: const Icon(Icons.schedule, size: 18),
                showCheckmark: false,
                label: Text(t == null ? tr('Order for later') : OrderTime.label(t, at)),
                selected: t != null,
                onSelected: (_) => _pick(context),
              ),
            ],
          ),
          if (t != null || closed) ...[
            const SizedBox(height: 4),
            Text(
              t != null
                  ? tr('The restaurant confirms whether it can make it for this time.')
                  : tr('The restaurant is closed now. Choose a time when it is open.'),
              style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
