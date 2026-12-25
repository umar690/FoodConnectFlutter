import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/order_cart.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import 'food_art.dart';
import 'menu_screen.dart';
import 'shell.dart';
import 'theme.dart';

/// "Cart" tab: every restaurant the user has added dishes from, with item count and total.
/// Tapping one opens that restaurant's menu with the cart page, where the order is sent
/// on WhatsApp. Nothing is ordered or paid inside the app.
class CartTab extends StatelessWidget {
  const CartTab({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    child: ColoredBox(
      color: AppColors.surface,
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: ListenableBuilder(
                listenable: SelectedCity.instance,
                builder: (context, _) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('All carts'),
                      style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                    ),
                    Text(
                      trf('Deliver in: {city}', {'city': SelectedCity.instance.city?.cityName ?? tr('All Cities')}),
                      style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
            ),
            Divider(height: 1, color: AppColors.outline),
            Expanded(
              child: ListenableBuilder(
                listenable: OrderCarts.instance,
                builder: (context, _) {
                  final carts = OrderCarts.instance.activeCarts;
                  return carts.isEmpty ? _empty(context) : _list(context, carts);
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _empty(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(32),
      child: Column(
        children: [
          const FoodArt(FoodArt.basket, size: 190),
          const SizedBox(height: 18),
          Text(
            tr('Hungry?'),
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 6),
          Text(
            tr('You haven’t added anything to your cart!'),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          FilledButton(
            style: gradientButtonStyle(AppGradients.button, minimumSize: const Size(120, 46)),
            onPressed: () => Shell.goTo(context, ShellTab.home),
            child: OneLineText(tr('Browse')),
          ),
        ],
      ),
    ),
  );

  Widget _list(BuildContext context, List<OrderCart> carts) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 12),
    children: [
      for (final cart in carts)
        Container(
          margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.outline),
            borderRadius: BorderRadius.circular(16),
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () => MenuScreen.open(context, cart.restaurantId, openOrder: true),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const GradientIconCircle(Icons.restaurant),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                cart.restaurantName ?? tr('Restaurant'),
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                cartSummary(cart.count, cart.total),
                                style: TextStyle(color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: AppColors.textSecondary),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      [for (final l in cart.lines) '${l.quantity} × ${l.item.itemName ?? ''}'].join('\n'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(height: 1.4, color: AppColors.textPrimary),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 0),
        child: Text(
          tr('Carts stay on this phone until you close the app. Nothing is ordered until you send it on WhatsApp.'),
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
      ),
    ],
  );
}

/// "3 items · Rs. 2,360".
String cartSummary(int count, double total) =>
    trn(count, '1 item · {total}', '{n} items · {total}', {'total': Formatters.pkr(total)});
