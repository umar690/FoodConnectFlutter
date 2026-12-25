import '../models/models.dart';

/// The search box of the restaurant list: finds restaurants by name, food type, area or a dish
/// on their menu. Names that match come first; otherwise the order stays as it was.
class RestaurantSearch {
  RestaurantSearch._();

  static List<Restaurant> find(List<Restaurant> restaurants, List<MenuItem> dishes, String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return restaurants;
    bool has(String? text) => text != null && text.toLowerCase().contains(q);
    final cooks = {
      for (final d in dishes)
        if (has(d.itemName)) d.restaurantId,
    };
    final byName = <Restaurant>[], others = <Restaurant>[];
    for (final r in restaurants) {
      if (has(r.restaurantName)) {
        byName.add(r);
      } else if (has(r.category) || has(r.area) || cooks.contains(r.restaurantId)) {
        others.add(r);
      }
    }
    return [...byName, ...others];
  }
}
