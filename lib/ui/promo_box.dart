import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/order_cart.dart';
import '../repositories/promo_codes.dart';
import '../utils/formatters.dart';
import 'app_sounds.dart';
import 'rider_dialogs.dart';
import 'theme.dart';

/// Looks codes up; tests replace it.
class PromoLookup {
  PromoLookup._();

  static Future<PromoCode?> Function(String restaurantId, String code) find = PromoCodes.find;
  static Future<List<PromoCode>> Function(Restaurant r) public = PromoCodes.public;
  static Future<bool> Function(String restaurantId, String code, String? phone) used = PromoCodes.used;
}

/// A restaurant's public promo codes as small tickets; nothing at all when it has none.
class PromoTickets extends StatefulWidget {
  const PromoTickets({super.key, required this.restaurant, required this.onPick, this.codes});

  final Restaurant restaurant;
  final ValueChanged<PromoCode> onPick;

  /// The codes when they are loaded already; otherwise it loads them itself.
  final Future<List<PromoCode>>? codes;

  @override
  State<PromoTickets> createState() => _PromoTicketsState();
}

class _PromoTicketsState extends State<PromoTickets> {
  late final Future<List<PromoCode>> _codes = widget.codes ?? PromoLookup.public(widget.restaurant);

  @override
  Widget build(BuildContext context) => FutureBuilder<List<PromoCode>>(
    future: _codes,
    builder: (context, snap) {
      final list = snap.data ?? const <PromoCode>[];
      if (list.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [for (final p in list) PromoTicket(promo: p, onTap: () => widget.onPick(p))],
        ),
      );
    },
  );
}

/// One public code; a tap uses it.
class PromoTicket extends StatelessWidget {
  const PromoTicket({super.key, required this.promo, required this.onTap});

  final PromoCode promo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: AppColors.primaryContainer,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Row(
            children: [
              Icon(Icons.local_offer, size: 20, color: AppColors.primaryDark),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trf('{discount} with code {code}', {'discount': promo.label, 'code': promo.code}),
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                    ),
                    if (promo.terms.isNotEmpty)
                      Text(promo.terms, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              // Long in Urdu: it wraps instead of pushing the offer out.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 84),
                child: Text(
                  tr('Use'),
                  textAlign: TextAlign.center,
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The cart's promo code: type one or tap a public one, then see what it takes off.
class PromoBox extends StatefulWidget {
  const PromoBox({super.key, required this.restaurant, required this.cart, required this.onChanged, this.phone});

  final Restaurant restaurant;
  final OrderCart cart;

  /// The number typed in the cart, for codes that work once per customer.
  final String Function()? phone;

  /// The code was added or removed: the totals changed.
  final VoidCallback onChanged;

  /// Why the code can't be used, or null when it can. An order that is only too small keeps the code.
  static String? problem(PromoCode? p, double subtotal, DateTime now) => switch (p?.stateFor(subtotal, now)) {
    null || PromoState.off => tr('This restaurant has no such code. Check the spelling.'),
    PromoState.ended => tr('This code has ended.'),
    PromoState.belowMinimum || PromoState.ok => null,
  };

  static String get usedAlready => tr('You’ve used this code already. It works once for each customer.');

  @override
  State<PromoBox> createState() => _PromoBoxState();
}

class _PromoBoxState extends State<PromoBox> {
  final _text = TextEditingController();
  bool _open = false, _checking = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _apply(String typed) async {
    if (_checking) return;
    final code = PromoCode.normalize(typed);
    if (!PromoCode.isValidCode(code)) {
      setState(() => _error = tr('Type the code, for example EID20'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _checking = true;
      _error = null;
    });
    PromoCode? found;
    String? error;
    try {
      found = await PromoLookup.find(widget.restaurant.restaurantId, code);
      error = PromoBox.problem(found, widget.cart.total, DateTime.now());
      if (error == null &&
          found!.oncePerCustomer &&
          await PromoLookup.used(widget.restaurant.restaurantId, code, widget.phone?.call())) {
        error = PromoBox.usedAlready;
      }
    } catch (_) {
      error = tr('Couldn’t check the code. Check your internet and try again.');
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _error = error;
    });
    if (error == null) {
      widget.cart.promo = found;
      _text.clear();
      if (widget.cart.discount > 0) unawaited(AppSounds.success());
      widget.onChanged();
    }
  }

  void _remove() {
    widget.cart.promo = null;
    setState(() => _open = false);
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.cart.promo;
    if (p != null) return _applied(p);
    if (!_open) {
      return InkWell(
        onTap: () => setState(() => _open = true),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              Icon(Icons.local_offer_outlined, size: 20, color: AppColors.primaryDark),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  tr('Have a promo code?'),
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                ),
              ),
              Icon(Icons.expand_more, color: AppColors.primaryDark),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 6),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: TextField(
                controller: _text,
                enabled: !_checking,
                maxLength: PromoCode.maxCode + 4,
                textCapitalization: TextCapitalization.characters,
                autocorrect: false,
                enableSuggestions: false,
                inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\n'))],
                textInputAction: TextInputAction.done,
                onSubmitted: _apply,
                onChanged: (_) => _error == null ? null : setState(() => _error = null),
                decoration: InputDecoration(
                  labelText: tr('Promo code'),
                  counterText: '',
                  errorText: _error,
                  errorMaxLines: 3,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(84, 48)),
                onPressed: _checking ? null : () => _apply(_text.text),
                child: OneLineText(_checking ? tr('Checking…') : tr('Apply')),
              ),
            ),
          ],
        ),
        PromoTickets(restaurant: widget.restaurant, onPick: (p) => _apply(p.code)),
      ],
    );
  }

  Widget _applied(PromoCode p) {
    final total = widget.cart.total, off = widget.cart.discount;
    final missing = p.minOrder - total;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 4, 8),
      decoration: BoxDecoration(
        color: off > 0 ? RiderColors.onlineContainer(context) : AppColors.surfaceVariant,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              off > 0
                  ? trf('🎉 {code}: you save {amount}', {'code': p.code, 'amount': Formatters.pkr(off)})
                  : missing > 0
                  ? trf('Add {amount} more to use {code} ({discount})', {
                      'amount': Formatters.pkr(missing),
                      'code': p.code,
                      'discount': p.label,
                    })
                  : trf('{code} can’t be used on this order.', {'code': p.code}),
              style: TextStyle(height: 1.35, fontWeight: off > 0 ? FontWeight.bold : FontWeight.normal),
            ),
          ),
          TextButton(onPressed: _remove, child: OneLineText(tr('Remove'))),
        ],
      ),
    );
  }
}
