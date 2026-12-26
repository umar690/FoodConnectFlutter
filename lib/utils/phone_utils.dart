import 'package:flutter/services.dart';

/// Pakistani phone number handling.
class PhoneUtils {
  PhoneUtils._();

  /// Any common Pakistani format → international digits without "+":
  /// "0300-1234567", "+92 300 1234567", "0092 300 1234567", "3001234567" → "923001234567".
  /// Landlines such as "042-35712345" → "924235712345". Null if not a valid Pakistani number.
  static String? toInternationalDigits(String? raw) {
    if (raw == null) return null;
    var digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0092')) digits = digits.substring(2);
    if (digits.startsWith('92')) {
      return digits.length >= 11 && digits.length <= 13 ? digits : null;
    }
    if (digits.startsWith('0')) {
      final rest = digits.substring(1);
      return rest.length >= 9 && rest.length <= 11 ? '92$rest' : null;
    }
    if (digits.length == 10 && digits.startsWith('3')) return '92$digits';
    return null;
  }

  /// "+923001234567" for tel: links, or null if invalid.
  static String? toE164(String? raw) {
    final d = toInternationalDigits(raw);
    return d == null ? null : '+$d';
  }

  /// A mobile number the way people write it, 11 digits: "0300-1234567" and "+92 300 1234567" →
  /// "03001234567". Null for anything else (too short, too long, a landline).
  static String? toMobile(String? raw) {
    final digits = _local(raw ?? '');
    return RegExp(r'^03[0-9]{9}$').hasMatch(digits) ? digits : null;
  }

  /// Only the digits, with Pakistan's code ("+92", "0092") written as 0.
  static String _local(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0092')) return '0${digits.substring(4)}';
    if (digits.startsWith('92') && (digits.length >= 12 || raw.trimLeft().startsWith('+'))) {
      return '0${digits.substring(2)}';
    }
    return digits;
  }
}

/// Keeps a mobile number box to 11 digits; a pasted "+92 300 1234567" becomes "03001234567".
class MobileNumberFormatter extends TextInputFormatter {
  const MobileNumberFormatter();

  static const length = 11;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var text = PhoneUtils._local(newValue.text);
    // "+92" being typed: kept until the rest is there.
    if (newValue.text.trim() == '+' || newValue.text.trim() == '+9') return newValue;
    if (text.length > length) text = text.substring(0, length);
    if (text == newValue.text) return newValue;
    final end = newValue.selection.end;
    final before = end < 0 || end >= newValue.text.length
        ? text.length
        : newValue.text.substring(0, end).replaceAll(RegExp(r'[^0-9]'), '').length.clamp(0, text.length);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: before));
  }
}
