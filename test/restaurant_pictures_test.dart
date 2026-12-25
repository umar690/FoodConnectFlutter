import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/utils/restaurant_pictures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every logo that comes with the app opens', () async {
    for (final id in RestaurantPictures.bundled) {
      final r = Restaurant(restaurantId: id);
      for (final p in [RestaurantPictures.logo(r)!, RestaurantPictures.cover(r)!]) {
        expect(RestaurantPictures.image(p), isA<AssetImage>());
        expect((await rootBundle.load(p)).lengthInBytes, greaterThan(1000), reason: p);
      }
    }
  });

  test("the restaurant's own photo wins", () {
    final r = Restaurant(restaurantId: 'hasilpur-hfc', logoUrl: 'https://x/l.jpg');
    expect(RestaurantPictures.logo(r), 'https://x/l.jpg');
    expect(RestaurantPictures.cover(r), 'https://x/l.jpg');
    expect(RestaurantPictures.image(r.logoUrl!), isA<NetworkImage>());
  });

  test('others have no picture', () {
    final r = Restaurant(restaurantId: 'hasilpur-afc', logoUrl: ' ');
    expect(RestaurantPictures.logo(r), isNull);
    expect(RestaurantPictures.cover(r), isNull);
    expect(RestaurantPictures.tile(r), isNull);
  });
}
