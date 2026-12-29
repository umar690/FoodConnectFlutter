import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/order_requests.dart';

/// The periods a restaurant can see its sales for.
enum SalesPeriod { today, yesterday, week, month, lastMonth, custom }

/// A restaurant's sales in a period. Only orders marked delivered count as sales, so the total is
/// money for food that was really handed over; orders still being prepared are shown apart.
class SalesReport {
  SalesReport(Iterable<OrderRequest> all) : orders = _newestFirst(all) {
    for (final o in orders) {
      if (o.isDelivered) {
        completed.add(o);
        sales += o.total;
        discounts += o.discount;
      } else if (o.isDeclined || o.isCancelled || o.isNotTaken) {
        cancelled.add(o);
        cancelledValue += o.total;
        if (o.isCancelled) byCustomer++;
        if (o.isNotTaken) notTaken++;
      } else if (o.isWaiting) {
        unanswered++;
      } else {
        inProgress++;
        inProgressValue += o.total;
      }
    }
  }

  /// The longest period, in days: each day is one question to the server.
  static const maxDays = 92;

  static const _pakistan = Duration(hours: 5);

  /// All of the period's orders, newest first.
  final List<OrderRequest> orders;
  final completed = <OrderRequest>[];

  /// Declined by the restaurant, taken back by the customer, or not taken when it was made.
  final cancelled = <OrderRequest>[];
  double sales = 0;
  double discounts = 0;
  double cancelledValue = 0;
  int byCustomer = 0;
  int notTaken = 0;
  int unanswered = 0;
  int inProgress = 0;
  double inProgressValue = 0;

  /// Every dish of the completed orders and how many were sold, most first.
  late final List<(String, int)> dishes = _dishes(completed);

  static List<(String, int)> _dishes(Iterable<OrderRequest> orders) {
    final sold = <String, int>{}, names = <String, String>{};
    for (final o in orders) {
      for (final line in o.lines) {
        final (name, n) = OrderRequests.parseLine(line);
        if (name.isEmpty) continue;
        final key = name.toLowerCase();
        names.putIfAbsent(key, () => name);
        sold[key] = (sold[key] ?? 0) + n;
      }
    }
    final sorted = sold.entries.toList()
      ..sort((a, b) => b.value != a.value ? b.value.compareTo(a.value) : a.key.compareTo(b.key));
    return [for (final e in sorted) (names[e.key]!, e.value)];
  }

  /// How many dishes each list shows.
  static const shownDishes = 5;

  List<(String, int)> get best => dishes.take(shownDishes).toList();

  /// The ones that sold least, least first; never a dish that is also among the best.
  List<(String, int)> get least {
    final rest = dishes.skip(shownDishes).toList();
    return rest.reversed.take(shownDishes).toList();
  }

  /// The names on [menu] nobody got in a completed order, in any size.
  List<String> notSold(Iterable<MenuItem> menu) {
    final sold = [for (final (name, _) in dishes) name.toLowerCase()];
    final out = <String>{};
    for (final m in menu) {
      final name = (m.itemName ?? '').trim();
      final key = name.toLowerCase();
      if (name.isEmpty || sold.any((s) => s == key || s.startsWith('$key ('))) continue;
      out.add(name);
    }
    return out.toList();
  }

  int get byRestaurant => cancelled.length - byCustomer - notTaken;
  double get average => completed.isEmpty ? 0 : sales / completed.length;

  static List<OrderRequest> _newestFirst(Iterable<OrderRequest> all) {
    int at(OrderRequest r) => r.createdAt?.millisecondsSinceEpoch ?? 1 << 52;
    return all.toList()..sort((a, b) => at(b).compareTo(at(a)));
  }

  /// The date in Pakistan at [t].
  static DateTime dateOf(DateTime t) {
    final p = t.toUtc().add(_pakistan);
    return DateTime.utc(p.year, p.month, p.day);
  }

  /// First and last day of [period]; [custom] is what the owner picked.
  static (DateTime, DateTime) range(SalesPeriod period, DateTime now, {(DateTime, DateTime)? custom}) {
    final today = dateOf(now);
    DateTime back(int days) => today.subtract(Duration(days: days));
    return switch (period) {
      SalesPeriod.today => (today, today),
      SalesPeriod.yesterday => (back(1), back(1)),
      SalesPeriod.week => (back(6), today),
      SalesPeriod.month => (DateTime.utc(today.year, today.month), today),
      SalesPeriod.lastMonth => (DateTime.utc(today.year, today.month - 1), DateTime.utc(today.year, today.month, 0)),
      SalesPeriod.custom => custom ?? (today, today),
    };
  }

  /// The day keys ("20261221") from [first] to [last], at most [maxDays].
  static List<String> days(DateTime first, DateTime last) {
    final a = DateTime.utc(first.year, first.month, first.day), b = DateTime.utc(last.year, last.month, last.day);
    final n = (b.difference(a).inDays + 1).clamp(0, maxDays);
    return [for (var i = 0; i < n; i++) _iso(a.add(Duration(days: i))).replaceAll('-', '')];
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _iso(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

  /// "27/12/2026".
  static String dayText(DateTime d) => '${d.day}/${d.month}/${d.year}';

  /// "27/12/2026 14:05" in Pakistan, or nothing when the server hasn't stamped it yet.
  static String timeText(DateTime? t) {
    if (t == null) return '';
    final p = t.toUtc().add(_pakistan);
    return '${dayText(p)} ${_two(p.hour)}:${_two(p.minute)}';
  }

  static String statusText(OrderRequest o) => switch (o.status) {
    OrderRequests.statusSent => tr('No answer'),
    OrderRequests.statusConfirmed => tr('Preparing'),
    OrderRequests.statusReady => tr('Ready'),
    OrderRequests.statusDelivered => tr('Completed'),
    OrderRequests.statusCancelled => tr('Cancelled by customer'),
    OrderRequests.statusNotTaken => [tr('Not taken'), OrderRequests.notTakenLabel(o.notTakenReason)].join(': '),
    _ => [tr('Declined by restaurant'), ?OrderRequests.declineLabel(o.declineReason)].join(': '),
  };

  /// "Sales-HFC-2026-12-01-to-2026-12-27.csv".
  static String fileName(String restaurant, DateTime first, DateTime last) {
    final name = restaurant.replaceAll(RegExp('[^A-Za-z0-9]+'), '-').replaceAll(RegExp(r'^-+|-+$'), '');
    return 'Sales-${name.isEmpty ? '' : '$name-'}${_iso(first)}${first == last ? '' : '-to-${_iso(last)}'}.csv';
  }

  /// One cell. Text typed by a customer never starts a formula in Excel.
  static String cell(Object? value) {
    if (value is num) return value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(2);
    var s = (value ?? '').toString();
    if (s.startsWith(RegExp(r'[=+\-@\t\r]'))) s = "'$s";
    return s.contains(RegExp('[",\r\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  /// The file for Excel or Google Sheets: the totals, then one row for each order. Customers' names,
  /// phone numbers and addresses are left out, because the file is made to be passed on.
  String csv(String restaurant, DateTime first, DateTime last) {
    final rows = <List<Object?>>[
      [tr('Restaurant'), restaurant],
      [tr('Period'), first == last ? dayText(first) : '${dayText(first)} – ${dayText(last)}'],
      [tr('Total sales (Rs.)'), sales],
      [tr('Completed orders'), completed.length],
      [tr('Cancelled orders'), cancelled.length],
      [tr('Declined by restaurant'), byRestaurant],
      [tr('Cancelled by customer'), byCustomer],
      [tr('Not taken by customer'), notTaken],
      [tr('Discounts given (Rs.)'), discounts],
      [tr('Still in progress'), inProgress],
      [tr('No answer'), unanswered],
      [],
      [
        tr('Date and time'),
        tr('Order code'),
        tr('Status'),
        tr('Items'),
        tr('Subtotal'),
        tr('Discount'),
        tr('Promo code'),
        tr('Total'),
        tr('Type'),
        tr('Rider'),
        tr('Delivery (Rs.)'),
      ],
      for (final o in orders)
        [
          timeText(o.createdAt),
          o.pickupCode,
          statusText(o),
          o.lines.join('; '),
          o.subtotal,
          o.discount,
          o.promoCode,
          o.total,
          // A cancelled order's address is gone.
          o.isCancelled ? '' : (o.isDelivery ? tr('Delivery') : tr('Pick-up')),
          o.riderName,
          o.deliveryFee,
        ],
      if (dishes.isNotEmpty) ...[
        [],
        [tr('Dish'), tr('Sold')],
        for (final (name, n) in dishes) [name, n],
      ],
    ];
    // The mark at the start tells Excel the text is Unicode (for Urdu).
    return '\uFEFF${rows.map((r) => r.map(cell).join(',')).join('\r\n')}\r\n';
  }
}
