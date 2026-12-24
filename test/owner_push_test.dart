import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/notifications/order_alerts.dart';
import 'package:foodconnect_pakistan/notifications/owner_push.dart';
import 'package:foodconnect_pakistan/repositories/order_requests.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the alert server is told the order id only', () async {
    final calls = <http.Request>[];
    final client = MockClient((r) async {
      calls.add(r);
      return http.Response('{"ok":true}', 200);
    });
    await AlertServer.ping('AbCdEfGhIj1234567890', server: 'https://alerts.example', client: client);
    expect(calls.single.method, 'POST');
    expect(calls.single.url.host, 'alerts.example');
    expect(jsonDecode(calls.single.body), {'orderId': 'AbCdEfGhIj1234567890'});
  });

  test('no server set up, or one that fails, never stops the order', () async {
    var calls = 0;
    final client = MockClient((r) async {
      calls++;
      throw http.ClientException('offline');
    });
    await AlertServer.ping('id', server: '', client: client);
    expect(calls, 0);
    await AlertServer.ping('id', server: 'https://alerts.example', client: client);
    expect(calls, 1);
  });

  test('one registration per phone and restaurant, in the form the rules accept', () {
    final a = OwnerPush.newInstallId();
    expect(a, matches(r'^[a-z0-9]{20}$'));
    expect(OwnerPush.newInstallId(), isNot(a));
    expect(OwnerPush.deviceId(a, 'hasilpur-almaida'), '${a}_hasilpur-almaida');
  });

  test('without Firebase nothing is registered or thrown', () async {
    await OwnerPush.start();
    await OwnerPush.register(['r1']);
    await OwnerPush.settingChanged();
    await OwnerPush.unregister();
  });

  test('an order announced by push is not announced again', () async {
    expect(OwnerPush.isNewOrder({'type': 'newOrder'}), isTrue);
    expect(OwnerPush.isNewOrder({'type': 'news'}), isFalse);
    await OrderAlerts.markSeenIds(['a']);
    final orders = [OrderRequest(id: 'a'), OrderRequest(id: 'b')];
    expect(OrderAlerts.unknown(orders, await OrderAlerts.known()).map((o) => o.id), ['b']);
  });
}
