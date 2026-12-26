import 'package:shared_preferences/shared_preferences.dart';

import '../utils/phone_utils.dart';

/// The name, phone and delivery address a customer typed in "Your order", kept on this phone only
/// so the next order is filled in for them. Sent with an order to that restaurant, nowhere else.
class CustomerContact {
  const CustomerContact({this.name = '', this.phone = '', this.address = ''});

  final String name;
  final String phone;
  final String address;

  static const _kName = 'customer_contact.name';
  static const _kPhone = 'customer_contact.phone';
  static const _kAddress = 'customer_contact.address';

  static Future<CustomerContact> load() async {
    final p = await SharedPreferences.getInstance();
    return CustomerContact(
      name: p.getString(_kName) ?? '',
      phone: p.getString(_kPhone) ?? '',
      address: p.getString(_kAddress) ?? '',
    );
  }

  Future<void> save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kName, name.trim());
    await p.setString(_kPhone, phone.trim());
    await p.setString(_kAddress, address.trim());
  }

  static Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    for (final k in [_kName, _kPhone, _kAddress]) {
      await p.remove(k);
    }
  }

  /// At least two letters.
  static bool isValidName(String? name) {
    final t = name?.trim() ?? '';
    return RegExp(r'\p{L}', unicode: true).allMatches(t).length >= 2 && t.length <= 60;
  }

  /// A Pakistani or international number the restaurant can call.
  static bool isValidPhone(String? phone) => PhoneUtils.toE164(phone) != null;

  /// Saved values first; empty ones are filled from the account profile.
  CustomerContact withProfile({String? name, String? phone, String? address}) => CustomerContact(
    name: this.name.isEmpty ? (name ?? '').trim() : this.name,
    phone: this.phone.isEmpty ? (phone ?? '').trim() : this.phone,
    address: this.address.isEmpty ? (address ?? '').trim() : this.address,
  );
}
