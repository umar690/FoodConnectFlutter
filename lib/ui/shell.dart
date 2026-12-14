import 'package:material_ui/material_ui.dart';

import '../notifications/app_notifications.dart';
import '../notifications/update_checks.dart';
import '../repositories/account_repository.dart';
import '../repositories/app_data.dart';
import '../repositories/order_cart.dart';
import 'cart_tab.dart';
import 'home_tab.dart';
import 'location_check.dart';
import 'more_tab.dart';
import 'offline_banner.dart';
import 'profile_tab.dart';
import 'riders_tab.dart';
import 'search_tab.dart';
import 'theme.dart';

enum ShellTab { home, search, riders, cart, profile, more }

/// The main tabs (Home, Search, Riders, Cart, Profile, More; Profile sits after Cart as on Android).
/// Any screen can switch tab or open Search through [Shell].
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  ShellTab _tab = ShellTab.home;
  final _query = TextEditingController();
  final _searchFocus = FocusNode();

  static const _titles = {
    ShellTab.home: 'City Food Cart',
    ShellTab.search: 'Search',
    ShellTab.riders: 'Delivery Riders',
    ShellTab.cart: 'My Cart',
    ShellTab.profile: 'Profile',
    ShellTab.more: 'More',
  };

  @override
  void initState() {
    super.initState();
    AppData.instance.reload();
    // Follow the customer's login (Profile tab, favourites hearts).
    AccountRepository.instance.start();
    // Show the restaurants in the user's city (asks for location access the first time).
    // Then, once, ask to allow notifications (as on Android, after the city check).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await checkUserCity(context);
      if (mounted) await AppNotifications.instance.askOnce(context);
    });
    // A tapped notification can open Home now (order reminder), or its own screen.
    AppNotifications.instance.attachShell(_openHome);
    // News and rider approval: now and whenever the app comes back to the screen.
    UpdateChecks.instance.start();
  }

  void _openHome() {
    if (mounted) goTo(ShellTab.home);
  }

  @override
  void dispose() {
    AppNotifications.instance.detachShell(_openHome);
    UpdateChecks.instance.stop();
    _query.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void goTo(ShellTab tab) {
    // Back on a pushed screen? Return to the tabs first.
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (tab != ShellTab.search) _searchFocus.unfocus();
    setState(() => _tab = tab);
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
          if (!didPop) goTo(ShellTab.home);
        },
        child: Scaffold(
          appBar: GradientAppBar(title: Text(_titles[_tab]!), scrolledUnderElevation: 0),
          body: Column(
            children: [
              Expanded(
                child: IndexedStack(
                  index: _tab.index,
                  children: [
                    const HomeTab(),
                    SearchTab(query: _query, focus: _searchFocus),
                    const RidersTab(),
                    const CartTab(),
                    const ProfileTab(),
                    const MoreTab(),
                  ],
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
              return NavigationBar(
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
                  const NavigationDestination(
                      icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
                  const NavigationDestination(icon: Icon(Icons.search), label: 'Search'),
                  const NavigationDestination(
                      icon: Icon(Icons.delivery_dining_outlined),
                      selectedIcon: Icon(Icons.delivery_dining),
                      label: 'Riders'),
                  NavigationDestination(
                      icon: cartIcon(Icons.shopping_cart_outlined),
                      selectedIcon: cartIcon(Icons.shopping_cart),
                      label: 'Cart',
                      tooltip: inCart > 0 ? 'Cart, $inCart item${inCart == 1 ? '' : 's'}' : 'Cart'),
                  const NavigationDestination(
                      icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
                  const NavigationDestination(icon: Icon(Icons.menu), label: 'More'),
                ],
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

  static void openSearch(BuildContext context, String? query) => _of(context)?.openSearch(query);

  @override
  bool updateShouldNotify(Shell oldWidget) => false;
}
