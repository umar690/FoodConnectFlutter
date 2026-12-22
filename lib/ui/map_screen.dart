import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/map_places.dart';
import '../utils/map_places_parser.dart';
import '../repositories/places_repository.dart';
import '../utils/contact.dart';
import 'restaurant_details_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// OpenStreetMap with a pin for every restaurant that has a location, and a card strip below.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key, this.cityId});

  final String? cityId;

  static Future<void> open(BuildContext context, String? cityId) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => MapScreen(cityId: cityId)));

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  static const _cityZoom = 14.5;
  static const _regionZoom = 9.0;

  final _map = MapController();
  final _strip = ScrollController();
  final data = AppData.instance;
  late final City? city = CityRepository.instance.findById(widget.cityId);
  String? _selectedId;

  @override
  void initState() {
    super.initState();
    data.addListener(_changed);
    MapPlacesCache.instance.refreshActiveCities(city);
    if (!data.loaded) data.reload();
  }

  @override
  void dispose() {
    data.removeListener(_changed);
    _strip.dispose();
    super.dispose();
  }

  void _changed() => setState(() {});

  LatLng get _centre {
    if (city != null) return LatLng(city!.latitude, city!.longitude);
    final cities = CityRepository.instance.activeCities.where((c) => c.latitude != 0 || c.longitude != 0).toList();
    if (cities.isEmpty) return const LatLng(29.69, 72.55);
    return LatLng(cities.map((c) => c.latitude).reduce((a, b) => a + b) / cities.length,
        cities.map((c) => c.longitude).reduce((a, b) => a + b) / cities.length);
  }

  void _select(List<Restaurant> shown, Restaurant r) {
    setState(() => _selectedId = r.restaurantId);
    _map.move(LatLng(r.latitude, r.longitude), _map.camera.zoom < 15 ? 15 : _map.camera.zoom);
    final i = shown.indexOf(r);
    if (i >= 0 && _strip.hasClients) {
      _strip.animateTo(i * 220.0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shown = data.inCity(city?.cityId);
    // Google Places listings may not be pinned on a non-Google map (Google's terms).
    final pinned = shown.where((r) => r.hasLocation && r.source != GooglePlacesParser.sourceGoogle).toList();
    final selected = shown.where((r) => r.restaurantId == _selectedId).firstOrNull;
    return Scaffold(
      appBar: GradientAppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(city == null ? tr('Restaurants Map') : trf('{city} Map', {'city': city!.cityName})),
          Text(trf('{restaurants} · {pinned} pinned', {'restaurants': restaurantCount(shown.length), 'pinned': pinned.length}),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal)),
        ]),
        actions: [
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: () {
              final target = city ?? CityRepository.instance.findById(CityRepository.defaultCityId);
              Contact.nearbySearch(context, 'restaurants in ${target?.cityName ?? 'Hasilpur'}, Pakistan',
                  lat: target?.latitude, lon: target?.longitude);
            },
            icon: const Icon(Icons.open_in_new, size: 18),
            label: OneLineText(tr('Google Maps')),
          ),
        ],
      ),
      body: Column(children: [
        Expanded(
          child: FlutterMap(
            mapController: _map,
            options: MapOptions(initialCenter: _centre, initialZoom: city != null ? _cityZoom : _regionZoom),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.foodconnect.pakistan',
              ),
              MarkerLayer(markers: [
                for (final r in pinned)
                  Marker(
                    point: LatLng(r.latitude, r.longitude),
                    width: 44,
                    height: 44,
                    alignment: Alignment.topCenter,
                    child: GestureDetector(
                      onTap: () => _select(shown, r),
                      child: Icon(Icons.location_on,
                          size: 44,
                          color: r.restaurantId == _selectedId ? AppColors.secondary : AppColors.primary),
                    ),
                  ),
              ]),
              if (selected != null && selected.hasLocation)
                MarkerLayer(markers: [
                  Marker(
                    point: LatLng(selected.latitude, selected.longitude),
                    width: 200,
                    height: 40,
                    alignment: const Alignment(0, -3.2),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [BoxShadow(blurRadius: 4, color: Color(0x33000000))]),
                      child: Text(selected.restaurantName ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ]),
              // OpenStreetMap's licence requires this credit to stay visible.
              SimpleAttributionLayer.singleLink(
                text: tr('© OpenStreetMap contributors'),
                alignment: Alignment.bottomLeft,
                backgroundColor: const Color(0xCCFFFFFF),
                onTap: () => launchUrl(Uri.parse('https://www.openstreetmap.org/copyright')),
              ),
            ],
          ),
        ),
        Container(
          color: AppColors.surface,
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (pinned.length < shown.length)
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Text(
                      tr('Exact locations haven’t been added for some restaurants. Tap one and use Location to find it on Google Maps.'),
                      style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
                ),
              SizedBox(
                height: 240,
                child: ListView.builder(
                  controller: _strip,
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
                  itemCount: shown.length,
                  itemBuilder: (context, i) => RestaurantCompactCard(
                    shown[i],
                    onTap: () => shown[i].hasLocation && shown[i].restaurantId != _selectedId
                        ? _select(shown, shown[i])
                        : RestaurantDetailsScreen.open(context, shown[i].restaurantId),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
