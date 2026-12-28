import '../models/models.dart';
import 'formatters.dart';
import 'opening_hours.dart';
import 'phone_utils.dart';

/// Restaurant registration form fields (same checks as the Java app's RestaurantValidator).
enum RestaurantField {
  name, owner, city, area, address, category, phone, whatsapp,
  opening, closing, description, location, delivery, charges, minimum,
}

/// Fields of the dish editor.
enum ItemField { name, section, price }

/// Validation for the restaurant registration form and the dish editor.
/// A line of sizes or extras without a name or price, or two with the same name.
enum OptionProblem { incomplete, repeated }

class RestaurantValidator {
  RestaurantValidator._();

  static const maxDeliveryCharges = 5000.0;
  static const maxMinOrder = 20000.0;
  static const maxItemPrice = 100000.0;

  /// [delivery] is 'yes', 'no', or null when not chosen; [locationText] is coordinates or a
  /// Google Maps link containing them.
  static Set<RestaurantField> validate({
    String? name,
    String? owner,
    String? cityId,
    String? area,
    String? address,
    String? category,
    String? phone,
    String? whatsapp,
    String? opening,
    String? closing,
    String? description,
    String? locationText,
    String? delivery,
    String? chargesText,
    String? minimumText,
  }) {
    final errors = <RestaurantField>{};
    if (_len(name) < 2) errors.add(RestaurantField.name);
    if (_len(owner) < 3) errors.add(RestaurantField.owner);
    if (_len(cityId) == 0) errors.add(RestaurantField.city);
    if (_len(area) < 2) errors.add(RestaurantField.area);
    if (_len(address) < 5) errors.add(RestaurantField.address);
    if (_len(category) == 0) errors.add(RestaurantField.category);
    if (PhoneUtils.toInternationalDigits(phone) == null) errors.add(RestaurantField.phone);
    if (PhoneUtils.toInternationalDigits(whatsapp) == null) errors.add(RestaurantField.whatsapp);
    if (OpeningHours.parseMinutes(opening) < 0) errors.add(RestaurantField.opening);
    if (OpeningHours.parseMinutes(closing) < 0) errors.add(RestaurantField.closing);
    if (_len(description) < 10) errors.add(RestaurantField.description);
    if (LocationParser.parse(locationText) == null) errors.add(RestaurantField.location);
    if (delivery != 'yes' && delivery != 'no') errors.add(RestaurantField.delivery);
    if (delivery == 'yes' && _len(chargesText) > 0 && parseAmount(chargesText, maxDeliveryCharges) == null) {
      errors.add(RestaurantField.charges);
    }
    if (delivery == 'yes' && _len(minimumText) > 0 && parseAmount(minimumText, maxMinOrder) == null) {
      errors.add(RestaurantField.minimum);
    }
    return errors;
  }

  /// Administrator form: the same checks, but what the administrator doesn't know (owner,
  /// description, phone numbers, map location, hours, delivery) may stay empty.
  static Set<RestaurantField> validateAdmin({
    String? name,
    String? owner,
    String? cityId,
    String? area,
    String? address,
    String? category,
    String? phone,
    String? whatsapp,
    String? opening,
    String? closing,
    String? description,
    String? locationText,
    String? delivery,
    String? chargesText,
    String? minimumText,
  }) {
    final errors = validate(
        name: name, owner: owner, cityId: cityId, area: area, address: address, category: category,
        phone: phone, whatsapp: whatsapp, opening: opening, closing: closing, description: description,
        locationText: locationText, delivery: delivery, chargesText: chargesText,
        minimumText: minimumText);
    if (_len(owner) == 0) errors.remove(RestaurantField.owner);
    if (_len(description) == 0) errors.remove(RestaurantField.description);
    if (_len(phone) == 0) errors.remove(RestaurantField.phone);
    if (_len(whatsapp) == 0) errors.remove(RestaurantField.whatsapp);
    if (_len(locationText) == 0) errors.remove(RestaurantField.location);
    if (_len(opening) == 0 && _len(closing) == 0) {
      errors
        ..remove(RestaurantField.opening)
        ..remove(RestaurantField.closing);
    }
    if (delivery == null) errors.remove(RestaurantField.delivery);
    return errors;
  }

  /// The smallest delivery order, or null for none (empty or 0).
  static double? parseMinimum(String? text) {
    final v = parseAmount(text, maxMinOrder);
    return v == 0 ? null : v;
  }

  static Set<ItemField> validateItem(String? name, String? section, String? price) {
    final errors = <ItemField>{};
    if (_len(name) < 2) errors.add(ItemField.name);
    if (_len(section) < 2) errors.add(ItemField.section);
    final p = parseAmount(price, maxItemPrice);
    if (p == null || p <= 0) errors.add(ItemField.price);
    return errors;
  }

  /// The sizes or extras typed in the dish editor, as (name, price) lines; empty lines are left out.
  /// A size needs a price; an extra may be free (0 or no price).
  static (List<DishOption>, OptionProblem?) options(Iterable<(String, String)> rows, {required bool sizes}) {
    final out = <DishOption>[];
    final names = <String>{};
    for (final (rawName, rawPrice) in rows) {
      final name = rawName.replaceAll(',', ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
      if (name.isEmpty && rawPrice.trim().isEmpty) continue;
      final price = !sizes && rawPrice.trim().isEmpty ? 0.0 : parseAmount(rawPrice, maxItemPrice);
      if (name.isEmpty || price == null || (sizes && price <= 0)) return (out, OptionProblem.incomplete);
      if (!names.add(name.toLowerCase())) return (out, OptionProblem.repeated);
      out.add(DishOption(name, price));
    }
    return (out, null);
  }

  /// Amount in PKR from 0 to [max], or null if invalid or empty.
  static double? parseAmount(String? text, double max) {
    if (text == null || text.trim().isEmpty) return null;
    final v = double.tryParse(text.trim().replaceAll(',', ''));
    if (v == null || v.isNaN) return null;
    return v >= 0 && v <= max ? v : null;
  }
}

/// Rider registration form fields (same checks as the Java app's RiderValidator).
enum RiderField { name, phone, whatsapp, city, areas, vehicle, hours, charges, consent }

class RiderValidator {
  RiderValidator._();

  static const maxAreas = 15;
  static const maxCharges = 5000.0;

  static Set<RiderField> validate({
    String? name,
    String? phone,
    String? whatsapp,
    String? cityId,
    String? areasText,
    String? vehicle,
    String? hours,
    String? chargesText,
    required bool consent,
  }) {
    final errors = <RiderField>{};
    if (_len(name) < 3) errors.add(RiderField.name);
    if (PhoneUtils.toInternationalDigits(phone) == null) errors.add(RiderField.phone);
    if (PhoneUtils.toInternationalDigits(whatsapp) == null) errors.add(RiderField.whatsapp);
    if (_len(cityId) == 0) errors.add(RiderField.city);
    final areas = parseAreas(areasText);
    if (areas.isEmpty || areas.length > maxAreas) errors.add(RiderField.areas);
    if (_len(vehicle) == 0) errors.add(RiderField.vehicle);
    if (_len(hours) == 0) errors.add(RiderField.hours);
    if (_len(chargesText) > 0 && parseCharges(chargesText) == null) errors.add(RiderField.charges);
    if (!consent) errors.add(RiderField.consent);
    return errors;
  }

  /// "Model Town, Satellite Town\nMain Bazaar" → distinct trimmed areas, in order.
  static List<String> parseAreas(String? text) {
    final byKey = <String, String>{};
    for (final part in (text ?? '').split(RegExp(r'[,\n;]'))) {
      final area = part.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (area.isEmpty) continue;
      byKey.putIfAbsent(area.toLowerCase(), () => area);
    }
    return byKey.values.toList();
  }

  /// Delivery charges in PKR (0–5000), or null if not a valid amount.
  static double? parseCharges(String? text) {
    if (_len(text) == 0) return null;
    final v = double.tryParse(text!.trim());
    if (v == null || v.isNaN) return null;
    return v >= 0 && v <= maxCharges ? v : null;
  }
}

int _len(String? s) => s == null ? 0 : s.trim().length;
