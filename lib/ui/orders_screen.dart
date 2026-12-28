import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/user_profile.dart';
import '../repositories/account_repository.dart';
import '../utils/formatters.dart';
import 'cart_refresh.dart';
import 'account_widgets.dart';
import 'menu_screen.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// "My orders": the orders the logged-in customer sent on WhatsApp, newest first, with
/// "Order again" (puts the same dishes back in the cart). The app never knows whether the restaurant
/// accepted an order; this is just what was sent.
class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const OrdersScreen()));

  /// "Just now", "5 min ago", "3 hours ago", "2 days ago" or the date.
  static String when(DateTime? sentAt, DateTime now) {
    if (sentAt == null) return tr('Just now');
    final d = now.difference(sentAt);
    if (d.inMinutes < 1) return tr('Just now');
    if (d.inMinutes < 60) return trf('{n} min ago', {'n': d.inMinutes});
    if (d.inHours < 24) return trn(d.inHours, '1 hour ago', '{n} hours ago');
    if (d.inDays < 7) return trn(d.inDays, '1 day ago', '{n} days ago');
    return '${sentAt.day}/${sentAt.month}/${sentAt.year}';
  }

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  late Future<List<PastOrder>> _orders;

  @override
  void initState() {
    super.initState();
    _orders = AccountRepository.instance.getOrders();
  }

  void _reload() => setState(() => _orders = AccountRepository.instance.getOrders());

  Future<void> _open(PastOrder o) async {
    final body = StringBuffer();
    for (final line in o.lines) {
      body.writeln('• $line');
    }
    if (o.total > 0) body.write('\n${trf('Total: {amount}', {'amount': Formatters.pkr(o.total)})}');
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(o.restaurantName),
        content: SingleChildScrollView(child: Text(body.toString().trim())),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Close'))),
          if (o.restaurantId != null)
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                MenuScreen.open(context, o.restaurantId!, orderAgain: o.lines);
              },
              child: OneLineText(tr('Order again')),
            ),
        ],
      ),
    );
  }

  Future<void> _delete(PastOrder o) async {
    try {
      await AccountRepository.instance.deleteOrder(o.orderId);
      _reload();
    } catch (e) {
      if (mounted) showAccountSnack(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GradientAppBar(title: Text(tr('My orders'))),
        body: FutureBuilder<List<PastOrder>>(
          future: _orders,
          builder: (context, snap) {
            if (snap.hasError) {
              return StateMessage(
                icon: Icons.cloud_off,
                title: tr('Couldn’t load your orders'),
                body: tr('Please check your internet connection and try again.'),
                action: tr('Try again'),
                onAction: _reload,
              );
            }
            if (snap.connectionState != ConnectionState.done) {
              return const Skeleton(SkeletonKind.rows);
            }
            final orders = snap.data!;
            if (orders.isEmpty) {
              return StateMessage(
                icon: Icons.receipt_long_outlined,
                title: tr('No orders yet'),
                body: tr('Orders you send to a restaurant on WhatsApp while logged in will appear here.'),
              );
            }
            final now = DateTime.now();
            return CartRefresh(
              onRefresh: () async {
                _reload();
                await _orders.catchError((Object _) => <PastOrder>[]);
              },
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 8),
                itemCount: orders.length,
                itemBuilder: (context, i) {
                  final o = orders[i];
                  final whenText = OrdersScreen.when(o.sentAt, now);
                  return Card(
                    margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primaryContainer,
                        child: Text(o.restaurantName.isEmpty ? '?' : o.restaurantName[0].toUpperCase(),
                            style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.bold)),
                      ),
                      title: Text(o.restaurantName, style: const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(
                        '${o.total > 0 ? '$whenText · ${Formatters.pkr(o.total)}' : whenText}\n${o.summary}',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      isThreeLine: true,
                      trailing: IconButton(
                        tooltip: tr('Delete'),
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(o),
                      ),
                      onTap: () => _open(o),
                    ),
                  );
                },
              ),
            );
          },
        ),
      );
}
