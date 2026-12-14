import 'package:material_ui/material_ui.dart';

import '../repositories/order_cart.dart';
import '../utils/formatters.dart';
import 'menu_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// "Cart" tab: every restaurant the user has added dishes from, with item count and total.
/// Tapping one opens that restaurant's menu with the "Your order" sheet, where the order is sent
/// on WhatsApp. Nothing is ordered or paid inside the app.
class CartTab extends StatelessWidget {
  const CartTab({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: OrderCarts.instance,
    builder: (context, _) {
      final carts = OrderCarts.instance.activeCarts;
      if (carts.isEmpty) {
        return StateMessage(
          icon: Icons.shopping_cart_outlined,
          title: 'Your cart is empty',
          body: 'Open a restaurant\'s menu and tap Add on the dishes you want. Your order shows up here.',
          action: 'Browse restaurants',
          onAction: () => Shell.goTo(context, ShellTab.home),
        );
      }
      return ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text('Your orders, ready to send on WhatsApp', style: TextStyle(color: AppColors.textSecondary)),
          ),
          for (final cart in carts)
            Card(
              margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
              child: ListTile(
                leading: const GradientIconCircle(Icons.restaurant),
                title: Text(cart.restaurantName ?? 'Restaurant', style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(cartSummary(cart.count, cart.total)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => MenuScreen.open(context, cart.restaurantId, openOrder: true),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Text(
              'Carts stay on this phone until you close the app. Nothing is ordered until you send it on WhatsApp.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          ),
        ],
      );
    },
  );
}

/// "3 items · Rs. 2,360".
String cartSummary(int count, double total) => '$count item${count == 1 ? '' : 's'} · ${Formatters.pkr(total)}';
