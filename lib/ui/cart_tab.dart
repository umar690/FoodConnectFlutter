import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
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
          title: tr('Your cart is empty'),
          body: tr("Open a restaurant's menu and tap Add on the dishes you want. Your order shows up here."),
          action: tr('Browse restaurants'),
          onAction: () => Shell.goTo(context, ShellTab.home),
        );
      }
      return ListView(
        padding: const EdgeInsets.symmetric(vertical: 12),
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(20, 4, 20, 8),
            child: Text(tr('Your orders, ready to send on WhatsApp'), style: TextStyle(color: AppColors.textSecondary)),
          ),
          for (final cart in carts)
            Card(
              margin: const EdgeInsetsDirectional.fromSTEB(16, 6, 16, 6),
              child: ListTile(
                leading: const GradientIconCircle(Icons.restaurant),
                title: Text(cart.restaurantName ?? tr('Restaurant'), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(cartSummary(cart.count, cart.total)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => MenuScreen.open(context, cart.restaurantId, openOrder: true),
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
    },
  );
}

/// "3 items · Rs. 2,360".
String cartSummary(int count, double total) =>
    trn(count, '1 item · {total}', '{n} items · {total}', {'total': Formatters.pkr(total)});
