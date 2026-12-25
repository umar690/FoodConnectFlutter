import 'package:flutter/painting.dart';

import '../models/models.dart';

/// A restaurant's logo and wide photo: its own upload first, else the logo that comes with the
/// app (assets/restaurants), so a restaurant without uploads still shows its real logo.
class RestaurantPictures {
  RestaurantPictures._();

  static const _folder = 'assets/restaurants/';

  /// Restaurants whose logo comes with the app. Each has `<id>-logo.jpg` and `<id>-cover.jpg`.
  static const bundled = {'hasilpur-hfc', 'hasilpur-almaida-pizza-garden', 'hasilpur-steam-cafe'};

  static String? logo(Restaurant r) => _own(r.logoUrl) ?? _bundled(r, 'logo');

  static String? cover(Restaurant r) => _own(r.coverImageUrl) ?? _own(r.logoUrl) ?? _bundled(r, 'cover');

  /// For small square tiles: like [cover], but the app's own picture is the square one.
  static String? tile(Restaurant r) => _own(r.coverImageUrl) ?? logo(r);

  static ImageProvider image(String picture) =>
      picture.startsWith(_folder) ? AssetImage(picture) : NetworkImage(picture) as ImageProvider;

  static String? _own(String? url) => url == null || url.trim().isEmpty ? null : url;

  static String? _bundled(Restaurant r, String kind) =>
      bundled.contains(r.restaurantId) ? '$_folder${r.restaurantId}-$kind.jpg' : null;
}
