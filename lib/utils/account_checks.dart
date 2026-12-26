import '../l10n/app_language.dart';
import 'phone_utils.dart';

/// Checks for the account forms (restaurant owner, customer and administrator logins, profile). The
/// same rules as AccountChecks.java on Android. Each `...Error` returns the message to show under
/// the field, or null when the value is fine.
class AccountChecks {
  AccountChecks._();

  /// What Firebase accepts; logins made before the stronger rule below may have this few.
  static const minPassword = 6;

  /// New passwords need this many, and one of each kind in [passwordRules].
  static const minNewPassword = 8;

  /// Dots only between characters, no slash, a real domain with a letters-only ending.
  static final _email = RegExp(
    r"^[a-z0-9!#$%&'*+=?^_`{|}~-]+(\.[a-z0-9!#$%&'*+=?^_`{|}~-]+)*@([a-z0-9]([a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,}$",
  );

  static final _letter = RegExp(r'\p{L}', unicode: true);
  static final _digit = RegExp(r'\p{Nd}', unicode: true);
  static final _capital = RegExp(r'\p{Lu}', unicode: true);
  static final _small = RegExp(r'\p{Ll}', unicode: true);

  /// Not a letter, a number or a space.
  static final _special = RegExp(r'[^\p{L}\p{M}\p{N}\s]', unicode: true);
  static final _notLetterOrDigit = RegExp(r'[^\p{L}\p{N}]', unicode: true);

  /// Common misspellings of the big email services.
  static const _typos = {
    'gmial.com': 'gmail.com',
    'gmai.com': 'gmail.com',
    'gmal.com': 'gmail.com',
    'gmil.com': 'gmail.com',
    'gamil.com': 'gmail.com',
    'gnail.com': 'gmail.com',
    'gmaill.com': 'gmail.com',
    'gmail.co': 'gmail.com',
    'gmail.con': 'gmail.com',
    'gmail.cm': 'gmail.com',
    'gmail.om': 'gmail.com',
    'gmail.comm': 'gmail.com',
    'yaho.com': 'yahoo.com',
    'yahooo.com': 'yahoo.com',
    'yhoo.com': 'yahoo.com',
    'yahoo.con': 'yahoo.com',
    'hotmial.com': 'hotmail.com',
    'hotmal.com': 'hotmail.com',
    'hotmai.com': 'hotmail.com',
    'hotmail.con': 'hotmail.com',
    'outlok.com': 'outlook.com',
    'outloook.com': 'outlook.com',
    'outlook.con': 'outlook.com',
    'iclod.com': 'icloud.com',
    'icloud.con': 'icloud.com',
  };

  static const _easy = {
    'password1',
    'password12',
    'password123',
    'passw0rd',
    'qwerty12',
    'qwerty123',
    'abcd1234',
    'abc12345',
    '1234abcd',
    '12345678a',
    'a12345678',
    'admin123',
    'welcome1',
    'welcome123',
    'iloveyou1',
    'pakistan1',
    'pakistan12',
    'pakistan123',
    'pakistan786',
    'lahore123',
    'restaurant1',
    'restaurant123',
  };

  /// Lower-case, trimmed email, or null when blank.
  static String? normalizeEmail(String? email) {
    final e = email?.trim().toLowerCase();
    return e == null || e.isEmpty ? null : e;
  }

  static bool isValidEmail(String? email) {
    final e = normalizeEmail(email);
    return e != null && e.length <= 254 && e.indexOf('@') <= 64 && _email.hasMatch(e);
  }

  /// "ali@gmial.com" → "ali@gmail.com"; null when the ending isn't a known misspelling.
  static String? emailTypo(String? email) {
    final e = normalizeEmail(email);
    if (e == null) return null;
    final at = e.lastIndexOf('@');
    final fixed = at < 1 ? null : _typos[e.substring(at + 1)];
    return fixed == null ? null : '${e.substring(0, at)}@$fixed';
  }

  /// [isNew]: the email will be saved (sign-up, a restaurant's login), so a misspelling matters.
  static String? emailError(String? email, {bool isNew = false}) {
    if (!isValidEmail(email)) return tr('Enter a valid email address');
    final typo = isNew ? emailTypo(email) : null;
    return typo == null ? null : trf('Did you mean {email}?', {'email': typo});
  }

  /// For logging in: only what no existing password can be.
  static bool isPossiblePassword(String? p) => p != null && p.length >= minPassword;

  /// What a new password needs, and whether [p] has it (the list under the password box).
  static List<(String, bool)> passwordRules(String p) => [
    (trf('{n} or more characters', {'n': minNewPassword}), p.length >= minNewPassword),
    (tr('A capital and a small letter (A, a)'), _capital.hasMatch(p) && _small.hasMatch(p)),
    (tr('A number (0-9)'), _digit.hasMatch(p)),
    (tr('A special character (! @ # ?)'), _special.hasMatch(p)),
  ];

  static String? newPasswordError(String p, String? email) {
    if (p.length < minNewPassword) return trf('Password must be at least {n} characters', {'n': minNewPassword});
    if (p.trim() != p) return tr('The password can’t start or end with a space');
    if (passwordRules(p).any((r) => !r.$2)) {
      return tr('Use a capital letter, a small letter, a number and a special character like ! @ # ?');
    }
    // "Password@123" is as easy as "password123".
    final low = p.toLowerCase().replaceAll(_notLetterOrDigit, '');
    final name = normalizeEmail(email)?.split('@').first ?? '';
    if (_easy.contains(low) || low.split('').toSet().length < 4 || (name.length >= 4 && low.contains(name))) {
      return tr('This password is too easy to guess. Please choose another one.');
    }
    return null;
  }

  static String? repeatError(String p, String again) => p == again ? null : tr('The two passwords aren’t the same');

  /// A person's name; an empty one is fine unless [required]. A required one has no numbers in it.
  static String? nameError(String? name, {bool required = false}) {
    final n = name?.trim() ?? '';
    if (n.isEmpty) return required ? tr('Type your name') : null;
    if (required && _digit.hasMatch(n)) return tr('Use letters only in your name');
    return _letter.allMatches(n).length >= 2 ? null : tr('Enter a real name (2 letters or more)');
  }

  /// A mobile number: 11 digits starting with 03. An empty one is fine unless [required].
  static String? phoneError(String? phone, {bool required = false}) {
    final raw = phone?.trim() ?? '';
    if (raw.isEmpty) return required ? tr('Type your phone number') : null;
    if (PhoneUtils.toMobile(raw) != null) return null;
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length == 11 && digits.startsWith('0')
        ? tr('The mobile number must start with 03')
        : tr('The phone number must be 11 digits, like 03001234567');
  }

  /// A delivery address; an empty one is fine.
  static String? addressError(String? address) {
    final a = address?.trim() ?? '';
    return a.isEmpty || a.length >= 5 ? null : tr('Write the full address: house, street and area');
  }
}
