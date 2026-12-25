import 'dart:math' as math;

import 'package:flutter/foundation.dart' hide Category;
import 'package:geolocator/geolocator.dart';

import '../models/models.dart';
import 'places_repository.dart';
import 'selected_city.dart';

/// Why the user's city couldn't be found.
enum LocationProblem {
  /// The phone's location is switched off.
  off,

  /// The user didn't allow location access.
  denied,

  /// The phone couldn't tell where it is.
  unknown,

  /// The user is somewhere the app doesn't serve yet.
  outside,
}

/// Finds which served city (built-in or administrator-added) the phone is in, when the app
/// starts or when the user asks.
class UserLocation extends ChangeNotifier {
  UserLocation._();
  static final instance = UserLocation._();

  /// How far from a city's centre still counts as that city, in kilometres.
  static const _radiusKm = {'lahore': 40.0};
  static const _defaultRadiusKm = 25.0;

  bool checking = false;

  /// Set after a check that didn't find a served city.
  LocationProblem? problem;

  /// The served city within reach of ([lat], [lon]), nearest first; null when there is none.
  static City? cityAt(double lat, double lon, List<City> cities) {
    City? best;
    var bestKm = double.infinity;
    for (final c in cities) {
      if (c.latitude == 0 && c.longitude == 0) continue;
      final km = distanceKm(lat, lon, c.latitude, c.longitude);
      if (km <= (_radiusKm[c.cityId] ?? _defaultRadiusKm) && km < bestKm) {
        best = c;
        bestKm = km;
      }
    }
    return best;
  }

  /// Great-circle distance in kilometres.
  static double distanceKm(double lat1, double lon1, double lat2, double lon2) {
    const r = 6371.0;
    double rad(double d) => d * math.pi / 180;
    final dLat = rad(lat2 - lat1), dLon = rad(lon2 - lon1);
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(dLon / 2), 2);
    return 2 * r * math.asin(math.sqrt(a));
  }

  /// Looks up the phone's location. Selects the city when it is one the app serves and returns
  /// it; otherwise returns null and sets [problem].
  Future<City?> check() async {
    if (checking) return null;
    checking = true;
    problem = null;
    notifyListeners();
    City? city;
    try {
      final cities = CityRepository.instance;
      // Also pick up cities the administrator added, so a phone in one of them finds it.
      final (position, _) = await (_position(), cities.refresh()).wait;
      if (position != null) {
        city = cityAt(position.latitude, position.longitude, cities.supportedCities);
        problem = city == null ? LocationProblem.outside : null;
      }
    } catch (e) {
      debugPrint('Location: $e');
      problem = LocationProblem.unknown;
    }
    if (city != null) await SelectedCity.instance.select(city);
    checking = false;
    notifyListeners();
    return city;
  }

  /// Whether the next [check] will make the phone ask for location access (so the app can explain why first).
  Future<bool> willAsk() async {
    try {
      return await Geolocator.isLocationServiceEnabled() && await Geolocator.checkPermission() == LocationPermission.denied;
    } catch (_) {
      return false; // no location on this device
    }
  }

  Future<Position?> _position() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      problem = LocationProblem.off;
      return null;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
      problem = LocationProblem.denied;
      return null;
    }
    Position? position;
    try {
      position = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 15)));
    } catch (_) {
      position = await Geolocator.getLastKnownPosition();
    }
    if (position == null) problem = LocationProblem.unknown;
    return position;
  }
}
