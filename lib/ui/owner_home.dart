import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../notifications/app_notifications.dart';
import '../notifications/owner_push.dart';
import '../repositories/data_repository.dart';
import '../repositories/owner_mode.dart';
import '../repositories/owner_repository.dart';
import '../utils/contact.dart';
import '../utils/delivery_fees.dart';
import '../utils/formatters.dart';
import '../utils/guide_steps.dart';
import 'cart_refresh.dart';
import 'menu_editor_screen.dart';
import 'mode_switch.dart';
import 'owner_dashboard.dart';
import 'owner_details_screen.dart';
import 'owner_reviews_screen.dart';
import 'owner_screen.dart';
import 'promo_codes_screen.dart';
import 'restaurant_details_screen.dart';
import 'reward_screen.dart';
import 'riders_tab.dart';
import 'sales_screen.dart';
import 'shell.dart';
import 'skeleton.dart';
import 'tap_guide.dart';
import 'theme.dart';
import 'update_message.dart';
import 'welcome_popup.dart';
import 'widgets.dart';

enum OwnerTab { orders, menu, riders, profile }

/// The restaurant owner's own app (owner mode): Orders, Menu, Riders and Profile tabs for their
/// restaurant only, no customer screens. The app opens here until the owner logs out.
class OwnerHome extends StatefulWidget {
  const OwnerHome({super.key, this.restaurants});

  /// Already loaded (just signed in); loaded here when the app starts in owner mode.
  final List<Restaurant>? restaurants;

  static _OwnerHomeState? _active;

  /// The owner app is open: a new-order notification shows its Orders tab.
  static bool showOrders() {
    final s = _active;
    if (s == null || !s.mounted) return false;
    s._go(OwnerTab.orders);
    return true;
  }

  /// Signed in with restaurants: switch to the owner app, with the switch animation.
  static void switchTo(BuildContext context, List<Restaurant> list, Restaurant first) {
    WelcomePopup.forget(AppMode.owner);
    ModeSwitch.go(
      context,
      to: AppMode.owner,
      name: first.restaurantName ?? '',
      next: (_) => OwnerHome(restaurants: list),
    );
  }

  @override
  State<OwnerHome> createState() => _OwnerHomeState();
}

class _OwnerHomeState extends State<OwnerHome> {
  final _repo = OwnerRepository.instance;
  List<Restaurant>? _list;
  Restaurant? _sel;
  Object? _error;
  OwnerTab _tab = OwnerTab.orders;
  int _waiting = 0;

  @override
  void initState() {
    super.initState();
    OwnerHome._active = this;
    // Notifications can open now (a new order shows the Orders tab).
    AppNotifications.instance.attachShell(_showOrders);
    final given = widget.restaurants;
    if (given != null && given.isNotEmpty) {
      _apply(given);
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    if (OwnerHome._active == this) OwnerHome._active = null;
    AppNotifications.instance.detachShell(_showOrders);
    super.dispose();
  }

  void _showOrders() => _go(OwnerTab.orders);

  void _go(OwnerTab t) {
    if (mounted) setState(() => _tab = t);
  }

  void _guideTab(String tab) => _go(OwnerTab.values.byName(tab));

  void _openGuide() =>
      TapGuide.show(context, GuideSteps.of(GuideRole.owner), goTab: _guideTab, role: GuideRole.owner);

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final list = await _repo.myRestaurants();
      if (!mounted) return;
      if (list.isEmpty) {
        // Logged out elsewhere, or no restaurant on this login any more: back to the customer app.
        await OwnerMode.set(false);
        if (mounted) ModeSwitch.go(context, to: AppMode.customer, from: AppMode.owner, next: (_) => const MainShell());
        return;
      }
      await _apply(list);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _apply(List<Restaurant> list) async {
    final want = _sel?.restaurantId ?? await OwnerMode.selected();
    if (!mounted) return;
    setState(() {
      _list = list;
      _sel = list.firstWhere((r) => r.restaurantId == want, orElse: () => list.first);
    });
    unawaited(OwnerPush.register([for (final r in list) r.restaurantId]));
    final name = _sel?.restaurantName ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted) await WelcomePopup.showOnce(context, AppMode.owner, name: name);
      // New orders need notifications: ask once, if the customer screens didn't.
      if (mounted) await AppNotifications.instance.askOnce(context);
      // The first time: the Urdu guide to the owner's app.
      if (mounted) await TapGuide.showOnce(context, GuideRole.owner, goTab: _guideTab);
      if (mounted) await UpdateMessage.check(context);
    });
  }

  void _pick(Restaurant r) {
    setState(() {
      _sel = r;
      _waiting = 0;
    });
    OwnerMode.setSelected(r.restaurantId);
  }

  /// How to be sure of new-order alerts while the app is closed.
  Future<void> _alertHelp() async {
    final n = AppNotifications.instance;
    final allowed = await n.phoneAllows();
    if (!mounted) return;
    final iPhone = defaultTargetPlatform == TargetPlatform.iOS;
    final open = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('New order alerts')),
        content: SingleChildScrollView(
          child: Text(
            [
              allowed
                  ? tr('✅ Notifications are allowed on this phone.')
                  : tr('⚠️ Notifications are off on this phone. Turn them on, or you’ll miss orders.'),
              if (iPhone)
                tr('On iPhone, keep the app open at busy times: alerts can come late while it’s closed.')
              else
                tr(
                  'Some phones (Xiaomi, Redmi, Oppo, Vivo, Realme, Infinix, Tecno) stop closed apps. In the phone’s '
                  'settings for City Food Cart, turn on Autostart and set Battery to “No restrictions”.',
                ),
              tr('Every order also comes to you on WhatsApp.'),
            ].join('\n\n'),
            style: const TextStyle(height: 1.4),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('OK'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Phone settings'))),
        ],
      ),
    );
    if (open == true) await n.openPhoneSettings();
  }

  Future<void> _logout() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Log out?')),
        content: Text(tr('The app goes back to the customer screens. Log in again to see your orders.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Log out'))),
        ],
      ),
    );
    if (yes != true) return;
    await _repo.signOut();
    await OwnerMode.set(false);
    if (mounted) ModeSwitch.go(context, to: AppMode.customer, from: AppMode.owner, next: (_) => const MainShell());
  }

  String _tabTitle(OwnerTab t) => switch (t) {
    OwnerTab.orders => tr('Orders'),
    OwnerTab.menu => tr('Menu'),
    OwnerTab.riders => tr('Riders'),
    OwnerTab.profile => tr('Profile'),
  };

  // ---- Tabs ----

  Widget _orders(Restaurant r) {
    if (r.approvalStatus != Restaurant.statusApproved) {
      return StateMessage(
        icon: Icons.storefront_outlined,
        title: ownerStatusText(r),
        body: tr(
          'Orders start here once City Food Cart approves your restaurant. Meanwhile, add your menu and '
          'details so customers see everything on day one.',
        ),
        action: tr('Add your menu'),
        onAction: () => _go(OwnerTab.menu),
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        OwnerDashboard(
          key: ValueKey('orders-${r.restaurantId}'),
          restaurant: r,
          onWaiting: (n) {
            if (mounted && n != _waiting) setState(() => _waiting = n);
          },
        ),
      ],
    );
  }

  Widget _profile(Restaurant r) {
    final approved = r.approvalStatus == Restaurant.statusApproved;
    final list = _list ?? const <Restaurant>[];
    Widget info(IconData icon, String text, {VoidCallback? onTap}) => ListTile(
      dense: true,
      leading: Icon(icon, color: AppColors.primary),
      title: Text(text, style: const TextStyle(fontSize: 15)),
      onTap: onTap,
    );
    final hours = [r.openingTime, r.closingTime].where((s) => (s ?? '').isNotEmpty).join(' – ');
    final place = [r.address, r.area, r.cityName].where((s) => (s ?? '').trim().isNotEmpty).join(', ');
    return GuideTarget('list_profile', child: ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          margin: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CoverImage(r, height: 150),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.restaurantName ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(ownerStatusText(r), style: TextStyle(color: AppColors.textSecondary)),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [OpenStatusPill(r), DeliveryPill(r)]),
                  ],
                ),
              ),
              if (place.isNotEmpty) info(Icons.place_outlined, place),
              if ((r.phoneNumber ?? '').isNotEmpty)
                info(Icons.call, r.phoneNumber!, onTap: () => Contact.dial(context, r.phoneNumber)),
              if (hours.isNotEmpty) info(Icons.storefront_outlined, hours),
              if (DeliveryFees.amount(r) case final charges?)
                info(
                  Icons.delivery_dining_outlined,
                  trf('Delivery charges: {amount}', {'amount': charges}),
                ),
              if (r.isDeliveryConfirmed && r.minOrderAmount != null)
                info(
                  Icons.shopping_basket_outlined,
                  trf('Minimum order for delivery: {amount}', {'amount': Formatters.pkr(r.minOrderAmount!)}),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
        const SizedBox(height: 16),
        GuideTarget('owner_edit', child: FilledButton.icon(
          onPressed: () async {
            final saved = await OwnerDetailsScreen.open(context, r.restaurantId);
            if (saved == true && mounted) _load();
          },
          icon: const Icon(Icons.edit_outlined),
          label: OneLineText(tr('Edit info and photos')),
        )),
        const SizedBox(height: 8),
        Row(
          children: [
            if (approved)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => showOwnerDealDialog(context, r),
                  icon: const Icon(Icons.local_offer_outlined, size: 18),
                  label: OneLineText(tr('Post a deal')),
                ),
              ),
            if (approved) const SizedBox(width: 8),
            if (approved)
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => RestaurantDetailsScreen.open(context, r.restaurantId),
                  icon: const Icon(Icons.visibility_outlined, size: 18),
                  label: OneLineText(tr('View page')),
                ),
              ),
          ],
        ),
        if (approved) ...[
          const SizedBox(height: 8),
          GuideTarget('owner_promo', child: OutlinedButton.icon(
            onPressed: () => PromoCodesScreen.open(context, r),
            icon: const Icon(Icons.percent, size: 18),
            label: OneLineText(tr('Promo codes')),
          )),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () async {
              final saved = await RewardScreen.open(context, r);
              if (saved == true && mounted) setState(() {});
            },
            icon: const Icon(Icons.favorite_border, size: 18),
            label: OneLineText(tr('Reward card')),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => OwnerReviewsScreen.open(context, r),
            icon: const Icon(Icons.star_outline_rounded, size: 18),
            label: OneLineText(tr('Ratings & reviews')),
          ),
          const SizedBox(height: 8),
          GuideTarget('owner_sales', child: OutlinedButton.icon(
            onPressed: () => SalesScreen.open(context, r),
            icon: const Icon(Icons.receipt_long_outlined, size: 18),
            label: OneLineText(tr('Sales report')),
          )),
        ],
        const SizedBox(height: 8),
        GuideTarget('owner_alerts', child: OutlinedButton.icon(
          onPressed: _alertHelp,
          icon: const Icon(Icons.notifications_active_outlined, size: 18),
          label: OneLineText(tr('New order alerts')),
        )),
        const SizedBox(height: 8),
        GuideTarget('owner_guide', child: OutlinedButton.icon(
          onPressed: _openGuide,
          icon: const Icon(Icons.help_outline, size: 18),
          label: OneLineText(tr('App guide in Urdu')),
        )),
        if (list.length > 1) ...[
          const SizedBox(height: 24),
          Text(tr('Your restaurants'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final x in list)
                ChoiceChip(
                  label: Text(x.restaurantName ?? ''),
                  selected: x.restaurantId == r.restaurantId,
                  onSelected: (_) => _pick(x),
                ),
            ],
          ),
        ],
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
          onPressed: _logout,
          icon: const Icon(Icons.logout),
          label: OneLineText(tr('Log out')),
        ),
      ],
    ));
  }

  @override
  Widget build(BuildContext context) {
    final r = _sel;
    Widget body;
    if (_error != null) {
      body = StateMessage.error(_error!, _load);
    } else if (r == null) {
      body = const Skeleton(SkeletonKind.rows);
    } else {
      body = TabFade(
        tab: _tab,
        child: IndexedStack(
          index: _tab.index,
          children: [
            _orders(r),
            MenuEditorScreen(
              key: ValueKey('menu-${r.restaurantId}'),
              restaurantId: r.restaurantId,
              restaurantName: r.restaurantName ?? '',
              owner: true,
              embedded: true,
            ),
            OwnerRiders(key: ValueKey('riders-${r.restaurantId}'), restaurant: r),
            _profile(r),
          ],
        ),
      );
    }
    final badge = _waiting > 99 ? '99+' : '$_waiting';
    Widget ordersIcon() => Badge(
      isLabelVisible: _waiting > 0,
      backgroundColor: AppColors.primary,
      textColor: Colors.white,
      label: Text(badge),
      child: const Icon(Icons.receipt_long_outlined),
    );
    return PopScope(
      // Back from another tab returns to Orders before leaving the app.
      canPop: _tab == OwnerTab.orders,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(OwnerTab.orders);
      },
      child: Scaffold(
        appBar: GradientAppBar(
          automaticallyImplyLeading: false,
          scrolledUnderElevation: 0,
          title: Row(
            children: [
              const Icon(Icons.storefront, color: Colors.white),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r?.restaurantName ?? tr('Your restaurant'), maxLines: 1, overflow: TextOverflow.ellipsis),
                    Text(_tabTitle(_tab), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal)),
                  ],
                ),
              ),
            ],
          ),
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: KeyedSubtree(key: ValueKey(r?.restaurantId), child: body),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab.index,
          onDestinationSelected: (i) => _go(OwnerTab.values[i]),
          destinations: [
            NavigationDestination(
              icon: ordersIcon(),
              label: tr('Orders'),
              tooltip: _waiting > 0 ? trn(_waiting, 'Orders, 1 new', 'Orders, {n} new') : tr('Orders'),
            ),
            GuideTarget('owner_nav_menu', child: NavigationDestination(icon: const Icon(Icons.restaurant_menu), label: tr('Menu'))),
            GuideTarget('owner_nav_riders', child: NavigationDestination(
              icon: const Icon(Icons.delivery_dining_outlined),
              selectedIcon: const Icon(Icons.delivery_dining),
              label: tr('Riders'),
            )),
            GuideTarget('owner_nav_profile', child: NavigationDestination(
              icon: const Icon(Icons.storefront_outlined),
              selectedIcon: const Icon(Icons.storefront),
              label: tr('Profile'),
            )),
          ],
        ),
      ),
    );
  }
}

/// The owner's Riders tab: verified riders taking orders in the restaurant's city, with their
/// vehicle, ratings, Call and WhatsApp. Pick one for an order from Orders → Pick rider.
class OwnerRiders extends StatefulWidget {
  const OwnerRiders({super.key, required this.restaurant});

  final Restaurant restaurant;

  @override
  State<OwnerRiders> createState() => _OwnerRidersState();
}

class _OwnerRidersState extends State<OwnerRiders> {
  late Future<List<DeliveryRider>> _riders = _fetch();

  Future<List<DeliveryRider>> _fetch() => RiderRepository.instance.publicRiders(widget.restaurant.cityId);

  Future<void> _refresh() async {
    final f = _fetch();
    setState(() => _riders = f);
    await f.catchError((_) => <DeliveryRider>[]);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<DeliveryRider>>(
      future: _riders,
      builder: (context, snap) {
        if (snap.hasError) return StateMessage.error(snap.error!, _refresh);
        final list = snap.data;
        if (list == null) return const Skeleton(SkeletonKind.rows);
        return CartRefresh(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  trf(
                    '🛵 {n} verified riders in {city}. To send one with an order, open Orders and tap Pick rider: '
                    'the customer then sees who is coming.',
                    {'n': list.length, 'city': widget.restaurant.cityName ?? ''},
                  ),
                  style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
                ),
              ),
              if (list.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
                  child: Text(
                    tr('No verified riders in your city yet. Pull down to check again.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              for (final d in list) RiderCard(d),
            ],
          ),
        );
      },
    );
  }
}
