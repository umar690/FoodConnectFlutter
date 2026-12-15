import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/utils/rider_safety.dart';

void main() {
  group('RiderSafety', () {
    test('report id and reasons', () {
      expect(RiderSafety.reportId('r1', 'u9'), 'r1_u9');
      expect(RiderSafety.isValidReason('advance_payment'), isTrue);
      expect(RiderSafety.isValidReason('other'), isTrue);
      expect(RiderSafety.isValidReason('spam'), isFalse);
      expect(RiderSafety.isValidReason(null), isFalse);
    });

    test('three reports hide a rider', () {
      expect(RiderSafety.hidesRider(1), isFalse);
      expect(RiderSafety.hidesRider(2), isFalse);
      expect(RiderSafety.hidesRider(3), isTrue);
      expect(RiderSafety.hidesRider(7), isTrue);
    });

    test('new until five ratings', () {
      expect(RiderSafety.isNewRider(0), isTrue);
      expect(RiderSafety.isNewRider(4), isTrue);
      expect(RiderSafety.isNewRider(5), isFalse);
    });

    test('pickup codes are four digits', () {
      for (var i = 0; i < 500; i++) {
        final code = RiderSafety.newPickupCode();
        expect(RiderSafety.isValidPickupCode(code), isTrue, reason: code);
      }
      expect(RiderSafety.isValidPickupCode('0123'), isFalse);
      expect(RiderSafety.isValidPickupCode('12345'), isFalse);
      expect(RiderSafety.isValidPickupCode(null), isFalse);
    });

    test('number plates', () {
      expect(RiderSafety.normalizePlate('leb 1234'), 'LEB-1234');
      expect(RiderSafety.normalizePlate('LEB1234'), 'LEB-1234');
      expect(RiderSafety.normalizePlate(' LEB-1234 '), 'LEB-1234');
      expect(RiderSafety.normalizePlate('BWP 12 345'), 'BWP-12-345');
      expect(RiderSafety.normalizePlate(''), isNull);
      expect(RiderSafety.normalizePlate('AB'), isNull);
      expect(RiderSafety.normalizePlate('LEB#1234'), isNull);
      expect(RiderSafety.normalizePlate('ABCDEFGHIJ1234567'), isNull);
      expect(RiderSafety.plateRequired('Motorcycle'), isTrue);
      expect(RiderSafety.plateRequired('Bicycle'), isFalse);
    });
  });
}
