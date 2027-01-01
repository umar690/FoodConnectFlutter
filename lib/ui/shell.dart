import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../notifications/app_notifications.dart';
import '../notifications/update_checks.dart';
import '../repositories/account_repository.dart';
import '../repositories/app_data.dart';
import '../repositories/order_cart.dart';
import '../repositories/registration_repository.dart';
import '../utils/guide_steps.dart';
import 'account_screen.dart';
import 'cart_tab.dart';
import 'home_tab.dart';
import 'location_check.dart';
import 'mode_switch.dart';
import 'offline_banner.dart';
import 'order_cancel.dart';
import 'helper_bot_view.dart';
import 'profile_tab.dart';
import 'restaurant_list_screen.dart';
import 'rider_order_popup.dart';
import 'riders_tab.dart';
import 'search_tab.dart';
import 'stretch_search_bar.dart';
import 'tap_guide.dart';
import 'theme.dart';
import 'update_message.dart';
import 'welcome_popup.dart';

enum ShellTab { home, restaurants, riders, search, cart, profile }

/// The main tabs (Home, Restaurants, Riders, Search, Cart, Account), in the same order as on Android.
/// Any screen can switch tab or open Search through [Shell].
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> with WidgetsBindingObserver {
  ShellTab _tab = ShellTab.home;

  /// The restaurant list is made when its tab is first opened, so it loads nothing before that.
  bool _listOpened = false;
  final _query = TextEditingController();
  final _searchFocus = FocusNode();

  /// The app bar title of [tab], in the app's language.
  static String _title(ShellTab tab) => switch (tab) {
        ShellTab.home => 'City Food Cart',
        ShellTab.restaurants => tr('Restaurants'),
        ShellTab.search => tr('Search'),
        ShellTab.riders => tr('Delivery Riders'),
        ShellTab.cart => tr('My Cart'),
        ShellTab.profile => tr('Account'),
      };

  /// The app was really left (for WhatsApp, say), not just covered for a moment.
  bool _left = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _left = true;
    if (state != AppLifecycleState.resumed || !_left) return;
    _left = false;
    OrderCancel.askIfSent(context);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppData.instance.reload();
    // Follow the customer's login (Profile tab, favourites hearts).
    AccountRepository.instance.start();
    // Show the restaurants in the user's city (asks for location access the first time).
    // Then, once, ask to allow notifications (as on Android, after the city check).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      // The very first time: the welcome page (log in, or skip). After that, the greeting.
      if (!await FirstWelcome.show(context) && mounted) await WelcomePopup.showOnce(context, AppMode.customer);
      if (!mounted) return;
      await checkUserCity(context);
      if (mounted) await AppNotifications.instance.askOnce(context);
      // The phone closed the app while the customer was in WhatsApp.
      if (mounted) await OrderCancel.askIfSent(context);
      // The very first time: the Urdu guide to every button.
      if (mounted && _tab == ShellTab.home) await TapGuide.showOnce(context, GuideRole.customer, goTab: _guideTab);
      if (mounted) await UpdateMessage.check(context);
    });
    // A tapped notification can open Home now (order reminder), or its own screen.
    AppNotifications.instance.attachShell(_openHome);
    // News and rider approval: now and whenever the app comes back to the screen.
    UpdateChecks.instance.start();
    // A rider's phone: deliveries a restaurant picked them for pop up until they answer.
    RiderOrders.instance.start();
  }

  void _openHome() {
    if (mounted) goTo(ShellTab.home);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppNotifications.instance.detachShell(_openHome);
    UpdateChecks.instance.stop();
    RiderOrders.instance.stop();
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// The guide lies over the tabs, so it only switches them.
  void _guideTab(String tab) {
    final to = ShellTab.values.byName(tab);
    if (mounted && to != _tab) _show(to);
  }

  /// Asks whose guide (customer, rider, restaurant), then shows it.
  Future<void> openGuide() async {
    final role = await pickGuide(context);
    if (role == null || !mounted) return;
    final steps = GuideSteps.of(role, registeredRider: MyRegistrations.instance.riderId != null);
    await TapGuide.show(context, steps, goTab: _guideTab, role: role);
  }

  void goTo(ShellTab tab) {
    // Back on a pushed screen? Return to the tabs first.
    Navigator.of(context).popUntil((route) => route.isFirst);
    _show(tab);
  }

  void _show(ShellTab tab) {
    if (tab != ShellTab.search) _searchFocus.unfocus();
    if (tab != ShellTab.restaurants) FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tab = tab;
      if (tab == ShellTab.restaurants) _listOpened = true;
    });
    if (tab == ShellTab.riders) RidersTab.shown.value++;
    if (tab == ShellTab.profile) ProfileTab.shown.value++;
  }

  /// Opens Search with [query] filled in, or with the keyboard up when null.
  void openSearch(String? query) {
    goTo(ShellTab.search);
    if (query != null) {
      _query.text = query;
      _searchFocus.unfocus();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _searchFocus.requestFocus());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Shell._(
      state: this,
      child: PopScope(
        // Android back from another tab returns to Home before leaving the app.
        canPop: _tab == ShellTab.home,
        onPopInvokedWithResult: (didPop, _) {
          // Back closes the open search bar of the list first (it does that itself).
          if (didPop || (_tab == ShellTab.restaurants && StretchSearchBar.anyOpen)) return;
          goTo(ShellTab.home);
        },
        child: Scaffold(
          // Home, Restaurants and Cart have their own headers.
          appBar: _tab == ShellTab.home || _tab == ShellTab.restaurants || _tab == ShellTab.cart
              ? null
              : GradientAppBar(title: Text(_title(_tab)), scrolledUnderElevation: 0),
          // The robot helper, in the corner. The Cart keeps its buttons free.
          floatingActionButton: _tab == ShellTab.cart ? null : const GuideTarget('bot', child: BotButton()),
          body: Column(
            children: [
              Expanded(
                child: TabFade(
                  tab: _tab,
                  child: IndexedStack(
                  index: _tab.index,
                  children: [
                    const HomeTab(),
                    _listOpened ? const RestaurantListScreen(asTab: true) : const SizedBox.shrink(),
                    const RidersTab(),
                    SearchTab(query: _query, focus: _searchFocus),
                    const CartTab(),
                    const ProfileTab(),
                  ],
                ),
                ),
              ),
              // "You're offline · showing saved info", just above the tabs (as on Android).
              const OfflineBanner(),
            ],
          ),
          // Rebuilt when a cart changes, for the Cart tab's item-count badge.
          bottomNavigationBar: ListenableBuilder(
            listenable: OrderCarts.instance,
            builder: (context, _) {
              final inCart = OrderCarts.instance.totalCount;
              Widget cartIcon(IconData icon) => Badge(
                    isLabelVisible: inCart > 0,
                    backgroundColor: AppColors.primary,
                    textColor: Colors.white,
                    label: Text(inCart > 99 ? '99+' : '$inCart'),
                    child: Icon(icon),
                  );
              // Six tabs: smaller labels, so "Restaurants" stays on one line on a small phone.
              final theme = NavigationBarTheme.of(context);
              return MediaQuery.withNoTextScaling(
                child: NavigationBar(
                labelTextStyle: WidgetStateProperty.resolveWith(
                    (s) => theme.labelTextStyle?.resolve(s)?.copyWith(fontSize: 10.5, letterSpacing: 0)),
                selectedIndex: _tab.index,
                onDestinationSelected: (i) {
                  final tab = ShellTab.values[i];
                  // An empty Search tab is only useful with the keyboard up.
                  if (tab == ShellTab.search && _query.text.trim().isEmpty) {
                    openSearch(null);
                  } else {
                    goTo(tab);
                  }
                },
                destinations: [
                  NavigationDestination(
                      icon: const Icon(Icons.home_outlined),
                      selectedIcon: const Icon(Icons.home),
                      label: tr('Home')),
                  GuideTarget('nav_restaurants', child: NavigationDestination(
                      icon: const Icon(Icons.storefront_outlined),
                      selectedIcon: const Icon(Icons.storefront),
                      label: tr('Restaurants'))),
                  GuideTarget('nav_riders', child: NavigationDestination(
                      icon: const Icon(Icons.delivery_dining_outlined),
                      selectedIcon: const Icon(Icons.delivery_dining),
                      label: tr('Riders'))),
                  NavigationDestination(icon: const Icon(Icons.search), label: tr('Search')),
                  GuideTarget('nav_cart', child: NavigationDestination(
                      icon: cartIcon(Icons.shopping_cart_outlined),
                      selectedIcon: cartIcon(Icons.shopping_cart),
                      label: tr('Cart'),
                      tooltip: inCart > 0 ? trn(inCart, 'Cart, 1 item', 'Cart, {n} items') : tr('Cart'))),
                  GuideTarget('nav_profile', child: NavigationDestination(
                      icon: const Icon(Icons.person_outline),
                      selectedIcon: const Icon(Icons.person),
                      label: tr('Account'))),
                ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Lets any screen under the tabs switch tab or open Search.
class Shell extends InheritedWidget {
  const Shell._({required this.state, required super.child});

  final MainShellState state;

  static MainShellState? _of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Shell>()?.state;

  static void goTo(BuildContext context, ShellTab tab) => _of(context)?.goTo(tab);

  static void openGuide(BuildContext context) => _of(context)?.openGuide();

  static void openSearch(BuildContext context, String? query) => _of(context)?.openSearch(query);

  @override
  bool updateShouldNotify(Shell oldWidget) => false;
}
