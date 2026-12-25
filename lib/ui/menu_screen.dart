import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/data_repository.dart';
import '../repositories/order_cart.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import 'order_sheet.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// A restaurant's full menu, grouped by section, with jump chips and contact buttons. When the
/// restaurant has WhatsApp, dishes can be added to an order cart that is sent as a WhatsApp message.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.restaurantId, this.highlightItemId, this.openOrder = false});

  final String restaurantId;

  /// Opened from a dish in search: scroll to it and highlight it.
  final String? highlightItemId;

  /// Opened from the Cart tab: show the "Your order" sheet straight away.
  final bool openOrder;

  static Future<void> open(BuildContext context, String restaurantId, {String? itemId, bool openOrder = false}) =>
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MenuScreen(restaurantId: restaurantId, highlightItemId: itemId, openOrder: openOrder),
        ),
      );

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late Future<(Restaurant?, List<MenuItem>)> _data;
  final _keys = <String, GlobalKey>{};
  bool _scrolledToItem = false;
  bool _orderOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _data = () async {
      final r = await RestaurantRepository.instance.restaurant(widget.restaurantId);
      if (r == null) return (null, const <MenuItem>[]);
      return (r, await MenuRepository.instance.menu(widget.restaurantId));
    }();
  }

  GlobalKey _key(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  void _scrollTo(String id) {
    final ctx = _keys[id]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.15);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Restaurant?, List<MenuItem>)>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(appBar: GradientAppBar(), body: StateMessage.error(snap.error!, () => setState(_load)));
        }
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(
            appBar: GradientAppBar(),
            body: const Skeleton(SkeletonKind.menu),
          );
        }
        final (r, items) = snap.data!;
        if (r == null) {
          return Scaffold(
            appBar: GradientAppBar(),
            body: StateMessage(
              icon: Icons.restaurant,
              title: tr('Restaurant not available'),
              body: tr('This restaurant may have been removed or is awaiting approval.'),
              action: tr('Back'),
              onAction: () => Navigator.pop(context),
            ),
          );
        }
        // The Add / - + buttons and the "View order" bar follow the cart.
        return ListenableBuilder(listenable: OrderCarts.instance, builder: (context, _) => _menu(r, items));
      },
    );
  }

  Widget _menu(Restaurant r, List<MenuItem> items) {
    final count = trn(items.length, '1 item', '{n} items');
    final sections = MenuRepository.groupByCategory(items);
    final canCall = notBlank(r.phoneNumber);
    final canChat = r.hasWhatsapp;
    // Order cart: pick dishes, then send them to the restaurant on WhatsApp. Needs WhatsApp.
    // The owner switched "Taking orders" off: no cart, just say so (calling still works).
    final cart = canChat && r.acceptingOrders
        ? (OrderCarts.instance.forRestaurant(r.restaurantId)..restaurantName = r.restaurantName)
        : null;
    final hasOrder = cart != null && !cart.isEmpty;
    if (!_scrolledToItem && widget.highlightItemId != null) {
      _scrolledToItem = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo('item:${widget.highlightItemId}'));
    }
    // Came from the Cart tab: show the order straight away (once).
    if (!_orderOpened && widget.openOrder && hasOrder && items.isNotEmpty) {
      _orderOpened = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showOrderSheet(context, r);
      });
    }
    return Scaffold(
      appBar: GradientAppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(r.restaurantName ?? tr('Food Menu')),
            Text(
              items.isEmpty
                  ? tr('Food Menu')
                  : '${r.menuIsSample ? tr('Sample menu · estimated prices') : tr('Food Menu')} · $count',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal),
            ),
          ],
        ),
      ),
      body: items.isEmpty
          ? StateMessage(
              icon: Icons.menu_book_outlined,
              title: tr('Food Menu'),
              body: tr('This restaurant hasn’t added its menu yet. Call or WhatsApp them to ask what’s available.'),
            )
          : Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: Row(
                    children: [
                      for (final s in sections.keys)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ActionChip(label: Text(s), onPressed: () => _scrollTo('section:$s')),
                        ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!r.acceptingOrders)
                          Container(
                            margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceVariant,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text(
                              trf(
                                '🔴 {restaurant} isn’t taking orders right now. You can still see the menu or call them.',
                                {'restaurant': r.restaurantName ?? ''},
                              ),
                              style: TextStyle(height: 1.35, color: AppColors.textPrimary),
                            ),
                          ),
                        if (r.menuIsSample)
                          Container(
                            margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.primaryContainer,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('Sample menu'),
                                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  trf(
                                    'These are typical items with estimated prices. {restaurant} hasn’t confirmed '
                                    'this menu yet, so please confirm items, prices and availability when you contact them.',
                                    {'restaurant': r.restaurantName},
                                  ),
                                ),
                              ],
                            ),
                          ),
                        for (final entry in sections.entries) ...[
                          Padding(
                            key: _key('section:${entry.key}'),
                            padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                            child: Text(
                              entry.key,
                              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                            ),
                          ),
                          for (final item in entry.value) _dish(r, item, cart),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: (canCall || canChat)
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // "View order · 3 items · Rs. 2,320" once something is in the cart.
                    if (hasOrder)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: FilledButton.icon(
                          onPressed: () => showOrderSheet(context, r),
                          icon: const Icon(Icons.shopping_cart),
                          label: OneLineText(
                            trn(cart.count, 'View order · 1 item · {total}', 'View order · {n} items · {total}', {
                              'total': Formatters.pkr(cart.total),
                            }),
                          ),
                        ),
                      ),
                    Row(
                      children: [
                        if (canCall)
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => Contact.dial(context, r.phoneNumber),
                              icon: const Icon(Icons.call),
                              label: OneLineText(tr('Call')),
                            ),
                          ),
                        // With an order, the general "Order Through WhatsApp" button would only confuse.
                        if (canCall && canChat && !hasOrder) const SizedBox(width: 8),
                        if (canChat && !hasOrder)
                          Expanded(
                            child: FilledButton.icon(
                              style: gradientButtonStyle(AppGradients.rider),
                              onPressed: () => Contact.whatsApp(context, r.whatsappNumber, Contact.restaurantMessage),
                              icon: const Icon(Icons.chat),
                              label: OneLineText(tr('Order on WhatsApp')),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            )
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Text(
                  tr('Contact number not available yet.'),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            ),
    );
  }

  /// One dish, with "Add" or the - quantity + stepper once it is in the cart. No cart controls
  /// without a cart (no WhatsApp), or for dishes a confirmed menu marks unavailable.
  Widget _dish(Restaurant r, MenuItem item, OrderCart? cart) {
    final highlighted = item.itemId == widget.highlightItemId;
    final tile = MenuItemTile(
      item,
      showAvailability: !r.menuIsSample,
      highlighted: highlighted,
      onAsk: r.hasWhatsapp
          ? () => Contact.whatsApp(context, r.whatsappNumber, Contact.itemMessage(item.itemName))
          : null,
    );
    final canAdd = cart != null && (r.menuIsSample || item.isAvailable);
    if (!canAdd) return KeyedSubtree(key: _key('item:${item.itemId}'), child: tile);
    final q = cart.quantity(item);
    return Container(
      key: _key('item:${item.itemId}'),
      color: highlighted ? AppColors.primaryContainer : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          tile,
          Padding(
            // Lined up under the dish name (16 padding + 64 photo + 12 gap).
            padding: const EdgeInsetsDirectional.fromSTEB(92, 0, 16, 10),
            child: q == 0
                ? Semantics(
                    label: trf('Add {item} to your order', {'item': item.itemName}),
                    child: OutlinedButton.icon(
                      onPressed: () => cart.change(item, 1),
                      icon: const Icon(Icons.add, size: 18),
                      label: OneLineText(tr('Add')),
                    ),
                  )
                : CartStepper(
                    quantity: q,
                    itemName: item.itemName,
                    onMinus: () => cart.change(item, -1),
                    onPlus: () => cart.change(item, 1),
                  ),
          ),
        ],
      ),
    );
  }
}
