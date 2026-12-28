import '../l10n/app_language.dart';
import '../models/models.dart';

/// Display formatting shared by all screens.
class Formatters {
  Formatters._();

  /// 1250 → "Rs. 1,250", 99.5 → "Rs. 99.50".
  static String pkr(double amount) {
    final whole = amount == amount.roundToDouble();
    final fixed = amount.abs().toStringAsFixed(whole ? 0 : 2);
    final parts = fixed.split('.');
    final digits = parts[0];
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    final sign = amount < 0 ? '-' : '';
    return 'Rs. $sign$buf${parts.length > 1 ? '.${parts[1]}' : ''}';
  }

  /// A dish's price on the menu: "Rs. 450", or "From Rs. 450" when it has sizes.
  static String dishPrice(MenuItem i) =>
      i.sizes.length > 1 ? trf('From {price}', {'price': pkr(i.price)}) : pkr(i.price);

  /// "Gulberg, Lahore" style line.
  static String locationLine(Restaurant r) {
    final area = (r.area ?? '').trim();
    final city = (r.cityName ?? '').trim();
    if (area.isEmpty) return city;
    if (city.isEmpty) return area;
    return '$area, $city';
  }
}

/// Coordinates from what someone pastes: "29.6890, 72.5525" or a Google Maps link containing
/// them (…/@29.6890,72.5525,17z, ?q=…, ?ll=…, !3d…!4d…). Short links can't be read offline.
class LocationParser {
  LocationParser._();

  static const _num = r'(-?\d{1,3}(?:\.\d+)?)';
  static final _plain = RegExp('^\\s*$_num\\s*,\\s*$_num\\s*\$');
  static final _bang = RegExp('!3d$_num!4d$_num');
  static final _query = RegExp('[?&](?:q|ll|query|center|destination)=$_num(?:,|%2C)$_num', caseSensitive: false);
  static final _at = RegExp('@$_num,$_num');

  /// [latitude, longitude], or null if no valid coordinates were found.
  static List<double>? parse(String? text) {
    if (text == null || text.trim().isEmpty) return null;
    final t = text.trim();
    // Place pins (!3d…!4d…) are more exact than the map centre (@…), so they're checked first.
    for (final p in [_plain, _bang, _query, _at]) {
      final m = p.firstMatch(t);
      if (m != null) {
        final lat = double.parse(m.group(1)!);
        final lon = double.parse(m.group(2)!);
        if (isValid(lat, lon)) return [lat, lon];
      }
    }
    return null;
  }

  static bool isValid(double lat, double lon) =>
      lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180 && !(lat == 0 && lon == 0);

  static String format(double lat, double lon) => '${lat.toStringAsFixed(6)}, ${lon.toStringAsFixed(6)}';
}

/// The restaurant listing filters. A null value means "any".
class RestaurantFilter {
  String? cityId;
  String? category;
  String? area;
  bool deliveryOnly = false;

  RestaurantFilter({this.cityId, this.category, this.area, this.deliveryOnly = false});

  bool get isEmpty => cityId == null && category == null && area == null && !deliveryOnly;

  void clear() {
    cityId = null;
    category = null;
    area = null;
    deliveryOnly = false;
  }

  bool matches(Restaurant r) {
    if (cityId != null && cityId != r.cityId) return false;
    if (category != null && !hasCategory(r.category, category!)) return false;
    if (area != null && (r.area == null || area!.trim().toLowerCase() != r.area!.trim().toLowerCase())) return false;
    if (deliveryOnly && r.deliveryAvailable != true) return false;
    return true;
  }

  List<Restaurant> apply(List<Restaurant> restaurants) => restaurants.where(matches).toList();

  /// "Pakistani Food / BBQ" matches both "Pakistani Food" and "BBQ".
  static bool hasCategory(String? restaurantCategories, String category) {
    if (restaurantCategories == null) return false;
    final want = category.trim().toLowerCase();
    return restaurantCategories.split(RegExp('[/,]')).any((p) => p.trim().toLowerCase() == want);
  }

  /// Distinct area names (sorted, case-insensitive) in a city, or in all cities if null.
  static List<String> distinctAreas(List<Restaurant> restaurants, String? cityId) {
    final byKey = <String, String>{};
    for (final r in restaurants) {
      if (cityId != null && cityId != r.cityId) continue;
      final area = r.area?.trim() ?? '';
      if (area.isEmpty) continue;
      byKey.putIfAbsent(area.toLowerCase(), () => area);
    }
    return byKey.values.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }
}

/// Emoji shown for a category, restaurant or menu item when there is no uploaded image.
class CategoryIcons {
  CategoryIcons._();

  static const plate = '🍽';
  static const _icons = {
    'pakistani food': '🍛',
    'fast food': '🍟',
    'chinese': '🥡',
    'bbq': '🍢',
    'pizza': '🍕',
    'burgers': '🍔',
    'biryani': '🍚',
    'desi food': '🥘',
    'continental': '🥩',
    'italian': '🍝',
    'seafood': '🦐',
    'bakery': '🥐',
    'desserts': '🍰',
    'ice cream': '🍨',
    'cafes': '☕',
    'breakfast': '🍳',
    'traditional food': '🍲',
    'broast': '🍗',
  };

  /// Keyword → emoji for menu items and sections. First match wins.
  static const _keywords = [
    ['pizza', '🍕'], ['burger', '🍔'], ['broast', '🍗'], ['fried chicken', '🍗'], ['wing', '🍗'],
    ['roll', '🌯'], ['wrap', '🌯'], ['shawarma', '🌯'], ['sandwich', '🥪'], ['fries', '🍟'],
    ['tikka', '🍢'], ['bbq', '🍢'], ['kabab', '🍢'], ['karahi', '🥘'], ['handi', '🥘'],
    ['biryani', '🍚'], ['pulao', '🍚'], ['rice', '🍚'], ['daal', '🍲'], ['sabzi', '🥗'],
    ['traditional', '🍲'], ['nihari', '🍲'], ['paye', '🍲'], ['shorba', '🍲'], ['saag', '🥬'],
    ['breakfast', '🍳'], ['halwa', '🍳'], ['bread', '🍞'], ['roti', '🍞'], ['naan', '🍞'],
    ['pasta', '🍝'], ['tea', '☕'], ['chai', '☕'], ['kahwa', '☕'], ['coffee', '☕'],
    ['cappuccino', '☕'], ['lassi', '🥛'], ['drink', '🥤'], ['margarita', '🥤'], ['kheer', '🍮'],
    ['brownie', '🍰'], ['dessert', '🍰'], ['ice cream', '🍨'], ['samosa', '🥟'], ['snack', '🥟'],
    ['raita', '🥣'], ['chutney', '🥣'], ['sauce', '🥣'], ['salad', '🥗'], ['coleslaw', '🥗'],
    ['side', '🍟'],
  ];

  static String forCategory(String? name) => name == null ? plate : (_icons[name.trim().toLowerCase()] ?? plate);

  /// Uses the first category: "Pizza / Fast Food" → pizza.
  static String forRestaurant(String? categories) =>
      categories == null ? plate : forCategory(categories.split(RegExp('[/,]'))[0]);

  static String forMenuItem(String? itemName, String? section) =>
      _keyword(itemName) ?? _keyword(section) ?? plate;

  static String? _keyword(String? text) {
    if (text == null) return null;
    final t = text.toLowerCase();
    for (final pair in _keywords) {
      if (t.contains(pair[0])) return pair[1];
    }
    return null;
  }
}

/// Dish-level views of the menus: "Popular Food Items" and dish search.
class DishStats {
  DishStats._();

  static const _nonFeatureSections = ['drink', 'bread', 'side', 'sauce'];

  /// Dishes offered by the most restaurants (at least [minRestaurants]); drinks, breads and
  /// sides left out. Most widely offered first, then alphabetical.
  static List<DishSummary> popularDishes(
      List<Restaurant> restaurants, List<MenuItem> items, int minRestaurants, int limit) {
    final byId = index(restaurants);
    final display = <String, String>{};
    final section = <String, String?>{};
    final owners = <String, Set<String>>{};
    final minP = <String, double>{};
    final maxP = <String, double>{};
    final estimated = <String, bool>{};
    for (final item in items) {
      final r = byId[item.restaurantId];
      if (r == null || item.itemName == null || _isNonFeature(item.category)) continue;
      final key = item.itemName!.trim().toLowerCase();
      if (!display.containsKey(key)) {
        display[key] = item.itemName!.trim();
        section[key] = item.category;
        owners[key] = {};
        minP[key] = item.price;
        maxP[key] = item.price;
        estimated[key] = false;
      }
      owners[key]!.add(r.restaurantId);
      if (item.price < minP[key]!) minP[key] = item.price;
      if (item.price > maxP[key]!) maxP[key] = item.price;
      if (r.menuIsSample) estimated[key] = true;
    }
    final out = <DishSummary>[
      for (final key in display.keys)
        if (owners[key]!.length >= minRestaurants)
          DishSummary(display[key]!, section[key], owners[key]!.length, minP[key]!, maxP[key]!, estimated[key]!),
    ];
    out.sort((a, b) {
      final c = b.restaurantCount.compareTo(a.restaurantCount);
      return c != 0 ? c : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  /// Menu items whose name contains [query], from the given restaurants only.
  static List<MenuItem> searchItems(List<Restaurant> restaurants, List<MenuItem> items, String query, int limit) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return [];
    final byId = index(restaurants);
    final out = items
        .where((i) => byId.containsKey(i.restaurantId) && (i.itemName ?? '').toLowerCase().contains(q))
        .toList()
      ..sort((a, b) {
        final c = a.itemName!.toLowerCase().compareTo(b.itemName!.toLowerCase());
        return c != 0 ? c : a.price.compareTo(b.price);
      });
    return out.length > limit ? out.sublist(0, limit) : out;
  }

  /// "Rs. 450" or "Rs. 450 – 550".
  static String priceRange(DishSummary d) => d.minPrice == d.maxPrice
      ? Formatters.pkr(d.minPrice)
      : '${Formatters.pkr(d.minPrice)} – ${Formatters.pkr(d.maxPrice).replaceFirst('Rs. ', '')}';

  static Map<String, Restaurant> index(List<Restaurant> restaurants) => {for (final r in restaurants) r.restaurantId: r};

  static bool _isNonFeature(String? section) {
    if (section == null) return false;
    final s = section.toLowerCase();
    return _nonFeatureSections.any(s.contains);
  }
}
