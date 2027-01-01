import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../repositories/account_repository.dart';
import '../repositories/customer_contact.dart';
import '../repositories/data_repository.dart';
import '../repositories/last_order.dart';
import '../repositories/order_requests.dart';
import '../repositories/recent_searches.dart';
import '../repositories/registration_repository.dart';
import '../repositories/saved_addresses.dart';
import '../utils/food_pictures.dart';
import '../utils/formatters.dart';
import '../utils/restaurant_pictures.dart';
import 'cart_refresh.dart';
import 'account_screen.dart';
import 'account_widgets.dart';
import 'edit_profile_screen.dart';
import 'more_tab.dart';
import 'orders_screen.dart';
import 'restaurant_details_screen.dart';
import 'rider_profile_screen.dart';
import 'saved_addresses_screen.dart';
import 'skeleton.dart';
import 'food_picture.dart';
import 'tap_guide.dart';
import 'theme.dart';

/// Profile tab, laid out like a social profile: photo with counts (favourites, orders,
/// interests), name, bio and interest pills, Edit profile / Delivery details, then a 3-column
/// grid of the customer's favourite restaurants, bakeries and riders. Logged out, it invites
/// them to log in.
class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  /// Bumped by the tabs each time Profile is shown, so it reloads.
  static final shown = ValueNotifier<int>(0);

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _repo = AccountRepository.instance;
  int _tab = ProfileGrid.tabRestaurants;

  /// Bumped on every refresh so late answers from an older one are ignored.
  int _generation = 0;
  String? _uid;

  UserProfile? _profile;
  List<Favorite>? _favorites;
  int? _orderCount;
  final Map<String, Restaurant> _restaurantsById = {};

  @override
  void initState() {
    super.initState();
    _repo.addListener(_refresh);
    ProfileTab.shown.addListener(_refresh);
    MyRegistrations.instance.addListener(_registered);
    MyRegistrations.instance.addListener(_rebuild);
    _refresh();
  }

  @override
  void dispose() {
    _repo.removeListener(_refresh);
    ProfileTab.shown.removeListener(_refresh);
    MyRegistrations.instance.removeListener(_registered);
    MyRegistrations.instance.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  Future<void> _refresh() async {
    if (!mounted) return;
    final gen = ++_generation;
    final account = _repo.account;
    if (account?.uid != _uid) {
      // Another login: forget what the previous one had.
      _uid = account?.uid;
      _profile = null;
      _favorites = null;
      _orderCount = null;
    }
    setState(() {});
    if (account == null) return;
    await Future.wait([
      _repo
          .getProfile()
          .then((p) {
            if (gen == _generation && mounted) setState(() => _profile = p);
          })
          .catchError((Object _) {}), // keep the login name
      _repo
          .getOrders()
          .then((o) {
            if (gen == _generation && mounted) setState(() => _orderCount = o.length);
          })
          .catchError((Object _) {}), // leave the dash
      _loadFavorites(gen),
    ]);
  }

  Future<void> _loadFavorites(int gen) async {
    List<Favorite> data;
    try {
      data = await _repo.getFavorites();
    } catch (_) {
      if (gen == _generation && mounted) setState(() => _favorites ??= []);
      return;
    }
    if (gen != _generation || !mounted) return;
    final needPlaces = data.any((f) => f.type == Favorite.typeRestaurant && !_restaurantsById.containsKey(f.itemId));
    if (needPlaces) {
      try {
        for (final r in await RestaurantRepository.instance.approvedRestaurants()) {
          _restaurantsById[r.restaurantId] = r;
        }
      } catch (_) {
        // names only
      }
    }
    if (gen == _generation && mounted) setState(() => _favorites = data);
  }

  // ---- Actions ----

  /// A rider or restaurant was registered (or removed) on this phone: show its row.
  void _registered() {
    if (mounted) setState(() {});
  }

  void _openAccount() => AccountScreen.open(context);

  void _openEdit() {
    if (_repo.account != null) EditProfileScreen.open(context);
  }

  void _openTile(ProfileTile t) {
    if (t.favorite.isRider) {
      showRiderContact(context, t.favorite.itemId);
    } else {
      RestaurantDetailsScreen.open(context, t.favorite.itemId);
    }
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Log out')),
        content: Text(
          tr('Log out of your account on this phone? Your favourites and orders stay saved in your account.'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Log out'))),
        ],
      ),
    );
    if (ok == true) await _repo.signOut();
  }

  /// App Store / Play Store rule: a user can delete their account and its data from inside the app.
  Future<void> _confirmDeleteAccount() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Delete my account')),
        content: SingleChildScrollView(
          child: Text(
            tr(
              'This permanently deletes your account: your profile, photo, delivery details, favourites, orders, '
              'ratings and reviews, and your rider profile. An order no restaurant has accepted yet is cancelled. '
              'It can\'t be undone.\n\nRestaurant listings aren\'t removed; owners can ask us to remove one.',
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          FilledButton(
            style: plainButtonStyle(AppColors.danger, foreground: Colors.white),
            onPressed: () => Navigator.pop(ctx, true),
            child: OneLineText(tr('Delete forever')),
          ),
        ],
      ),
    );
    if (ok == true && mounted) await _deleteAccount();
  }

  Future<void> _deleteAccount() async {
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 20),
            Expanded(child: Text(tr('Deleting your account…'))),
          ],
        ),
      ),
    );
    Object? error;
    try {
      await _repo.deleteAccount(MyRegistrations.instance.riderId);
    } catch (e) {
      error = e;
    }
    if (!mounted) return;
    Navigator.pop(context); // the progress dialog
    if (error == null) {
      // Data kept on this phone for the account.
      await MyRegistrations.instance.setRiderId(null);
      await LastOrder.instance.dismiss();
      await RecentSearches.instance.clear();
      await SavedAddresses.clear();
      await CustomerContact.clear();
      if (mounted) showAccountSnack(context, tr('Your account and its data were deleted.'));
    } else if (error is ReLoginNeededException) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Log in again to finish')),
          content: Text(
            tr(
              'Your data was deleted. For safety, removing the login itself needs a recent sign-in: log in again, '
              'then tap Delete my account once more.',
            ),
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx);
                _openAccount();
              },
              child: OneLineText(tr('OK')),
            ),
          ],
        ),
      );
    } else if (error is OrderInProgressException) {
      final name = error.restaurantName;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Your order isn\'t finished yet')),
          content: Text(
            trf(
              '{restaurant} is still working on your order, so nothing was deleted. Try again when it has been '
              'delivered.\n\nAlready got it? Ask the restaurant to mark it as delivered, or try again tomorrow.',
              {'restaurant': name.isEmpty ? tr('The restaurant') : name},
            ),
          ),
          actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
        ),
      );
    } else {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(tr('Couldn\'t delete the account. Check your internet and try again.')),
          actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
        ),
      );
    }
  }

  // ---- UI ----

  @override
  Widget build(BuildContext context) {
    final account = _repo.account;
    final loggedIn = account != null;
    final p = _profile;
    final riderId = MyRegistrations.instance.riderId;

    String name;
    String sub;
    if (!loggedIn) {
      name = tr('Welcome');
      sub = tr('Log in to save your favourites');
    } else {
      final loginName = AccountRepository.notEmpty(account.displayName) ? account.displayName! : tr('Your account');
      name = p != null && p.name.isNotEmpty ? p.name : loginName;
      sub = _cityLine(p) ?? AccountRepository.label(account);
    }
    final avatarName = !loggedIn ? null : (p != null && p.name.isNotEmpty ? p.name : account.displayName);

    return CartRefresh(
      onRefresh: _refresh,
      child: GuideTarget(
        'list_profile',
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
          children: [
            _headerCard(
              loggedIn: loggedIn,
              name: name,
              sub: sub,
              bio: loggedIn && p != null ? p.bio : '',
              avatar: Semantics(
                button: true,
                label: loggedIn ? tr('Edit profile') : tr('Log in'),
                child: GestureDetector(
                  onTap: loggedIn ? _openEdit : _openAccount,
                  child: ProfileAvatar(photo: p?.photo, name: avatarName, size: 96),
                ),
              ),
              stats: loggedIn
                  ? [
                      _stat(
                        _favorites?.length,
                        tr('Favourites'),
                        () => setState(() => _tab = ProfileGrid.tabRestaurants),
                      ),
                      _stat(_orderCount, tr('Orders'), () => OrdersScreen.open(context)),
                      _stat(p?.interests.length, tr('Interests'), _openEdit),
                    ]
                  : const [],
            ),
            const SizedBox(height: 14),
            if (!loggedIn) _loginCard() else ..._accountSection(p),
            if (loggedIn || riderId != null) ...[
              const SizedBox(height: 20),
              Text(
                tr('My account'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
              ),
              const SizedBox(height: 4),
            ],
            if (loggedIn)
              _row(
                Icons.receipt_long_outlined,
                tr('My orders'),
                tr('Orders you sent on WhatsApp'),
                () => OrdersScreen.open(context),
              ),
            if (riderId != null)
              GuideTarget(
                'my_rider',
                child: _row(
                  Icons.two_wheeler,
                  tr('My Rider Profile'),
                  tr('Hide, pause or delete your rider profile'),
                  () => RiderProfileScreen.open(context, riderId),
                ),
              ),
            // Guests too: they are kept on this phone.
            _row(
              Icons.place_outlined,
              tr('Saved addresses'),
              tr('Home, work and other places you order to'),
              () => SavedAddressesScreen.open(context),
            ),
            if (loggedIn) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _confirmLogout,
                icon: const Icon(Icons.logout),
                label: OneLineText(tr('Log out')),
                style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              ),
              TextButton(
                onPressed: _confirmDeleteAccount,
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                child: OneLineText(tr('Delete my account')),
              ),
            ],
            const SizedBox(height: 22),
            Text(
              tr('More'),
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const MoreOptions(),
          ],
        ),
      ),
    );
  }

  String? _cityLine(UserProfile? p) {
    final city = p?.cityName;
    if (p == null || city == null || city.isEmpty) return null;
    return p.area.isEmpty ? '📍 $city' : '📍 ${p.area}, $city';
  }

  /// Profile card: theme banner, photo over it, name / place / bio centred, then the counts.
  Widget _headerCard({
    required bool loggedIn,
    required String name,
    required String sub,
    required String bio,
    required Widget avatar,
    required List<Widget> stats,
  }) {
    const bannerHeight = 84.0;
    const avatarSize = 96.0;
    final divider = Container(width: 1, height: 28, color: AppColors.outline);
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Column(
          children: [
            SizedBox(
              height: bannerHeight + avatarSize / 2,
              child: Stack(
                alignment: Alignment.topCenter,
                children: [
                  Container(
                    height: bannerHeight,
                    decoration: BoxDecoration(gradient: AppGradients.header),
                  ),
                  Positioned(top: bannerHeight - avatarSize / 2, child: avatar),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Column(
                children: [
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                  ),
                  if (sub.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        sub,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ),
                  if (bio.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        bio,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textPrimary, height: 1.35),
                      ),
                    ),
                ],
              ),
            ),
            if (stats.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
                child: Row(
                  children: [
                    for (var i = 0; i < stats.length; i++) ...[if (i > 0) divider, stats[i]],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _stat(int? value, String label, VoidCallback onTap) => Expanded(
    child: InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          children: [
            Text(
              value == null ? '–' : '$value',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
            Text(label, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    ),
  );

  Widget _row(IconData icon, String title, String subtitle, VoidCallback onTap) => Card(
    margin: const EdgeInsets.symmetric(vertical: 5),
    child: ListTile(
      leading: GradientIconCircle(icon),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );

  Widget _loginCard() => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('Log in or create an account'),
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 8),
          Text(
            tr(
              '• Save favourite restaurants and riders\n• Keep your delivery address for WhatsApp orders\n'
              '• See the orders you sent\n\nBrowsing and ordering work without an account too.',
            ),
            style: TextStyle(color: AppColors.textSecondary, height: 1.4),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(46)),
            onPressed: _openAccount,
            child: OneLineText(tr('Log in / Sign up')),
          ),
        ],
      ),
    ),
  );

  List<Widget> _accountSection(UserProfile? p) {
    final interests = p?.interests ?? const <String>[];
    final favorites = _favorites;
    final tiles = favorites == null ? const <ProfileTile>[] : ProfileGrid.tiles(favorites, _restaurantsById, _tab);
    return [
      Row(
        children: [
          Expanded(
            child: OutlinedButton(onPressed: _openEdit, child: OneLineText(tr('Edit profile'))),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(onPressed: _openAccount, child: OneLineText(tr('Delivery details'))),
          ),
        ],
      ),
      const SizedBox(height: 10),
      if (interests.isEmpty && p != null)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: _openEdit,
            icon: const Icon(Icons.add),
            label: OneLineText(tr('Add food interests')),
          ),
        )
      else if (interests.isNotEmpty)
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final s in interests)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: Chip(
                    label: Text('${CategoryIcons.forCategory(s)} $s'),
                    backgroundColor: AppColors.primaryContainer,
                    side: BorderSide.none,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      SegmentedButton<int>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: ProfileGrid.tabRestaurants,
            icon: const Icon(Icons.storefront_outlined),
            label: OneLineText(tr('Restaurants')),
          ),
          ButtonSegment(
            value: ProfileGrid.tabBakeries,
            icon: const Icon(Icons.cake_outlined),
            label: OneLineText(tr('Bakeries')),
          ),
          ButtonSegment(value: ProfileGrid.tabRiders, icon: const Icon(Icons.two_wheeler), label: OneLineText(tr('Riders'))),
        ],
        selected: {_tab},
        onSelectionChanged: (s) => setState(() => _tab = s.first),
      ),
      const SizedBox(height: 12),
      if (favorites == null)
        const Skeleton(SkeletonKind.grid, count: 2)
      else if (tiles.isEmpty)
        _emptyGrid()
      else
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          children: [for (final t in tiles) _tile(t)],
        ),
    ];
  }

  Widget _emptyGrid() {
    final (emoji, title) = switch (_tab) {
      ProfileGrid.tabBakeries => ('🥐', tr('No favourite bakeries yet')),
      ProfileGrid.tabRiders => ('🛵', tr('No favourite riders yet')),
      _ => ('🍽️', tr('No favourite restaurants yet')),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      child: Column(
        children: [
          Text(emoji, style: const TextStyle(fontSize: 40)),
          const SizedBox(height: 8),
          Text(
            title,
            style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 4),
          Text(
            tr('Tap the ♡ on a restaurant, bakery or rider to show it here.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _tile(ProfileTile t) {
    final r = t.restaurant;
    final picture = r == null ? null : RestaurantPictures.tile(r);
    final picture3d = t.favorite.isRider ? 'motor_scooter' : FoodPictures.forRestaurant(r?.category);
    Widget fallback() => Container(
      decoration: BoxDecoration(gradient: AppGradients.soft),
      alignment: Alignment.center,
      child: t.favorite.isRider ? FoodPicture(picture3d, size: 64) : FoodPicture.fill(picture3d),
    );
    final sub = t.subtitle;
    return Semantics(
      button: true,
      label: t.name,
      excludeSemantics: true,
      child: InkWell(
        onTap: () => _openTile(t),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (picture != null)
                Image(
                  image: RestaurantPictures.image(picture),
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => fallback(),
                )
              else
                fallback(),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 12, 6, 5),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xB3000000)],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        t.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                      if (sub.isNotEmpty)
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 10),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
