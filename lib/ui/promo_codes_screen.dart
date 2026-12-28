import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/promo_codes.dart';
import 'form_widgets.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner: their promo codes. Add one, change it, switch it off or delete it.
class PromoCodesScreen extends StatefulWidget {
  const PromoCodesScreen({super.key, required this.restaurant, this.codes});

  final Restaurant restaurant;

  /// The codes, followed live (tests pass their own).
  final Stream<List<PromoCode>>? codes;

  static Future<void> open(BuildContext context, Restaurant r) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => PromoCodesScreen(restaurant: r)));

  @override
  State<PromoCodesScreen> createState() => _PromoCodesScreenState();
}

class _PromoCodesScreenState extends State<PromoCodesScreen> {
  late Stream<List<PromoCode>> _codes = widget.codes ?? PromoCodes.watch(widget.restaurant.restaurantId);
  List<PromoCode> _list = const [];

  Future<void> _edit([PromoCode? p]) async {
    if (p == null && _list.length >= PromoCodes.maxCodes) {
      toast(context, trf('You can keep up to {n} codes. Delete an old one first.', {'n': PromoCodes.maxCodes}));
      return;
    }
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => PromoForm(restaurant: widget.restaurant, existing: p, taken: {for (final c in _list) c.code}),
      ),
    );
    if (saved == true && mounted) toast(context, tr('Code saved. Customers can use it now.'));
  }

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } catch (e) {
      if (mounted) await showSubmitError(context, e);
    }
  }

  Future<void> _delete(PromoCode p) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('Delete {code}?', {'code': p.code})),
        content: Text(tr('Customers can’t use it any more. Orders already sent keep their discount.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Delete'))),
        ],
      ),
    );
    if (yes == true) await _change(() => PromoCodes.delete(p));
  }

  Widget _card(PromoCode p) {
    final now = DateTime.now();
    final ended = p.endsAt != null && !now.isBefore(p.endsAt!);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _edit(p),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.code,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(p.label, style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
                    if (p.terms.isNotEmpty)
                      Text(p.terms, style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                    const SizedBox(height: 6),
                    Pill(
                      ended
                          ? tr('Ended')
                          : !p.isActive
                          ? tr('Switched off')
                          : p.isPublic
                          ? tr('Shown on your menu')
                          : tr('Only for people you tell'),
                    ),
                  ],
                ),
              ),
              Switch(
                value: p.isActive && !ended,
                onChanged: ended ? null : (on) => _change(() => PromoCodes.setActive(p, on)),
              ),
              IconButton(
                tooltip: tr('Delete'),
                onPressed: () => _delete(p),
                icon: Icon(Icons.delete_outline, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GradientAppBar(title: Text(tr('Promo codes'))),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _edit,
      icon: const Icon(Icons.add),
      label: OneLineText(tr('New code')),
    ),
    body: StreamBuilder<List<PromoCode>>(
      stream: _codes,
      builder: (context, snap) {
        if (snap.hasError) {
          return StateMessage.error(
            snap.error!,
            () => setState(() => _codes = PromoCodes.watch(widget.restaurant.restaurantId)),
          );
        }
        final list = snap.data;
        if (list == null) return const Skeleton(SkeletonKind.rows);
        _list = list;
        if (list.isEmpty) {
          return StateMessage(
            icon: Icons.local_offer_outlined,
            title: tr('No promo codes yet'),
            body: tr(
              'Make a code like EID20 and customers get a discount when they type it in their cart. You see the code '
              'and the discount on the order.',
            ),
            action: tr('New code'),
            onAction: _edit,
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            Text(
              tr('The discount is on the food, not on delivery charges. Tap a code to change it.'),
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 12),
            for (final p in list) _card(p),
          ],
        );
      },
    ),
  );
}

/// Add or change one code. The code itself can't be changed later: customers may already have it.
class PromoForm extends StatefulWidget {
  const PromoForm({super.key, required this.restaurant, this.existing, this.taken = const {}, this.save});

  final Restaurant restaurant;
  final PromoCode? existing;

  /// The restaurant's codes already in use.
  final Set<String> taken;

  /// Saves the code (tests pass their own).
  final Future<void> Function(PromoCode)? save;

  @override
  State<PromoForm> createState() => _PromoFormState();
}

class _PromoFormState extends State<PromoForm> {
  static String _number(double? v) => v == null || v == 0 ? '' : v.toStringAsFixed(0);

  late final _code = TextEditingController(text: widget.existing?.code);
  late final _value = TextEditingController(text: _number(widget.existing?.value));
  late final _least = TextEditingController(text: _number(widget.existing?.minOrder));
  late final _most = TextEditingController(text: _number(widget.existing?.maxDiscount));
  late bool _percent = widget.existing?.isPercent ?? true;
  late bool _public = widget.existing?.isPublic ?? true;
  late bool _once = widget.existing?.oncePerCustomer ?? false;
  late DateTime? _lastDay = widget.existing?.lastDay;
  Set<PromoField> _errors = {};
  bool _taken = false, _busy = false;

  @override
  void dispose() {
    for (final c in [_code, _value, _least, _most]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDay() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final d = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      initialDate: _lastDay == null || _lastDay!.isBefore(today) ? today : _lastDay!,
      helpText: tr('Last day of the code'),
    );
    if (d != null && mounted) setState(() => _lastDay = d);
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final code = PromoCode.normalize(_code.text);
    final errors = validatePromo(
      code: code,
      isPercent: _percent,
      value: _value.text,
      minOrder: _least.text,
      maxDiscount: _most.text,
    );
    final taken = widget.existing == null && widget.taken.contains(code);
    setState(() {
      _errors = errors;
      _taken = taken;
    });
    if (errors.isNotEmpty || taken) {
      toast(context, tr(fixFieldsMessage));
      return;
    }
    setState(() => _busy = true);
    try {
      await (widget.save ?? PromoCodes.save)(
        PromoCode(
          restaurantId: widget.restaurant.restaurantId,
          code: code,
          isPercent: _percent,
          value: double.parse(_value.text),
          minOrder: double.tryParse(_least.text) ?? 0,
          maxDiscount: _percent ? double.tryParse(_most.text) : null,
          endsAt: _lastDay == null ? null : PromoCode.endOfDay(_lastDay!),
          isActive: widget.existing?.isActive ?? true,
          isPublic: _public,
          oncePerCustomer: _once,
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    String? err(PromoField f, String text) => _errors.contains(f) ? text : null;
    final day = _lastDay;
    return Scaffold(
      appBar: GradientAppBar(title: Text(widget.existing == null ? tr('New promo code') : widget.existing!.code)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          FormTextField(
            controller: _code,
            label: tr('Code, for example EID20'),
            helper: tr('3 to 12 English letters and numbers'),
            capitalization: TextCapitalization.characters,
            readOnly: widget.existing != null,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
              LengthLimitingTextInputFormatter(PromoCode.maxCode),
            ],
            error: _taken
                ? tr('You already have this code. Open it to change it.')
                : err(PromoField.code, tr('Use 3 to 12 English letters and numbers')),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final (percent, label) in [(true, tr('Percent off')), (false, tr('Rupees off'))])
                ChoiceChip(
                  label: Text(label),
                  selected: _percent == percent,
                  onSelected: (_) => setState(() => _percent = percent),
                ),
            ],
          ),
          const SizedBox(height: 14),
          FormTextField(
            controller: _value,
            label: _percent ? tr('Discount in percent') : tr('Discount in rupees'),
            keyboard: TextInputType.number,
            inputFormatters: digitsOnly,
            error: err(
              PromoField.value,
              _percent ? tr('Enter a number from 1 to 90') : tr('Enter an amount from Rs. 1 to Rs. 5,000'),
            ),
          ),
          FormTextField(
            controller: _least,
            label: _percent ? tr('Smallest order (Rs., optional)') : tr('Smallest order (Rs.)'),
            keyboard: TextInputType.number,
            inputFormatters: digitsOnly,
            error: err(
              PromoField.minOrder,
              _percent ? tr('Enter an amount up to Rs. 100,000') : tr('It must be more than the discount'),
            ),
          ),
          if (_percent)
            FormTextField(
              controller: _most,
              label: tr('Most it can take off (Rs., optional)'),
              keyboard: TextInputType.number,
              inputFormatters: digitsOnly,
              error: err(PromoField.maxDiscount, tr('Enter an amount from Rs. 1 to Rs. 5,000')),
            ),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDay,
                  icon: const Icon(Icons.event_outlined, size: 18),
                  label: OneLineText(
                    day == null
                        ? tr('Last day (optional)')
                        : trf('Last day: {date}', {'date': '${day.day}/${day.month}/${day.year}'}),
                  ),
                ),
              ),
              if (day != null)
                IconButton(
                  tooltip: tr('Remove'),
                  onPressed: () => setState(() => _lastDay = null),
                  icon: const Icon(Icons.close),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Show it on my menu')),
            subtitle: Text(tr('Off: it only works for people you give the code to')),
            value: _public,
            onChanged: (v) => setState(() => _public = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Only once for each customer')),
            subtitle: Text(tr('Each phone number can use it for one order. Customers need the newest app.')),
            value: _once,
            onChanged: (v) => setState(() => _once = v),
          ),
          const SizedBox(height: 16),
          FilledButton(onPressed: _busy ? null : _save, child: OneLineText(_busy ? tr('Saving…') : tr('Save code'))),
        ],
      ),
    );
  }
}
