import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/backend.dart';
import 'package:foodconnect_pakistan/repositories/places_repository.dart';

/// Cities the administrator adds are served like the built-in ones.
void main() {
  City city(String id, String name, {bool active = true, double lat = 0, double lon = 0}) =>
      City(id, name, 'Punjab', lat, lon, isActive: active);

  test('built-in cities first, then the added ones A to Z', () {
    final repo = CityRepository.forTest();
    final changed = repo.merge([
      city('sahiwal', 'Sahiwal'),
      city('multan', 'Multan'),
      city('okara', 'Okara', active: false),
    ]);
    expect(changed, isTrue);
    expect(repo.supportedCities.map((c) => c.cityId), ['hasilpur', 'bahawalpur', 'lahore', 'multan', 'sahiwal']);
    expect(repo.activeCities.map((c) => c.cityName), ['Bahawalpur', 'Hasilpur', 'Lahore', 'Multan', 'Sahiwal']);
    expect(repo.serves('multan'), isTrue);
    expect(repo.serves('okara'), isFalse, reason: 'switched off');
    expect(repo.serves('karachi'), isFalse, reason: 'unknown');
    expect(repo.allCitiesIncludingInactive, hasLength(6));
  });

  test('only the original three are built in', () {
    expect(CityRepository.isBuiltIn('hasilpur'), isTrue);
    expect(CityRepository.isBuiltIn('lahore'), isTrue);
    expect(CityRepository.isBuiltIn('multan'), isFalse);
  });

  test('a built-in city can be switched off by the administrator', () {
    final repo = CityRepository.forTest();
    repo.merge([city('bahawalpur', 'Bahawalpur', active: false)]);
    expect(repo.supportedCities.map((c) => c.cityId), ['hasilpur', 'lahore']);
    // Its centre is kept when Firestore has none.
    expect(repo.findById('bahawalpur')!.latitude, closeTo(29.3956, 1e-9));
  });

  test('merging the same cities again changes nothing', () {
    final repo = CityRepository.forTest();
    expect(repo.merge([city('multan', 'Multan', lat: 30.1575, lon: 71.5249)]), isTrue);
    expect(repo.merge([city('multan', 'Multan', lat: 30.1575, lon: 71.5249)]), isFalse);
    expect(repo.merge([city('multan', 'Multan City', lat: 30.1575, lon: 71.5249)]), isTrue);
    expect(repo.findById('multan')!.cityName, 'Multan City');
  });

  test('bundled restaurants added after the starter import still show', () {
    final imported = DateTime.utc(2026, 12, 7, 10);
    expect(StarterGate.isAfter(DateTime.utc(2026, 12, 11), imported), isTrue);
    expect(StarterGate.isAfter(DateTime.utc(2026, 12, 1), imported), isFalse);
    expect(StarterGate.isAfter(null, imported), isFalse);
    expect(StarterGate.isAfter(DateTime.utc(2026, 12, 11), null), isFalse);
  });
}
