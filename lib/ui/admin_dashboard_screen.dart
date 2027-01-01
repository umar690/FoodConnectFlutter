import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/admin_repository.dart';
import '../repositories/app_data.dart';
import '../repositories/owner_mode.dart';
import '../utils/guide_steps.dart';
import '../repositories/places_repository.dart';
import 'cart_refresh.dart';
import 'admin_errors_screen.dart';
import 'admin_logins_screen.dart';
import 'admin_news_screen.dart';
import 'admin_places_screen.dart';
import 'admin_customers_screen.dart';
import 'admin_problems_screen.dart';
import 'admin_restaurants_screen.dart';
import 'admin_riders_screen.dart';
import 'admin_version_screen.dart';
import 'mode_switch.dart';
import 'restaurant_registration_screen.dart';
import 'shell.dart';
import 'tap_guide.dart';
import 'theme.dart';
import 'welcome_popup.dart';

enum AdminTab { home, restaurants, riders, more }

/// The administrator's own app (admin mode), like the restaurant owner's: Home (overview and what is
/// waiting), Restaurants, Riders and More (cities, categories, news, starter data, log out) tabs. The
/// app opens here until the administrator logs out. Every write is also checked by the Firestore rules.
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
  AdminTab _tab = AdminTab.home;

  /// Tabs are built the first time they're opened (not all at once at start-up).
  final _opened = <AdminTab>{AdminTab.home};

  /// Which list the Restaurants / Riders tab shows; a new visit number rebuilds it on that list.
  int _restaurantsList = 0, _ridersList = 0, _restaurantsVisit = 0, _ridersVisit = 0;

  /// Import automatically only once per visit, and only when Firestore says it never ran.
  bool _autoImportTried = false;

  @override
  void initState() {
    super.initState();
    _loadStats();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await WelcomePopup.showOnce(context, AppMode.admin);
      // The first time: the Urdu guide for the administrator.
      if (mounted) await TapGuide.showOnce(context, GuideRole.admin, goTab: _guideTab);
    });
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
            ? trf(
                'First admin visit: copied the built-in data to Firestore — {restaurants} restaurants, '
                '{dishes} dishes.',
                {'restaurants': r.restaurants, 'dishes': r.menuItems},
              )
            : trf(
                'Imported {restaurants} restaurants, {dishes} dishes, {cities} cities and '
                '{categories} categories.',
                {'restaurants': r.restaurants, 'dishes': r.menuItems, 'cities': r.cities, 'categories': r.categories},
              );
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
        content: Text(
          tr(
            'Import starter data now? Existing starter restaurants and dishes will be '
            'overwritten with the bundled versions.',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Import'))),
        ],
      ),
    );
    if (ok == true) _import(automatic: false);
  }

  /// Shows a tab; [list] picks the list inside the Restaurants / Riders tab.
  void _go(AdminTab t, {int? list}) {
    setState(() {
      _tab = t;
      _opened.add(t);
      if (list != null && t == AdminTab.restaurants) {
        _restaurantsList = list;
        _restaurantsVisit++;
      }
      if (list != null && t == AdminTab.riders) {
        _ridersList = list;
        _ridersVisit++;
      }
    });
    _loadStats(); // the badges and numbers stay current
  }

  void _guideTab(String tab) {
    final to = AdminTab.values.byName(tab);
    if (mounted && to != _tab) _go(to);
  }

  void _openGuide() => TapGuide.show(context, GuideSteps.of(GuideRole.admin), goTab: _guideTab, role: GuideRole.admin);

  /// Opens a screen over the app, then refreshes the numbers.
  Future<void> _push(Widget screen) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
    if (mounted) _loadStats();
  }

  Future<void> _addRestaurant() async {
    await RestaurantRegistrationScreen.openAdmin(context);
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

  // ---- Tabs ----

  /// The app bar of the Home and More tabs: the shield, "Administrator" and the tab's name.
  PreferredSizeWidget _appBar(String tab) => GradientAppBar(
    automaticallyImplyLeading: false,
    scrolledUnderElevation: 0,
    title: Row(
      children: [
        const Icon(Icons.admin_panel_settings_outlined, color: Colors.white),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('Administrator'), maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(tab, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal)),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _heading(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(text, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
  );

  Widget _row(IconData icon, String title, VoidCallback onTap) => Card(
    margin: const EdgeInsets.symmetric(vertical: 4),
    child: ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );

  Widget _home() {
    final s = _stats;
    final waitingRestaurants = s?.restaurantsPending ?? 0;
    final waitingRiders = s?.ridersPending ?? 0;
    final locked = s?.lockedLogins ?? 0;
    final problems = s?.orderProblems ?? 0;
    final fakes = s?.fakeOrderers ?? 0;
    final errors = s?.appErrors ?? 0;
    Widget tile(String label, int? value, VoidCallback onTap, {bool highlight = false}) => Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value?.toString() ?? '–',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: highlight ? AppColors.primary : AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
    Widget waiting(IconData icon, String text, VoidCallback onTap) => ListTile(
      leading: Icon(icon, color: AppColors.primary),
      title: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    );
    return Scaffold(
      appBar: _appBar(tr('Home')),
      body: CartRefresh(
        onRefresh: _loadStats,
        child: GuideTarget(
          'list_home',
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              // What is waiting for the administrator comes first.
              if (s != null)
                GuideTarget(
                  'admin_waiting',
                  child: Card(
                    margin: EdgeInsets.zero,
                    color: AppColors.primaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        children: [
                          if (locked > 0)
                            waiting(
                              Icons.lock_outline,
                              trn(locked, '1 restaurant login is locked', '{n} restaurant logins are locked'),
                              () => _push(const AdminLoginsScreen()),
                            ),
                          if (problems > 0)
                            waiting(
                              Icons.outlined_flag,
                              trn(problems, '1 order has a problem', '{n} orders have a problem'),
                              () => _push(const AdminProblemsScreen()),
                            ),
                          if (fakes > 0)
                            waiting(
                              Icons.phone_disabled_outlined,
                              trn(fakes, '1 customer didn’t take an order', '{n} customers didn’t take their orders'),
                              () => _push(const AdminCustomersScreen()),
                            ),
                          if (errors > 0)
                            waiting(
                              Icons.info_outline,
                              trn(errors, 'The app had 1 error on a phone', 'The app had {n} different errors on phones'),
                              () => _push(const AdminErrorsScreen()),
                            ),
                          if (waitingRestaurants + waitingRiders + locked + problems + fakes + errors == 0)
                            ListTile(
                              leading: Icon(Icons.check_circle, color: AppColors.primary),
                              title: Text(tr('Nothing waiting. All caught up!')),
                            ),
                          if (waitingRestaurants > 0)
                            waiting(
                              Icons.storefront_outlined,
                              trn(
                                waitingRestaurants,
                                '1 restaurant waiting for approval',
                                '{n} restaurants waiting for approval',
                              ),
                              () => _go(AdminTab.restaurants, list: 0),
                            ),
                          if (waitingRiders > 0)
                            waiting(
                              Icons.two_wheeler,
                              trn(waitingRiders, '1 rider waiting for approval', '{n} riders waiting for approval'),
                              () => _go(AdminTab.riders, list: 0),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              _heading(tr('Overview')),
              if (_statsError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    trf('Couldn’t load statistics: {error}', {'error': _statsError}),
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                )
              else if (s == null)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(tr('Loading statistics…'))),
              GuideTarget(
                'admin_numbers',
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 8,
                  crossAxisSpacing: 8,
                  childAspectRatio: 1.15,
                  children: [
                    tile(
                      tr('Restaurants waiting'),
                      s?.restaurantsPending,
                      () => _go(AdminTab.restaurants, list: 0),
                      highlight: waitingRestaurants > 0,
                    ),
                    tile(tr('Restaurants live'), s?.restaurantsApproved, () => _go(AdminTab.restaurants, list: 1)),
                    tile(tr('Rejected'), s?.restaurantsRejected, () => _go(AdminTab.restaurants, list: 2)),
                    tile(
                      tr('Riders waiting'),
                      s?.ridersPending,
                      () => _go(AdminTab.riders, list: 0),
                      highlight: waitingRiders > 0,
                    ),
                    tile(tr('Riders verified'), s?.ridersVerified, () => _go(AdminTab.riders, list: 1)),
                    tile(tr('Riders deactivated'), s?.ridersDeactivated, () => _go(AdminTab.riders, list: 2)),
                    tile(tr('Dishes'), s?.menuItems, () => _go(AdminTab.restaurants, list: 1)),
                    tile(tr('Cities'), s?.cities, () => _push(const AdminPlacesScreen(categories: false))),
                    tile(tr('Categories'), s?.categories, () => _push(const AdminPlacesScreen(categories: true))),
                  ],
                ),
              ),
              _heading(tr('Manage')),
              _row(Icons.add_business_outlined, tr('Add restaurant'), _addRestaurant),
              GuideTarget(
                'admin_news',
                child: _row(Icons.newspaper, tr('News posts'), () => _push(const AdminNewsScreen())),
              ),
              GuideTarget(
                'admin_problems',
                child: _row(Icons.outlined_flag, tr('Order problems'), () => _push(const AdminProblemsScreen())),
              ),
              GuideTarget(
                'admin_fakes',
                child: _row(
                  Icons.phone_disabled_outlined,
                  tr('Fake orders'),
                  () => _push(const AdminCustomersScreen()),
                ),
              ),
              GuideTarget(
                'admin_logins',
                child: _row(Icons.lock_outline, tr('Wrong password attempts'), () => _push(const AdminLoginsScreen())),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _more() {
    return Scaffold(
      appBar: _appBar(tr('More')),
      body: GuideTarget(
        'list_more',
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
          children: [
            const SizedBox(height: 12),
            GuideTarget('admin_guide', child: _row(Icons.help_outline, tr('App guide in Urdu'), _openGuide)),
            _heading(tr('Manage')),
            _row(Icons.add_business_outlined, tr('Add restaurant'), _addRestaurant),
            _row(Icons.location_city_outlined, tr('Cities'), () => _push(const AdminPlacesScreen(categories: false))),
            _row(Icons.category_outlined, tr('Categories'), () => _push(const AdminPlacesScreen(categories: true))),
            _row(Icons.newspaper, tr('News posts'), () => _push(const AdminNewsScreen())),
            _row(Icons.outlined_flag, tr('Order problems'), () => _push(const AdminProblemsScreen())),
            _row(Icons.phone_disabled_outlined, tr('Fake orders'), () => _push(const AdminCustomersScreen())),
            _row(Icons.lock_outline, tr('Wrong password attempts'), () => _push(const AdminLoginsScreen())),
            _row(Icons.info_outline, tr('App errors'), () => _push(const AdminErrorsScreen())),
            _row(Icons.phone_iphone, tr('New app version'), () => _push(const AdminVersionScreen())),
            const SizedBox(height: 20),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Starter data'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    Text(
                      tr(
                        'Copy the bundled cities, categories, the Hasilpur restaurants and their sample menus '
                        'into Firestore. Running it again updates the same entries (no duplicates) — but it also '
                        'resets any edits made to those restaurants and dishes.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: _importing ? null : _confirmImport,
                      child: OneLineText(_importing ? tr('Importing…') : tr('Import starter data')),
                    ),
                    if (_importMessage != null)
                      Padding(padding: const EdgeInsets.only(top: 8), child: Text(_importMessage!)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              trf('Signed in as {email}', {'email': _repo.currentEmailUser?.email ?? ''}),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
                side: BorderSide(color: AppColors.danger),
              ),
              onPressed: _signOut,
              icon: const Icon(Icons.logout),
              label: OneLineText(tr('Log out')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // A tab is built the first time it's opened.
    Widget lazy(AdminTab t, Widget Function() build) => _opened.contains(t) ? build() : const SizedBox.shrink();
    Widget badge(int n, IconData icon) => Badge(
      isLabelVisible: n > 0,
      backgroundColor: AppColors.primary,
      textColor: Colors.white,
      label: Text(n > 99 ? '99+' : '$n'),
      child: Icon(icon),
    );
    final waitingRestaurants = _stats?.restaurantsPending ?? 0;
    final waitingRiders = _stats?.ridersPending ?? 0;
    return PopScope(
      // Back from another tab returns to Home before leaving the app.
      canPop: _tab == AdminTab.home,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(AdminTab.home);
      },
      child: Scaffold(
        body: TabFade(
          tab: _tab,
          child: IndexedStack(
            index: _tab.index,
            children: [
              _home(),
              lazy(
                AdminTab.restaurants,
                () => AdminRestaurantsScreen(
                  key: ValueKey('restaurants-$_restaurantsVisit'),
                  initialTab: _restaurantsList,
                ),
              ),
              lazy(
                AdminTab.riders,
                () => AdminRidersScreen(key: ValueKey('riders-$_ridersVisit'), initialTab: _ridersList),
              ),
              lazy(AdminTab.more, _more),
            ],
          ),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab.index,
          onDestinationSelected: (i) => _go(AdminTab.values[i]),
          destinations: [
            NavigationDestination(
              icon: const Icon(Icons.home_outlined),
              selectedIcon: const Icon(Icons.home),
              label: tr('Home'),
            ),
            GuideTarget(
              'admin_nav_restaurants',
              child: NavigationDestination(
                icon: badge(waitingRestaurants, Icons.storefront_outlined),
                selectedIcon: badge(waitingRestaurants, Icons.storefront),
                label: tr('Restaurants'),
              ),
            ),
            GuideTarget(
              'admin_nav_riders',
              child: NavigationDestination(
                icon: badge(waitingRiders, Icons.delivery_dining_outlined),
                selectedIcon: badge(waitingRiders, Icons.delivery_dining),
                label: tr('Riders'),
              ),
            ),
            GuideTarget(
              'admin_nav_more',
              child: NavigationDestination(icon: const Icon(Icons.manage_accounts_outlined), label: tr('More')),
            ),
          ],
        ),
      ),
    );
  }
}
