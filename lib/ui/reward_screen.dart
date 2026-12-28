import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/reward_cards.dart';
import 'form_widgets.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner: a reward card for customers who order again and again.
class RewardScreen extends StatefulWidget {
  const RewardScreen({super.key, required this.restaurant, this.save});

  final Restaurant restaurant;

  /// Saves the card (tests pass their own).
  final Future<void> Function(RewardPlan?)? save;

  /// True when something was saved ([r] is changed too).
  static Future<bool?> open(BuildContext context, Restaurant r) =>
      Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => RewardScreen(restaurant: r)));

  @override
  State<RewardScreen> createState() => _RewardScreenState();
}

class _RewardScreenState extends State<RewardScreen> {
  late final RewardPlan? _before = RewardPlan.of(widget.restaurant);
  late bool _on = _before != null;
  late final _orders = TextEditingController(text: '${_before?.orders ?? 10}');
  late final _percent = TextEditingController(text: '${_before?.percent ?? 20}');
  late final _most = TextEditingController(
    text: _before == null ? '300' : (_before.most == null ? '' : _before.most!.toStringAsFixed(0)),
  );
  Set<RewardField> _errors = {};
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_orders, _percent, _most]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final errors = _on ? RewardPlan.validate(_orders.text, _percent.text, _most.text) : <RewardField>{};
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      toast(context, tr(fixFieldsMessage));
      return;
    }
    final plan = !_on
        ? null
        : RewardPlan(
            orders: int.parse(_orders.text.trim()),
            percent: int.parse(_percent.text.trim()),
            most: double.tryParse(_most.text.trim()),
          );
    setState(() => _busy = true);
    try {
      await (widget.save ?? (p) => RewardCards.savePlan(widget.restaurant.restaurantId, p))(plan);
      widget.restaurant
        ..rewardOrders = plan?.orders
        ..rewardPercent = plan?.percent
        ..rewardMax = plan?.most;
      if (!mounted) return;
      toast(context, plan == null ? tr('The reward card is off.') : tr('Saved. Customers can see the reward card now.'));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? err(RewardField f, String text) => _errors.contains(f) ? text : null;
    final muted = TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary);
    return Scaffold(
      appBar: GradientAppBar(title: Text(tr('Reward card'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          const Text('🎁', textAlign: TextAlign.center, style: TextStyle(fontSize: 44)),
          const SizedBox(height: 8),
          Text(
            tr('Customers who order often get a discount from you. Each order you mark delivered adds one to their card.'),
            textAlign: TextAlign.center,
            style: TextStyle(height: 1.4, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Offer a reward card')),
            value: _on,
            onChanged: _busy ? null : (v) => setState(() => _on = v),
          ),
          if (_on) ...[
            const SizedBox(height: 8),
            FormTextField(
              controller: _orders,
              label: tr('Orders needed'),
              keyboard: TextInputType.number,
              inputFormatters: digitsOnly,
              error: err(RewardField.orders, tr('Enter a number from 2 to 50')),
            ),
            FormTextField(
              controller: _percent,
              label: tr('Discount in percent'),
              keyboard: TextInputType.number,
              inputFormatters: digitsOnly,
              error: err(RewardField.percent, tr('Enter a number from 1 to 90')),
            ),
            FormTextField(
              controller: _most,
              label: tr('Most it can take off (Rs., optional)'),
              keyboard: TextInputType.number,
              inputFormatters: digitsOnly,
              error: err(RewardField.most, tr('Enter an amount from Rs. 1 to Rs. 5,000')),
            ),
            Text(
              tr(
                'Orders count from now on. The discount is on the food, not on delivery charges, and can’t be used '
                'together with a promo code. When you change the number of orders, cards that customers have already '
                'started follow the new number.',
              ),
              style: muted,
            ),
          ] else if (_before != null)
            Text(tr('Customers can’t use their cards while it is off. Their orders stay counted.'), style: muted),
          const SizedBox(height: 20),
          FilledButton(onPressed: _busy ? null : _save, child: OneLineText(_busy ? tr('Saving…') : tr('Save'))),
        ],
      ),
    );
  }
}
