import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../notifications/app_notifications.dart';
import '../repositories/account_repository.dart';
import '../repositories/last_order.dart';
import '../repositories/order_cart.dart';
import '../repositories/order_requests.dart';
import '../utils/contact.dart';
import 'theme.dart';
import 'widgets.dart';

/// For a customer who changed their mind. The app can't see whether they pressed Send in WhatsApp,
/// so it asks when they come back; and an order can be cancelled until the restaurant confirms it.
class OrderCancel {
  OrderCancel._();

  /// Takes an order back on the server (replaced in tests).
  @visibleForTesting
  static Future<CancelResult> Function(String id, {bool keepRecord}) takeBackOnServer = OrderRequests.cancel;

  /// Opens WhatsApp again with the last order's message, or null (the app was closed since).
  static Future<bool> Function()? reopen;

  static bool _asking = false;

  /// "Did you send your order?", once the customer is back from WhatsApp.
  static Future<void> askIfSent(BuildContext context) async {
    if (_asking) return;
    _asking = true;
    try {
      await LastOrder.instance.load();
      final o = LastOrder.instance.recent(DateTime.now());
      if (o == null || !LastOrder.instance.shouldAskSent || !context.mounted) return;
      final again = reopen;
      final answer = await showDialog<_Sent>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            icon: const ExcludeSemantics(child: Text('🧾', style: TextStyle(fontSize: 34))),
            title: Text(tr('Did you send your order?')),
            content: Text(
              trf('Your order for {restaurant} only counts if you pressed Send in WhatsApp.', {'restaurant': _name(o)}),
            ),
            actionsAlignment: MainAxisAlignment.center,
            actions: [
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    onPressed: () => Navigator.pop(ctx, _Sent.yes),
                    child: OneLineText(tr('Yes, I sent it')),
                  ),
                  const SizedBox(height: 4),
                  if (again != null)
                    FilledButton.tonal(
                      onPressed: () => Navigator.pop(ctx, _Sent.again),
                      child: OneLineText(tr('Open WhatsApp again')),
                    ),
                  TextButton(
                    onPressed: () => Navigator.pop(ctx, _Sent.no),
                    child: OneLineText(tr('No, I changed my mind')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      // A newer order meanwhile: this answer isn't about it.
      if (LastOrder.instance.recent(DateTime.now())?.sentAt != o.sentAt) return;
      switch (answer) {
        case _Sent.yes:
          await LastOrder.instance.confirmSent();
        case _Sent.again:
          unawaited(again!());
        case _Sent.no:
          if (context.mounted) await _remove(context, o);
        case null:
          break;
      }
    } finally {
      _asking = false;
    }
  }

  /// "Cancel order" on the order card. The restaurant may have the WhatsApp message, so it's told
  /// there too.
  static Future<void> cancel(BuildContext context, LastOrderRecord o) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Cancel this order?')),
        content: Text(
          tr(
            'It’s removed from the app. WhatsApp then opens with a short message for the restaurant: '
            'press Send so they know.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Keep order'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Cancel order'))),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final time = MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay.fromDateTime(o.sentAt),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    // The card (and its context) goes away with the order.
    final app = Navigator.of(context, rootNavigator: true).context;
    // It was sent, so the restaurant keeps a record without the customer's details.
    if (await _remove(app, o, keepRecord: true) && app.mounted && (o.whatsapp ?? '').trim().isNotEmpty) {
      await Contact.whatsApp(app, o.whatsapp, message(time, o.pickupCode));
    }
  }

  /// What the restaurant gets on WhatsApp.
  static String message(String time, String? code) =>
      trf('Assalam-o-Alaikum, please cancel my order sent on City Food Cart at {time}.', {'time': time}) +
      (code == null ? '' : ' ${trf('Pickup code: {code}', {'code': code})}');

  /// Removes the order everywhere the app put it. False when the restaurant had confirmed it, or
  /// the server couldn't be reached (then nothing is removed, and the customer is told).
  static Future<bool> _remove(BuildContext context, LastOrderRecord o, {bool keepRecord = false}) async {
    final id = LastOrder.instance.requestId;
    final result = id == null ? CancelResult.removed : await takeBackOnServer(id, keepRecord: keepRecord);
    switch (result) {
      case CancelResult.confirmed:
        await LastOrder.instance.confirmSent();
        if (context.mounted) await _tellConfirmed(context, o);
        return false;
      case CancelResult.failed:
        if (context.mounted) {
          toast(context, tr('Couldn’t cancel the order. Check your internet and try again, or call the restaurant.'));
        }
        return false;
      case CancelResult.removed:
        final historyId = LastOrder.instance.historyId;
        await LastOrder.instance.remove();
        reopen = null;
        await AppNotifications.instance.cancelOrderReminder();
        if (historyId != null) {
          unawaited(
            AccountRepository.instance
                .deleteOrder(historyId)
                .catchError((Object e) => debugPrint('Cancelled order in history: $e')),
          );
        }
        if (context.mounted) {
          final inCart = !OrderCarts.instance.forRestaurant(o.restaurantId).isEmpty;
          toast(context, inCart ? tr('Order cancelled. Your food is still in the cart.') : tr('Order cancelled.'));
        }
        return true;
    }
  }

  static Future<void> _tellConfirmed(BuildContext context, LastOrderRecord o) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(tr('Already confirmed')),
      content: Text(
        trf('{restaurant} has confirmed this order and may be cooking it. Please call them to cancel.', {
          'restaurant': _name(o),
        }),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK'))),
        if ((o.phone ?? '').trim().isNotEmpty)
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Contact.dial(context, o.phone);
            },
            child: OneLineText(tr('Call')),
          ),
      ],
    ),
  );

  /// An order removed while it was still being saved: takes it back once it has arrived.
  static Future<void> takeBack(String id) async {
    for (var attempt = 0; attempt < 4; attempt++) {
      if (await takeBackOnServer(id) != CancelResult.failed) return;
      await Future<void>.delayed(Duration(seconds: 3 * (attempt + 1)));
    }
  }

  static String _name(LastOrderRecord o) => o.restaurantName.isEmpty ? tr('the restaurant') : o.restaurantName;
}

enum _Sent { yes, again, no }
