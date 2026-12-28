import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/sales_screen.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:foodconnect_pakistan/utils/sales_report.dart';
import 'package:material_ui/material_ui.dart';

OrderRequest _order(
  String id,
  String status,
  double total, {
  int hour = 9,
  double discount = 0,
  String? address,
  List<String> lines = const ['Zinger Burger × 2'],
}) => OrderRequest(
  id: id,
  status: status,
  total: total,
  discount: discount,
  promoCode: discount > 0 ? 'EID20' : null,
  pickupCode: '4821',
  lines: lines,
  createdAt: DateTime.utc(2026, 12, 27, hour),
  customerName: 'Ali Khan',
  customerPhone: '+923001234567',
  deliveryAddress: address,
);

final _orders = [
  _order('a', 'delivered', 900, discount: 100, address: 'Street 1'),
  _order('b', 'delivered', 500, hour: 11),
  _order('c', 'declined', 300, hour: 8),
  _order('d', 'cancelled', 200, hour: 7),
  _order('e', 'confirmed', 450, hour: 12),
  _order('f', 'ready', 50, hour: 6),
  _order('g', 'sent', 700, hour: 5),
];

void main() {
  tearDown(() => AppLanguage.instance.setForTest('en'));

  test('only delivered orders are sales; cancelled ones are counted apart', () {
    final s = SalesReport(_orders);
    expect(s.sales, 1400);
    expect(s.discounts, 100);
    expect(s.average, 700);
    expect(s.completed.map((o) => o.id), ['b', 'a']); // newest first
    expect(s.cancelled.map((o) => o.id), ['c', 'd']);
    expect((s.byRestaurant, s.byCustomer, s.cancelledValue), (1, 1, 500));
    expect((s.inProgress, s.inProgressValue, s.unanswered), (2, 500, 1));
    expect(SalesReport(const []).average, 0);
  });

  test('periods follow the date in Pakistan', () {
    // 20:30 UTC on 31 December is already 1 January in Pakistan.
    final now = DateTime.utc(2026, 12, 31, 20, 30);
    List<String> days(SalesPeriod p) {
      final (a, b) = SalesReport.range(p, now);
      return SalesReport.days(a, b);
    }

    expect(days(SalesPeriod.today), ['20270101']);
    expect(days(SalesPeriod.yesterday), ['20261231']);
    expect(days(SalesPeriod.week), OrderRequests.lastDays(now, 7).reversed);
    expect(days(SalesPeriod.month), ['20270101']);
    expect(days(SalesPeriod.lastMonth).length, 31);
    expect(days(SalesPeriod.lastMonth).first, '20261201');
    expect(days(SalesPeriod.lastMonth).last, '20261231');
    expect(SalesReport.days(DateTime.utc(2026), DateTime.utc(2027)).length, SalesReport.maxDays);
    expect(SalesReport.days(DateTime.utc(2027), DateTime.utc(2026)), isEmpty);
  });

  test('the file has the totals and every order, without customer details', () {
    final day = DateTime.utc(2026, 12, 27);
    final csv = SalesReport([
      ..._orders,
      _order('x', 'delivered', 99.5, hour: 13, lines: ['=HYPERLINK("http://x") × 1', 'Naan, plain × 2']),
    ]).csv('Al Maida, Pizza', day, day);
    expect(csv.codeUnitAt(0), 0xFEFF);
    final rows = csv.substring(1).split('\r\n');
    expect(rows[0], 'Restaurant,"Al Maida, Pizza"');
    expect(rows[1], 'Period,27/12/2026');
    expect(rows[2], 'Total sales (Rs.),1499.50');
    expect(rows[3], 'Completed orders,3');
    expect(rows[4], 'Cancelled orders,2');
    // Under the heading: eight orders, an empty line, the dishes with their heading, and the last line's end.
    final head = rows.indexWhere((r) => r.startsWith('Date and time'));
    expect(rows.length - head - 1, 8 + 1 + 4 + 1);
    // Never a formula; quotes and commas stay in one cell.
    expect(rows[head + 1], startsWith('27/12/2026 18:00,4821,Completed,"\'=HYPERLINK(""http://x"") × 1; Naan, plain × 2"'));
    expect(csv, contains('27/12/2026 14:00,4821,Completed,Zinger Burger × 2,1000,100,EID20,900,Delivery,'));
    expect(csv, contains('Cancelled by customer,Zinger Burger × 2,200,0,,200,,'));
    for (final private in ['Ali Khan', '3001234567', 'Street 1']) {
      expect(csv, isNot(contains(private)));
    }
  });

  test('file name', () {
    final a = DateTime.utc(2026, 12), b = DateTime.utc(2026, 12, 27);
    expect(SalesReport.fileName('HFC (Hasilpur)', a, b), 'Sales-HFC-Hasilpur-2026-12-01-to-2026-12-27.csv');
    expect(SalesReport.fileName('ہوٹل', b, b), 'Sales-2026-12-27.csv');
  });

  test('a cancelled order is finished, and loses the customer’s details', () {
    expect(OrderRequests.isFinished('cancelled'), isTrue);
    expect(OrderRequests.tabOf(_order('d', 'cancelled', 1), DateTime.utc(2026, 12, 27, 9)), OrderTab.done);
    expect(OrderRequests.personalFields, containsAll(['customerName', 'customerPhone', 'deliveryAddress', 'note']));
    final now = DateTime.utc(2026, 12, 27, 13);
    expect(OrderRequests.today(_orders, now).orders, 4); // cancelled and declined not among them
  });

  for (final (lang, scale) in [('en', 1.0), ('ur', 1.3)]) {
    testWidgets('the page fits a small phone and changes period ($lang)', (tester) async {
      AppLanguage.instance.setForTest(lang);
      tester.view
        ..physicalSize = const Size(320, 1500)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final asked = <List<String>>[];
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          builder: (c, child) => Directionality(
            textDirection: lang == 'ur' ? TextDirection.rtl : TextDirection.ltr,
            child: MediaQuery(
              data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
          ),
          home: SalesScreen(
            restaurant: Restaurant(restaurantId: 'r1', restaurantName: 'HFC'),
            now: DateTime.utc(2026, 12, 27, 13),
            load: (days) async {
              asked.add(days);
              return _orders;
            },
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      expect(find.text('Rs. 1,400'), findsOneWidget);
      await tester.ensureVisible(find.text(tr('Last 7 days')));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text(tr('Last 7 days')));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));
      expect(asked.map((d) => d.length), [1, 7]);
      expect(find.text(tr('Cancelled by customer')), findsOneWidget); // the count only
      await tester.tap(find.text(tr('Cancelled')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text(tr('Cancelled by customer')), findsNWidgets(2)); // and the order
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }

  testWidgets('no internet: says so, and can try again', (tester) async {
    var fail = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: SalesScreen(
          restaurant: Restaurant(restaurantId: 'r1', restaurantName: 'HFC'),
          now: DateTime.utc(2026, 12, 27, 13),
          load: (_) async => fail ? throw StateError('offline') : <OrderRequest>[],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Couldn’t load your sales'), findsOneWidget);
    fail = false;
    await tester.tap(find.text('Try again'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Rs. 0'), findsWidgets);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  });
}
