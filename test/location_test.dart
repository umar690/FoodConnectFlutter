import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/repositories/places_repository.dart';
import 'package:foodconnect_pakistan/repositories/user_location.dart';
import 'package:foodconnect_pakistan/ui/location_check.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final cities = CityRepository.instance.activeCities;
  String? at(double lat, double lon) => UserLocation.cityAt(lat, lon, cities)?.cityId;

  test('the built-in cities are Hasilpur, Bahawalpur and Lahore', () {
    expect(cities.map((c) => c.cityId).toSet(), {'hasilpur', 'bahawalpur', 'lahore'});
    expect(CityRepository.instance.supportedCities.map((c) => c.cityName), ['Hasilpur', 'Bahawalpur', 'Lahore']);
    expect(CityRepository.isSupported('multan'), isFalse);
  });

  test('a city the administrator added is served and found from the location', () {
    final repo = CityRepository.instance;
    repo.put(City('multan', 'Multan', 'Punjab', 30.1575, 71.5249));
    addTearDown(() => repo.remove('multan'));
    expect(CityRepository.isSupported('multan'), isTrue);
    expect(repo.supportedCities.map((c) => c.cityId), ['hasilpur', 'bahawalpur', 'lahore', 'multan']);
    expect(UserLocation.cityAt(30.19, 71.47, repo.supportedCities)?.cityId, 'multan');

    // Switched off: not served any more.
    repo.put(City('multan', 'Multan', 'Punjab', 30.1575, 71.5249, isActive: false));
    expect(CityRepository.isSupported('multan'), isFalse);
    expect(UserLocation.cityAt(30.19, 71.47, repo.supportedCities), isNull);
    expect(repo.allCitiesIncludingInactive.map((c) => c.cityId), contains('multan'));
  });

  test('the phone location picks the city it is in', () {
    expect(at(29.6890, 72.5525), 'hasilpur'); // centre
    expect(at(29.70, 72.60), 'hasilpur'); // a few km out
    expect(at(29.3956, 71.6836), 'bahawalpur');
    expect(at(29.36, 71.64), 'bahawalpur');
    expect(at(31.5204, 74.3587), 'lahore');
    expect(at(31.47, 74.27), 'lahore'); // Johar Town / Model Town side
    expect(at(31.58, 74.48), 'lahore'); // eastern outskirts
  });

  test('anywhere else is not served', () {
    expect(at(30.1575, 71.5249), isNull); // Multan
    expect(at(24.8607, 67.0011), isNull); // Karachi
    expect(at(33.6844, 73.0479), isNull); // Islamabad
    expect(at(31.4504, 73.1350), isNull); // Faisalabad
    expect(at(30.6682, 73.1114), isNull); // Sahiwal
  });

  test('distance is in kilometres', () {
    expect(UserLocation.distanceKm(29.6890, 72.5525, 29.3956, 71.6836), closeTo(90, 5)); // Hasilpur–Bahawalpur
    expect(UserLocation.distanceKm(31.5204, 74.3587, 31.5204, 74.3587), 0);
  });

  testWidgets('outside the served cities: explains, then lets the user pick one', (tester) async {
    Object? chosen;
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async => chosen = await showDialog<Object>(
                context: context, builder: (_) => const NotAvailableDialog(problem: LocationProblem.outside)),
            child: const Text('open'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Currently not available in your city'), findsOneWidget);
    expect(find.textContaining('Hasilpur, Bahawalpur and Lahore only'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);

    await tester.tap(find.text('Lahore'));
    await tester.pumpAndSettle();
    expect((chosen as City).cityId, 'lahore');
  });

  testWidgets('location switched off: says so and offers the settings', (tester) async {
    await tester.pumpWidget(MaterialApp(
        theme: buildTheme(), home: const Scaffold(body: NotAvailableDialog(problem: LocationProblem.off))));
    expect(find.text('Location is turned off'), findsOneWidget);
    expect(find.text('Location settings'), findsOneWidget);
    expect(find.text('Hasilpur'), findsOneWidget);
  });
}
