import 'package:flutter/services.dart';

/// Pakistani CNIC numbers (13 digits, written 12345-1234567-1) for rider registration.
/// Same rules as the Android app's CnicUtils.
class Cnic {
  Cnic._();

  static const digits = 13;
  static const minAddress = 10;
  static const maxAddress = 300;
  static const maxName = 80;

  /// "12345-1234567-1", "1234512345671" or with spaces → "12345-1234567-1"; null if not 13 digits.
  static String? normalize(String? text) {
    if (text == null) return null;
    final d = text.replaceAll(RegExp(r'[\s-]'), '');
    if (!RegExp('^\\d{$digits}\$').hasMatch(d)) return null;
    return '${d.substring(0, 5)}-${d.substring(5, 12)}-${d.substring(12)}';
  }

  /// Dashes added as the user types: "3520212" → "35202-12". Non-digits are dropped.
  static String formatTyping(String? text) {
    var d = (text ?? '').replaceAll(RegExp(r'\D'), '');
    if (d.length > digits) d = d.substring(0, digits);
    final b = StringBuffer();
    for (var i = 0; i < d.length; i++) {
      if (i == 5 || i == 12) b.write('-');
      b.write(d[i]);
    }
    return b.toString();
  }

  static bool isValidFatherName(String? name) {
    final t = (name ?? '').trim();
    return t.length >= 3 && t.length <= maxName;
  }

  static bool isValidAddress(String? address) {
    final t = (address ?? '').trim();
    return t.length >= minAddress && t.length <= maxAddress;
  }
}

/// Keeps a CNIC field in the 12345-1234567-1 shape while typing.
class CnicInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = Cnic.formatTyping(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
