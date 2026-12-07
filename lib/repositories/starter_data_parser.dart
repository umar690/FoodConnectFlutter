import 'dart:convert';

import '../models/models.dart';

/// Parsed assets/starter_data.json.
class StarterData {
  final List<Restaurant> restaurants;

  /// Menu items per restaurantId, in file order.
  final Map<String, List<MenuItem>> menus;

  StarterData(this.restaurants, this.menus);
}

/// Parses the bundled starter data (the Hasilpur restaurants and their sample menus).
/// Each restaurant has its own "menu" array or names a shared "menuTemplate"; missing values
/// fall back to the "defaults" object.
class StarterDataParser {
  StarterDataParser._();

  static StarterData parse(String json) {
    final root = jsonDecode(json) as Map<String, dynamic>;
    final defaults = (root['defaults'] as Map?)?.cast<String, dynamic>() ?? {};
    final templates = (root['menuTemplates'] as Map?)?.cast<String, dynamic>() ?? {};
    final defaultCreatedAt = _date(_str(defaults, 'createdAt'));
    final restaurants = <Restaurant>[];
    final menus = <String, List<MenuItem>>{};

    final list = root['restaurants'] as List;
    for (var i = 0; i < list.length; i++) {
      final o = (list[i] as Map).cast<String, dynamic>();
      final id = _str(o, 'restaurantId');
      if (id == null) throw FormatException('Restaurant #${i + 1} has no restaurantId');
      restaurants.add(Restaurant(
        restaurantId: id,
        restaurantName: _str(o, 'restaurantName') ?? id,
        ownerName: _str(o, 'ownerName'),
        cityId: _str(o, 'cityId') ?? _str(defaults, 'cityId'),
        cityName: _str(o, 'cityName') ?? _str(defaults, 'cityName'),
        area: _str(o, 'area'),
        address: _str(o, 'address'),
        category: _str(o, 'category'),
        description: _str(o, 'description'),
        phoneNumber: _str(o, 'phoneNumber'),
        whatsappNumber: _str(o, 'whatsappNumber'),
        openingTime: _str(o, 'openingTime'),
        closingTime: _str(o, 'closingTime'),
        deliveryAvailable: o['deliveryAvailable'] is bool ? o['deliveryAvailable'] as bool : null,
        deliveryCharges: (o['deliveryCharges'] as num?)?.toDouble(),
        logoUrl: _str(o, 'logoUrl'),
        coverImageUrl: _str(o, 'coverImageUrl'),
        latitude: (o['latitude'] as num?)?.toDouble() ?? 0,
        longitude: (o['longitude'] as num?)?.toDouble() ?? 0,
        approvalStatus: _str(o, 'approvalStatus') ?? _str(defaults, 'approvalStatus') ?? Restaurant.statusApproved,
        isFeatured: o['isFeatured'] == true,
        menuIsSample: o['menuIsSample'] is bool ? o['menuIsSample'] as bool : defaults['menuIsSample'] == true,
        createdAt: _date(_str(o, 'createdAt')) ?? defaultCreatedAt,
      ));

      var menu = o['menu'] as List?;
      if (menu == null) {
        final template = _str(o, 'menuTemplate');
        if (template != null) {
          menu = templates[template] as List?;
          if (menu == null) throw FormatException("Unknown menuTemplate '$template' for $id");
        }
      }
      menus[id] = _menu(id, menu);
    }
    return StarterData(restaurants, menus);
  }

  static List<MenuItem> _menu(String restaurantId, List? array) {
    if (array == null) return [];
    return [
      for (var i = 0; i < array.length; i++)
        () {
          final m = (array[i] as Map).cast<String, dynamic>();
          return MenuItem(
            itemId: '$restaurantId-${i + 1}',
            restaurantId: restaurantId,
            itemName: m['itemName'] as String,
            description: _str(m, 'description'),
            category: _str(m, 'category') ?? 'Menu',
            price: (m['price'] as num).toDouble(),
            imageUrl: _str(m, 'imageUrl'),
            isAvailable: m['isAvailable'] is bool ? m['isAvailable'] as bool : true,
          );
        }(),
    ];
  }

  /// Trimmed string, or null when missing or blank.
  static String? _str(Map<String, dynamic> o, String key) {
    final v = o[key];
    if (v == null) return null;
    final s = '$v'.trim();
    return s.isEmpty ? null : s;
  }

  /// "yyyy-MM-dd" (UTC) → DateTime, or null.
  static DateTime? _date(String? text) {
    if (text == null) return null;
    final d = DateTime.tryParse(text);
    return d == null ? null : DateTime.utc(d.year, d.month, d.day);
  }
}
