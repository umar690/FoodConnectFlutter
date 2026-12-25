import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/map_places.dart';
import '../repositories/places_repository.dart';
import '../repositories/selected_city.dart';
import '../repositories/user_location.dart';
import 'location_intro.dart';
import 'theme.dart';
import 'widgets.dart';

/// Finds the user's city from the phone's location and shows its restaurants. When the user is
/// outside the served cities, or the location isn't available, explains why and lets them pick
/// one of the served cities instead.
Future<void> checkUserCity(BuildContext context) async {
  final location = UserLocation.instance;
  while (true) {
    if (!location.checking && await location.willAsk()) {
      if (!context.mounted) return;
      await LocationIntroScreen.show(context);
    }
    if (!context.mounted) return;
    final city = await location.check();
    if (!context.mounted) return;
    if (city != null) {
      MapPlacesCache.instance.refreshActiveCities(city);
      toast(context, trf('Showing restaurants in {city}', {'city': city.cityName}));
      return;
    }
    final problem = location.problem;
    if (problem == null) return; // a check was already running
    final choice = await showDialog<Object>(
      context: context,
      barrierDismissible: false,
      builder: (_) => NotAvailableDialog(problem: problem),
    );
    if (!context.mounted) return;
    if (choice is City) {
      await _useCity(context, choice);
      return;
    }
    if (choice != NotAvailableDialog.retry) return;
  }
}

/// "Currently not available in your city", or why the location couldn't be found, with the
/// served cities to choose from.
class NotAvailableDialog extends StatelessWidget {
  const NotAvailableDialog({super.key, required this.problem});

  final LocationProblem problem;

  /// Returned when the user wants to check the location again.
  static const retry = 'retry';

  @override
  Widget build(BuildContext context) {
    final names = CityRepository.instance.supportedCities.map((c) => c.cityName).toList();
    final served = names.length < 2
        ? names.join()
        : trf('{list} and {last}', {
            'list': names.sublist(0, names.length - 1).join(tr(', ')),
            'last': names.last,
          });
    final (IconData icon, String title, String body) = switch (problem) {
      LocationProblem.outside => (
          Icons.wrong_location_outlined,
          tr('Currently not available in your city'),
          trf('City Food Cart is available in {cities} only. We hope to come to your city soon. '
              'You can still browse one of these cities:', {'cities': served})
        ),
      LocationProblem.off => (
          Icons.location_off_outlined,
          tr('Location is turned off'),
          tr('Turn on location so we can show restaurants in your city, or choose a city:')
        ),
      LocationProblem.denied => (
          Icons.location_disabled_outlined,
          tr('Location not allowed'),
          tr('Allow location access so we can show restaurants in your city, or choose a city:')
        ),
      LocationProblem.unknown => (
          Icons.location_searching,
          tr('Couldn’t find your location'),
          tr('Please try again, or choose a city:')
        ),
    };
    return PopScope(
      canPop: false,
      child: AlertDialog(
        icon: Icon(icon, size: 40, color: AppColors.primary),
        title: Text(title, textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(body, style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 12),
            for (final c in CityRepository.instance.supportedCities)
              Card(
                margin: const EdgeInsetsDirectional.only(bottom: 8),
                child: ListTile(
                  leading: Icon(Icons.location_city, color: AppColors.primary),
                  title: Text(c.cityName, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(c.province),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.pop(context, c),
                ),
              ),
          ]),
        ),
        actions: [
          if (problem == LocationProblem.off)
            TextButton(onPressed: Geolocator.openLocationSettings, child: OneLineText(tr('Location settings'))),
          if (problem == LocationProblem.denied)
            TextButton(onPressed: Geolocator.openAppSettings, child: OneLineText(tr('App settings'))),
          TextButton(onPressed: () => Navigator.pop(context, retry), child: OneLineText(tr('Try again'))),
        ],
      ),
    );
  }
}

Future<void> _useCity(BuildContext context, City city) async {
  await SelectedCity.instance.select(city);
  MapPlacesCache.instance.refreshActiveCities(city);
  if (context.mounted) toast(context, trf('Showing restaurants in {city}', {'city': city.cityName}));
}

/// The city name on Home was tapped: find the phone's city again, or pick one of the served cities.
Future<void> pickCity(BuildContext context) async {
  final now = SelectedCity.instance.city?.cityId;
  final choice = await showModalBottomSheet<Object>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              tr('Choose your city'),
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
            ),
          ),
          ListTile(
            leading: Icon(Icons.my_location, color: AppColors.primary),
            title: Text(tr('Use my current location'), style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => Navigator.pop(ctx, NotAvailableDialog.retry),
          ),
          for (final c in CityRepository.instance.supportedCities)
            ListTile(
              leading: Icon(Icons.location_city, color: AppColors.textSecondary),
              title: Text(c.cityName, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(c.province),
              trailing: c.cityId == now ? Icon(Icons.check_circle, color: AppColors.primary) : null,
              onTap: () => Navigator.pop(ctx, c),
            ),
        ],
      ),
    ),
  );
  if (!context.mounted || choice == null) return;
  if (choice is City) {
    await _useCity(context, choice);
  } else {
    await checkUserCity(context);
  }
}
