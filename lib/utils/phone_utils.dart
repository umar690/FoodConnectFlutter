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
}
