import '../l10n/app_language.dart';

/// How the customer says they will pay the restaurant. The app only passes it on: no money moves in
/// the app. The ids are saved with the order (same list as firestore.rules and the Android app).
class Payment {
  Payment._();

  static const cash = 'cash';
  static const easypaisa = 'easypaisa';
  static const jazzcash = 'jazzcash';
  static const all = [cash, easypaisa, jazzcash];

  static String label(String id) => switch (id) {
    easypaisa => 'Easypaisa',
    jazzcash => 'JazzCash',
    _ => tr('Cash'),
  };

  /// "Payment: Cash", or null for an order without one (from an older version of the app).
  static String? line(String? id) => all.contains(id) ? trf('Payment: {method}', {'method': label(id!)}) : null;

  /// What the customer should know before choosing.
  static String advice(String id, {required bool delivery}) => id == cash
      ? (delivery ? tr('Pay when your food arrives.') : tr('Pay when you collect your food.'))
      : trf(
          'Ask the restaurant for its {method} number on WhatsApp, and pay only after it confirms your order. '
          'Never send money to a rider in advance.',
          {'method': label(id)},
        );
}
