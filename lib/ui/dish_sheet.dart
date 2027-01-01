import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../repositories/order_cart.dart';
import '../utils/contact.dart';
import '../utils/food_pictures.dart';
import '../utils/formatters.dart';
import 'favorite_button.dart';
import 'food_picture.dart';
import 'theme.dart';
import 'widgets.dart';

/// One dish in a sheet: large photo, price, description, a few other dishes of the restaurant to
/// tick, and the quantity with "Add to cart". Without a [cart] (the restaurant can't take orders in
/// the app, or the dish isn't available) it only shows the dish.
Future<void> showDishSheet(
  BuildContext context, {
  required Restaurant restaurant,
  required MenuItem item,
  required List<MenuItem> menu,
  OrderCart? cart,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  clipBehavior: Clip.antiAlias,
  shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
  builder: (_) =>
      _DishSheet(restaurant: restaurant, item: item, others: otherDishes(item, menu, restaurant), cart: cart),
);

/// Up to four other dishes to offer with [item]: from the other parts of the menu first (a drink
/// with a burger), in menu order; only dishes that can be ordered with one tap: they have a price
/// and no sizes to choose from.
List<MenuItem> otherDishes(MenuItem item, List<MenuItem> menu, Restaurant r, {int limit = 4}) {
  final can = [
    for (final m in menu)
      if (m.itemId != item.itemId && m.itemName != item.itemName && m.price > 0 && m.sizes.isEmpty && (r.menuIsSample || m.isAvailable)) m,
  ];
  final seen = <String>{};
  // One from each other section, then the rest.
  final first = [
    for (final m in can)
      if (m.category != item.category && seen.add(m.category ?? '')) m,
  ];
  return [...first, ...can.where((m) => !first.contains(m))].take(limit).toList();
}

class _DishSheet extends StatefulWidget {
  const _DishSheet({required this.restaurant, required this.item, required this.others, this.cart});

  final Restaurant restaurant;
  final MenuItem item;
  final List<MenuItem> others;
  final OrderCart? cart;

  @override
  State<_DishSheet> createState() => _DishSheetState();
}

class _DishSheetState extends State<_DishSheet> {
  // A dish with sizes or extras is always added as another one: it may be wanted differently.
  late final int _before = widget.item.hasChoices ? 0 : widget.cart?.quantity(widget.item) ?? 0;
  late int _quantity = _before == 0 ? 1 : _before;

  /// Other dishes ticked under "Add something more?".
  final _others = <MenuItem>{};

  late DishOption? _size = widget.item.sizes.length == 1 ? widget.item.sizes.first : null;
  final _extras = <DishOption>{};

  bool get _needsSize => widget.item.sizes.isNotEmpty && _size == null;

  /// The dish as picked so far.
  MenuItem get _chosen => widget.item.hasChoices ? widget.item.chosen(size: _size, extras: _extras) : widget.item;

  double get _total => _chosen.price * _quantity + _others.fold(0.0, (t, e) => t + e.price);

  void _done() {
    final cart = widget.cart!;
    if (widget.item.hasChoices) {
      cart.change(_chosen, _quantity);
    } else {
      cart.setQuantity(widget.item, _quantity);
    }
    for (final e in _others) {
      cart.change(e, 1);
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final r = widget.restaurant;
    final photo = notBlank(item.imageUrl);
    return Material(
      color: AppColors.surface,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    alignment: Alignment.topCenter,
                    children: [
                      SizedBox(
                        height: 260,
                        width: double.infinity,
                        child: GestureDetector(
                          onTap: photo ? () => showImage(context, item.imageUrl!, item.itemName) : null,
                          child: DishPicture(item, sayItsSample: true),
                        ),
                      ),
                      Container(
                        margin: const EdgeInsets.only(top: 10),
                        width: 44,
                        height: 5,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(3),
                          boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 4)],
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.itemName ?? '',
                                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                              ),
                            ),
                            if (item.itemId.isNotEmpty)
                              FavoriteButton(
                                type: Favorite.typeDish,
                                itemId: item.itemId,
                                name: item.itemName,
                                subtitle: r.restaurantName,
                                restaurantId: r.restaurantId,
                                color: AppColors.primary,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              _needsSize || widget.cart == null ? Formatters.dishPrice(item) : Formatters.pkr(_chosen.price),
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                            ),
                            if (item.saving > 0) OldPrice(item, big: true),
                            if (r.menuIsSample)
                              Pill(tr('Estimated price'))
                            else if (!item.isAvailable)
                              Pill(tr('Not available')),
                          ],
                        ),
                        if (item.isDeal) ...[
                          const SizedBox(height: 14),
                          Text(tr('What’s in this deal'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                          for (final d in item.dealItems)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Text('${d.quantity} × ${d.name}', style: const TextStyle(fontSize: 15)),
                            ),
                        ],
                        if (notBlank(item.description) && item.description != item.dealText) ...[
                          const SizedBox(height: 12),
                          Text(
                            item.description!,
                            style: TextStyle(fontSize: 15, height: 1.45, color: AppColors.textSecondary),
                          ),
                        ],
                        if (r.hasWhatsapp)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: TextButton.icon(
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.zero,
                                foregroundColor: AppColors.secondary,
                              ),
                              onPressed: () =>
                                  Contact.whatsApp(context, r.whatsappNumber, Contact.itemMessage(item.itemName)),
                              icon: const Icon(Icons.chat_outlined, size: 18),
                              label: OneLineText(tr('Ask about this dish')),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (item.sizes.isNotEmpty) _sizes(),
                  if (item.extras.isNotEmpty) _extrasList(),
                  if (widget.cart != null && widget.others.isNotEmpty) _more(),
                ],
              ),
            ),
          ),
          if (widget.cart != null) _bottom(),
          if (widget.cart == null) SizedBox(height: MediaQuery.paddingOf(context).bottom + 8),
        ],
      ),
    );
  }

  Widget _more() => Container(
    color: AppColors.surfaceVariant,
    padding: const EdgeInsets.fromLTRB(20, 18, 12, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                tr('Add something more?'),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
            ),
            Pill(tr('Optional'), background: AppColors.outline, color: AppColors.textPrimary),
            const SizedBox(width: 8),
          ],
        ),
        const SizedBox(height: 2),
        Text(tr('Other dishes from this restaurant'), style: TextStyle(color: AppColors.textSecondary)),
        const SizedBox(height: 6),
        for (final e in widget.others)
          MergeSemantics(
            child: InkWell(
              onTap: () => _tick(e),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(width: 54, height: 54, child: DishPicture(e)),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(e.itemName ?? '', style: TextStyle(color: AppColors.textPrimary)),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '+${Formatters.pkr(e.price)}',
                      style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                    ),
                    Checkbox(value: _others.contains(e), onChanged: (_) => _tick(e)),
                  ],
                ),
              ),
            ),
          ),
      ],
    ),
  );

  void _tick(MenuItem e) => setState(() => _others.remove(e) ? null : _others.add(e));

  Widget _choiceTitle(String title, String tag, {bool strong = false}) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
        ),
      ),
      Pill(
        tag,
        background: strong ? AppColors.primaryContainer : AppColors.outline,
        color: strong ? AppColors.primaryDark : AppColors.textPrimary,
      ),
    ],
  );

  /// One size or extra: its name, its price and whether it's picked.
  Widget _choice(String name, String price, bool on, {required bool one, required VoidCallback pick}) => Semantics(
    inMutuallyExclusiveGroup: one,
    checked: on,
    child: InkWell(
      onTap: widget.cart == null ? null : pick,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            if (widget.cart != null) ...[
              Icon(
                on
                    ? (one ? Icons.radio_button_checked : Icons.check_circle)
                    : (one ? Icons.radio_button_off : Icons.circle_outlined),
                color: on ? AppColors.primary : AppColors.textSecondary,
              ),
              const SizedBox(width: 14),
            ],
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: on ? FontWeight.bold : FontWeight.normal,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Text(price, style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
          ],
        ),
      ),
    ),
  );

  Widget _sizes() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choiceTitle(tr('Choose a size'), tr('Required'), strong: true),
        const SizedBox(height: 4),
        for (final s in widget.item.sizes)
          _choice(s.name, Formatters.pkr(s.price), _size == s, one: true, pick: () => setState(() => _size = s)),
      ],
    ),
  );

  Widget _extrasList() => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _choiceTitle(tr('Extras'), tr('Optional')),
        const SizedBox(height: 4),
        for (final e in widget.item.extras)
          _choice(
            e.name,
            e.price > 0 ? '+${Formatters.pkr(e.price)}' : tr('Free'),
            _extras.contains(e),
            one: false,
            pick: () => setState(() => _extras.remove(e) ? null : _extras.add(e)),
          ),
      ],
    ),
  );


  Widget _bottom() {
    // In the cart already: going down to 0 takes it out.
    final least = _before > 0 ? 0 : 1;
    final label = _needsSize
        ? tr('Choose a size')
        : _quantity == 0
        ? tr('Remove from cart')
        : '${_before > 0 ? tr('Update cart') : tr('Add to cart')} · ${Formatters.pkr(_total)}';
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      padding: EdgeInsets.fromLTRB(16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
      child: Row(
        children: [
          RoundButton(
            icon: Icons.remove,
            tooltip: tr('Remove one'),
            onTap: _quantity <= least ? null : () => setState(() => _quantity--),
          ),
          SizedBox(
            width: 40,
            child: Text(
              '$_quantity',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
          ),
          RoundButton(
            icon: Icons.add,
            tooltip: tr('Add one more'),
            onTap: _quantity >= OrderCart.maxQuantity ? null : () => setState(() => _quantity++),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: FilledButton(
              style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(50)),
              onPressed: _needsSize ? null : _done,
              child: OneLineText(label),
            ),
          ),
        ],
      ),
    );
  }
}

/// A dish's own photo, or a sample photo of that kind of dish, filling the space it gets.
class DishPicture extends StatelessWidget {
  const DishPicture(this.item, {super.key, this.sayItsSample = false});

  final MenuItem item;

  /// Labels a sample photo (where it is shown large).
  final bool sayItsSample;

  @override
  Widget build(BuildContext context) {
    final sample = Stack(
      fit: StackFit.expand,
      children: [
        FoodPicture.fill(FoodPictures.forDish(item.dishName, item.category)),
        if (sayItsSample) const Align(alignment: AlignmentDirectional.bottomStart, child: SamplePhotoTag()),
      ],
    );
    if (!notBlank(item.imageUrl)) return sample;
    return Image.network(
      item.imageUrl!,
      fit: BoxFit.cover,
      width: double.infinity,
      height: double.infinity,
      errorBuilder: (_, _, _) => sample,
      loadingBuilder: (_, child, progress) => progress == null ? child : ColoredBox(color: AppColors.surfaceVariant),
    );
  }
}

/// A white circle with an icon: − and + beside a quantity, and the buttons over a cover photo.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.size = 42,
    this.shadow = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final double size;
  final bool shadow;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: Semantics(
      button: true,
      enabled: onTap != null,
      child: Material(
        color: AppColors.surface,
        elevation: shadow ? 3 : 0,
        shape: CircleBorder(
          side: shadow ? BorderSide.none : BorderSide(color: AppColors.textSecondary.withValues(alpha: .5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Icon(
              icon,
              size: size * .52,
              color: AppColors.textPrimary.withValues(alpha: onTap == null ? .3 : 1),
            ),
          ),
        ),
      ),
    ),
  );
}
