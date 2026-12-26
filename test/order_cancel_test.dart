import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/l10n/app_language.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/last_order.dart';
import 'package:foodconnect_pakistan/repositories/order_cart.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:foodconnect_pakistan/ui/home_tab.dart';
import 'package:foodconnect_pakistan/ui/order_cancel.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _karahi = MenuItem(itemId: 'k', restaurantId: 'r1', itemName: 'Karahi', price: 1500);

void main() {
  final last = LastOrder.instance;
  late DateTime sent;
  late List<String> takenBack;

  late List<bool> kept;

  void server(CancelResult result) => OrderCancel.takeBackOnServer = (id, {keepRecord = false}) async {
    takenBack.add(id);
    kept.add(keepRecord);
    return result;
  };

  Future<void> order({String? requestId = 'req1'}) async {
    SharedPreferences.setMockInitialValues({});
    takenBack = [];
    kept = [];
    sent = DateTime.now();
    final cart = OrderCarts.instance.forRestaurant('r1')..clear();
    cart.change(_karahi, 1);
    await last.save(
      restaurantId: 'r1',
      restaurantName: 'Tandoori House',
      whatsapp: '03001234567',
      phone: '0621234567',
      cartLines: cart.lines,
      total: cart.total,
      pickupCode: '4821',
      now: sent,
    );
    if (requestId != null) await last.setRequestId(sent, requestId);
  }

  tearDown(() {
    OrderCancel.takeBackOnServer = OrderRequests.cancel;
    OrderCancel.reopen = null;
    AppLanguage.instance.setForTest('en');
  });

  test('an order can be taken back until the restaurant confirms it', () {
    CancelResult at(String? s) => OrderRequests.cancelResultFor(s);
    expect(at('sent'), CancelResult.removed);
    expect(at('declined'), CancelResult.removed);
    expect(at('cancelled'), CancelResult.removed);
    expect(at(null), CancelResult.removed);
    for (final s in ['confirmed', 'ready', 'delivered']) {
      expect(at(s), CancelResult.confirmed, reason: s);
    }
  });

  test('asks until answered, not after the restaurant did, and forgets a removed order', () async {
    await order();
    expect(last.shouldAskSent, isTrue);
    await last.confirmSent();
    expect(last.shouldAskSent, isFalse);

    await order();
    await last.setNotifiedStatus('confirmed');
    expect(last.shouldAskSent, isFalse);

    await order();
    await last.setHistoryId(sent, 'h1');
    expect(last.historyId, 'h1');
    await last.remove();
    expect(last.current(DateTime.now()), isNull);
    expect(last.recent(DateTime.now()), isNull);
    expect(last.requestId, isNull);
    expect(last.pickupLine(DateTime.now()), isEmpty);
    expect(last.wasRemoved(sent), isTrue);
    final p = await SharedPreferences.getInstance();
    expect(p.getKeys().where((k) => k.startsWith('last_order.')), isEmpty);
  });

  test('the message for the restaurant names the order', () {
    expect(
      OrderCancel.message('1:00 PM', '4821'),
      'Assalam-o-Alaikum, please cancel my order sent on City Food Cart at 1:00 PM. Pickup code: 4821',
    );
  });

  testWidgets('Cancel order on the Home card, on a small phone with large text', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    server(CancelResult.removed);
    await tester.runAsync(order);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: const Scaffold(body: HomeTab()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.text('Cancel order'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Cancel order'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Cancel this order?'), findsOneWidget);
    await tester.tap(find.text('Keep order'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(takenBack, isEmpty);
    await tester.tap(find.text('Cancel order'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel order'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(takenBack, ['req1']);
    expect(kept, [true]); // the restaurant's sales report counts it
    expect(last.current(DateTime.now()), isNull);
    expect(find.text('Cancel order'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  });

  group('the question', () {
    Future<void> ask(WidgetTester tester) async {
      tester.view
        ..physicalSize = const Size(340, 640)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      late BuildContext context;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(c).copyWith(textScaler: const TextScaler.linear(1.4)),
            child: child!,
          ),
          home: Scaffold(
            body: Builder(
              builder: (c) {
                context = c;
                return const SizedBox();
              },
            ),
          ),
        ),
      );
      OrderCancel.askIfSent(context);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    testWidgets('Yes keeps the order and is not asked again', (tester) async {
      server(CancelResult.removed);
      await tester.runAsync(order);
      await ask(tester);
      expect(find.text('Open WhatsApp again'), findsNothing); // nothing to open: the app was closed since
      await tester.tap(find.text('Yes, I sent it'));
      await tester.pumpAndSettle();
      expect(takenBack, isEmpty);
      expect(last.current(DateTime.now()), isNotNull);
      await ask(tester);
      expect(find.text('Did you send your order?'), findsNothing);
    });

    testWidgets('No takes it back everywhere and keeps the cart', (tester) async {
      server(CancelResult.removed);
      await tester.runAsync(order);
      await ask(tester);
      await tester.tap(find.text('No, I changed my mind'));
      await tester.pumpAndSettle();
      expect(takenBack, ['req1']);
      expect(last.current(DateTime.now()), isNull);
      expect(OrderCarts.instance.forRestaurant('r1').isEmpty, isFalse);
      expect(find.text('Order cancelled. Your food is still in the cart.'), findsOneWidget);
    });

    testWidgets('WhatsApp-only restaurant: nothing to take back on the server', (tester) async {
      server(CancelResult.failed);
      await tester.runAsync(() => order(requestId: null));
      await ask(tester);
      await tester.tap(find.text('No, I changed my mind'));
      await tester.pumpAndSettle();
      expect(takenBack, isEmpty);
      expect(last.current(DateTime.now()), isNull);
    });

    testWidgets('already confirmed: the order stays, with a way to call', (tester) async {
      server(CancelResult.confirmed);
      await tester.runAsync(order);
      await ask(tester);
      await tester.tap(find.text('No, I changed my mind'));
      await tester.pumpAndSettle();
      expect(find.text('Already confirmed'), findsOneWidget);
      expect(find.text('Call'), findsOneWidget);
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();
      expect(last.current(DateTime.now()), isNotNull);
      expect(last.shouldAskSent, isFalse);
    });

    testWidgets('no internet: nothing is lost, and it asks again later', (tester) async {
      server(CancelResult.failed);
      await tester.runAsync(order);
      await ask(tester);
      await tester.tap(find.text('No, I changed my mind'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Couldn’t cancel the order'), findsOneWidget);
      expect(last.current(DateTime.now()), isNotNull);
      expect(last.shouldAskSent, isTrue);
    });

    testWidgets('fits a small phone in Urdu, and opens WhatsApp again', (tester) async {
      AppLanguage.instance.setForTest('ur');
      var opened = 0;
      OrderCancel.reopen = () async {
        opened++;
        return true;
      };
      await tester.runAsync(order);
      await ask(tester);
      await tester.tap(find.text('واٹس ایپ دوبارہ کھولیں'));
      await tester.pumpAndSettle();
      expect(opened, 1);
      expect(last.shouldAskSent, isTrue);
    });
  });
}
