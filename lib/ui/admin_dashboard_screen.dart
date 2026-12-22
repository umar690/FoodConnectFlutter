import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/admin_repository.dart';
import '../repositories/app_data.dart';
import '../repositories/owner_mode.dart';
import '../repositories/places_repository.dart';
import 'admin_news_screen.dart';
import 'admin_places_screen.dart';
import 'admin_restaurants_screen.dart';
import 'admin_riders_screen.dart';
import 'mode_switch.dart';
import 'restaurant_registration_screen.dart';
import 'shell.dart';
import 'theme.dart';

/// Administrator dashboard: statistics, shortcuts to restaurant / rider / city / category
/// management, and the starter-data import. Every write is also checked by the Firestore rules.
class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _repo = AdminRepository.instance;
  AdminStats? _stats;
  Object? _statsError;
  bool _importing = false;
  String? _importMessage;

  /// Import automatically only once per visit, and only when Firestore says it never ran.
  bool _autoImportTried = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void dispose() {
    // The public screens show what the administrator changed.
    CityRepository.instance.refresh();
    CategoryRepository.instance.refresh();
    AppData.instance.reload();
    super.dispose();
  }

  Future<void> _loadStats() async {
    try {
      final s = await _repo.loadStats();
      if (!mounted) return;
      setState(() {
        _stats = s;
        _statsError = null;
        if (s.starterImported) {
          _importMessage ??= tr('Already imported. Firestore is now the only source of restaurants and menus.');
        }
      });
      if (!s.starterImported && !_autoImportTried) {
        // First administrator visit: put the built-in restaurants into Firestore so they can be
        // managed. Nothing is overwritten because the import has never run.
        _autoImportTried = true;
        _import(automatic: true);
      }
    } catch (e) {
      if (mounted) setState(() => _statsError = e);
    }
  }

  Future<void> _import({required bool automatic}) async {
    setState(() => _importing = true);
    try {
      final r = await _repo.importStarterData();
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = automatic
            ? trf('First admin visit: copied the built-in data to Firestore — {restaurants} restaurants, '
                '{dishes} dishes.', {'restaurants': r.restaurants, 'dishes': r.menuItems})
            : trf('Imported {restaurants} restaurants, {dishes} dishes, {cities} cities and '
                '{categories} categories.', {
                'restaurants': r.restaurants,
                'dishes': r.menuItems,
                'cities': r.cities,
                'categories': r.categories,
              });
      });
      _loadStats();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _importing = false;
        _importMessage = trf('Import failed: {error}', {'error': e});
      });
    }
  }

  Future<void> _confirmImport() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Starter data')),
        content: Text(tr('Import starter data now? Existing starter restaurants and dishes will be '
            'overwritten with the bundled versions.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Import'))),
        ],
      ),
    );
    if (ok == true) _import(automatic: false);
  }

  /// Opens a screen, then refreshes the numbers.
  Future<void> _go(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _loadStats();
  }

  /// Asks first, then logs out and switches back to the customer app (with the switch animation).
  Future<void> _signOut() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Log out')),
        content: Text(tr('Log out of the administrator account on this phone?')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Log out'))),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.signOut();
    await AdminMode.set(false);
    if (mounted) ModeSwitch.go(context, to: AppMode.customer, from: AppMode.admin, next: (_) => const MainShell());
  }

  @override
  Widget build(BuildContext context) {
    final s = _stats;
    Widget tile(String label, int? value, VoidCallback onTap, {bool highlight = false}) => Card(
          margin: EdgeInsets.zero,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(value?.toString() ?? '–',
                    style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: highlight ? AppColors.primary : AppColors.textPrimary)),
                const SizedBox(height: 4),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ]),
            ),
          ),
        );
    Widget manage(IconData icon, String title, VoidCallback onTap) => Card(
          margin: const EdgeInsets.symmetric(vertical: 4),
          child: ListTile(
            leading: Icon(icon, color: AppColors.primary),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        );

    return Scaffold(
      appBar: GradientAppBar(
        title: Row(
          children: [
            const Icon(Icons.admin_panel_settings_outlined),
            const SizedBox(width: 10),
            Flexible(child: Text(tr('Administrator'), maxLines: 1, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
      body: RefreshIndicator(
        onRefresh: _loadStats,
        child: ListView(padding: const EdgeInsets.all(16), children: [
          Text(trf('Signed in as {email}', {'email': _repo.currentEmailUser?.email ?? ''}),
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          Text(tr('Overview'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          if (_statsError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(trf('Couldn’t load statistics: {error}', {'error': _statsError}),
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            )
          else if (s == null)
            Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(tr('Loading statistics…'))),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 1.15,
            children: [
              tile(tr('Restaurants waiting'), s?.restaurantsPending,
                  () => _go(const AdminRestaurantsScreen(initialTab: 0)),
                  highlight: (s?.restaurantsPending ?? 0) > 0),
              tile(tr('Restaurants live'), s?.restaurantsApproved, () => _go(const AdminRestaurantsScreen(initialTab: 1))),
              tile(tr('Rejected'), s?.restaurantsRejected, () => _go(const AdminRestaurantsScreen(initialTab: 2))),
              tile(tr('Riders waiting'), s?.ridersPending, () => _go(const AdminRidersScreen(initialTab: 0)),
                  highlight: (s?.ridersPending ?? 0) > 0),
              tile(tr('Riders verified'), s?.ridersVerified, () => _go(const AdminRidersScreen(initialTab: 1))),
              tile(tr('Riders deactivated'), s?.ridersDeactivated, () => _go(const AdminRidersScreen(initialTab: 2))),
              tile(tr('Dishes'), s?.menuItems, () => _go(const AdminRestaurantsScreen(initialTab: 1))),
              tile(tr('Cities'), s?.cities, () => _go(const AdminPlacesScreen(categories: false))),
              tile(tr('Categories'), s?.categories, () => _go(const AdminPlacesScreen(categories: true))),
            ],
          ),
          const SizedBox(height: 20),
          Text(tr('Manage'), style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          manage(Icons.add_business_outlined, tr('Add restaurant'), () async {
            await RestaurantRegistrationScreen.openAdmin(context);
            if (mounted) _loadStats();
          }),
          manage(Icons.storefront_outlined, tr('Restaurants & menus'), () => _go(const AdminRestaurantsScreen(initialTab: 0))),
          manage(Icons.two_wheeler, tr('Delivery riders'), () => _go(const AdminRidersScreen(initialTab: 0))),
          manage(Icons.location_city_outlined, tr('Cities'), () => _go(const AdminPlacesScreen(categories: false))),
          manage(Icons.category_outlined, tr('Categories'), () => _go(const AdminPlacesScreen(categories: true))),
          manage(Icons.newspaper, tr('News posts'), () => _go(const AdminNewsScreen())),
          const SizedBox(height: 20),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tr('Starter data'), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text(tr('Copy the bundled cities, categories, the Hasilpur restaurants and their sample menus '
                    'into Firestore. Running it again updates the same entries (no duplicates) — but it also '
                    'resets any edits made to those restaurants and dishes.')),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _importing ? null : _confirmImport,
                  child: OneLineText(_importing ? tr('Importing…') : tr('Import starter data')),
                ),
                if (_importMessage != null)
                  Padding(padding: const EdgeInsets.only(top: 8), child: Text(_importMessage!)),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(onPressed: _signOut, icon: const Icon(Icons.logout), label: OneLineText(tr('Log out'))),
        ]),
      ),
    );
  }
}
