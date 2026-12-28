import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/order_cart.dart';
import '../repositories/reward_cards.dart';
import '../utils/formatters.dart';
import 'rider_dialogs.dart';
import 'theme.dart';

/// Reads the customer's card; tests replace it.
class RewardLookup {
  RewardLookup._();

  static Future<RewardStatus?> Function(Restaurant r, {bool freshPlan}) status = RewardCards.status;
}

/// The customer's reward card: how many orders it has and, in the cart, a button to use it when
/// it's full. Nothing at all when the restaurant has no card or it can't be loaded.
class RewardBox extends StatefulWidget {
  const RewardBox({super.key, required this.restaurant, this.cart, this.onChanged});

  final Restaurant restaurant;

  /// The cart the reward can be used in; null on the menu page, which only shows the card.
  final OrderCart? cart;
  final VoidCallback? onChanged;

  @override
  State<RewardBox> createState() => _RewardBoxState();
}

class _RewardBoxState extends State<RewardBox> {
  late final Future<RewardStatus?> _status = RewardPlan.of(widget.restaurant) == null
      ? Future.value()
      : RewardLookup.status(widget.restaurant);

  void _use(RewardPlan? p) {
    widget.cart?.reward = p;
    setState(() {});
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<RewardStatus?>(
    future: _status,
    builder: (context, snap) {
      final s = snap.data;
      if (snap.hasError || s == null) return const SizedBox.shrink();
      final cart = widget.cart;
      final used = cart?.reward != null;
      final off = used ? cart!.discount : 0.0;
      final plan = s.plan;
      final String title, line;
      if (used && off > 0) {
        title = trf('🎁 Reward card: you save {amount}', {'amount': Formatters.pkr(off)});
        line = plan.label;
      } else if (s.inUse) {
        title = tr('🎁 Your reward is already on another order');
        line = tr('It counts once that order is delivered.');
      } else if (s.isFull) {
        title = trf('🎁 Your reward is ready: {reward}', {'reward': plan.label});
        line = cart == null ? tr('Use it in your cart.') : tr('Use it on this order, or keep it for a bigger one.');
      } else {
        title = trf('🎁 Reward card: {n} of {total} orders', {'n': s.stamps, 'total': plan.orders});
        line = trf('After {total} delivered orders you get {reward} on one order.', {
          'total': plan.orders,
          'reward': plan.label,
        });
      }
      final ready = used || s.canUse;
      return Container(
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 8, 10),
        decoration: BoxDecoration(
          color: ready ? RiderColors.onlineContainer(context) : AppColors.surfaceVariant,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: TextStyle(height: 1.3, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  const SizedBox(height: 2),
                  Text(line, style: TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textSecondary)),
                  if (!s.isFull) ...[
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: s.stamps / plan.orders,
                        minHeight: 8,
                        color: AppColors.primary,
                        backgroundColor: AppColors.outline,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (cart != null && ready) ...[
              const SizedBox(width: 8),
              // Long in Urdu: it wraps instead of pushing the text out.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 104),
                child: TextButton(
                  onPressed: () => _use(used ? null : plan),
                  child: OneLineText(used ? tr('Remove') : tr('Use')),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
