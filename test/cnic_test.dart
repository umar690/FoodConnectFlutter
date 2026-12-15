import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/utils/cnic.dart';

void main() {
  test('normalizes CNIC numbers', () {
    expect(Cnic.normalize('35202-1234567-1'), '35202-1234567-1');
    expect(Cnic.normalize('3520212345671'), '35202-1234567-1');
    expect(Cnic.normalize(' 35202 1234567 1 '), '35202-1234567-1');
  });

  test('rejects wrong CNIC numbers', () {
    expect(Cnic.normalize(null), isNull);
    expect(Cnic.normalize(''), isNull);
    expect(Cnic.normalize('35202-123456-1'), isNull);
    expect(Cnic.normalize('35202-12345678-1'), isNull);
    expect(Cnic.normalize('35202-12345a7-1'), isNull);
  });

  test('adds dashes while typing', () {
    expect(Cnic.formatTyping(''), '');
    expect(Cnic.formatTyping('35202'), '35202');
    expect(Cnic.formatTyping('352021'), '35202-1');
    expect(Cnic.formatTyping('352021234567'), '35202-1234567');
    expect(Cnic.formatTyping('3520212345671'), '35202-1234567-1');
    expect(Cnic.formatTyping('35202-1234567-19'), '35202-1234567-1');
    expect(Cnic.formatTyping('35202--12'), '35202-12');
  });

  test('checks father name and address', () {
    expect(Cnic.isValidFatherName('Muhammad Aslam'), isTrue);
    expect(Cnic.isValidFatherName('Al'), isFalse);
    expect(Cnic.isValidAddress('House 12, Street 4, Model Town, Hasilpur'), isTrue);
    expect(Cnic.isValidAddress('Hasilpur'), isFalse);
    expect(Cnic.isValidAddress('a' * 301), isFalse);
  });
}
