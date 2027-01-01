import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/news_post.dart';
import '../models/user_profile.dart';
import '../repositories/data_repository.dart';
import '../repositories/home_news.dart';
import '../repositories/order_cart.dart';
import '../repositories/promo_codes.dart';
import '../repositories/restaurant_ratings_repository.dart';
import '../utils/contact.dart';
import '../utils/delivery_fees.dart';
import '../utils/food_pictures.dart';
import '../utils/formatters.dart';
import '../utils/holiday.dart';
import '../utils/opening_hours.dart';
import '../utils/reorder.dart';
import '../utils/rider_ratings.dart';
import '../utils/share_text.dart';
import '../utils/restaurant_pictures.dart';
import 'dish_sheet.dart';
import 'favorite_button.dart';
import 'news_screen.dart';
import 'order_sheet.dart';
import 'promo_box.dart';
import 'promo_popup.dart';
import 'restaurant_details_screen.dart';
import 'reward_box.dart';
import 'skeleton.dart';
import 'food_picture.dart';
import 'theme.dart';
import 'widgets.dart';

/// A restaurant's page: cover photo and logo, rating, delivery, its deals, then the menu with a
/// search field, section tabs that follow the scrolling, and dishes two in a row. When the
/// restaurant has WhatsApp, dishes can be added to a cart that is sent as a WhatsApp message.
class MenuScreen extends StatefulWidget {
  const MenuScreen({
    super.key,
    required this.restaurantId,
    this.highlightItemId,
    this.openDish = false,
    this.openOrder = false,
    this.orderAgain,
  });

  final String restaurantId;

  /// Opened from a dish in search: scroll to it and highlight it.
  final String? highlightItemId;

  /// Opened from a favourite dish: also show that dish, ready to add to the cart.
  final bool openDish;

  /// Opened from the Cart tab: show the cart page straight away.
  final bool openOrder;

  /// "Order again": the dishes of an earlier order, to put back in the cart.
  final List<String>? orderAgain;

  static Future<void> open(
    BuildContext context,
    String restaurantId, {
    String? itemId,
    bool openDish = false,
    bool openOrder = false,
    List<String>? orderAgain,
  }) =>
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MenuScreen(
            restaurantId: restaurantId,
            highlightItemId: itemId,
            openDish: openDish,
            openOrder: openOrder,
            orderAgain: orderAgain,
          ),
        ),
      );

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late Future<(Restaurant?, List<MenuItem>)> _data;
  late final Future<RatingSummary?> _rating = RestaurantRatingsRepository.instance
      .details(widget.restaurantId)
      .then<RatingSummary?>((d) => d.summary)
      .catchError((_) => null); // ratings are extra

  bool _scrolledToItem = false;
  bool _orderOpened = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _data = () async {
      final r = await RestaurantRepository.instance.restaurant(widget.restaurantId);
      if (r == null) return (null, const <MenuItem>[]);
      return (r, await MenuRepository.instance.menu(widget.restaurantId));
    }();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Restaurant?, List<MenuItem>)>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(appBar: GradientAppBar(), body: StateMessage.error(snap.error!, () => setState(_load)));
        }
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(appBar: GradientAppBar(), body: const Skeleton(SkeletonKind.details));
        }
        final (r, items) = snap.data!;
        if (r == null) {
          return Scaffold(
            appBar: GradientAppBar(),
            body: StateMessage(
              icon: Icons.restaurant,
              title: tr('Restaurant not available'),
              body: tr('This restaurant may have been removed or is awaiting approval.'),
              action: tr('Back'),
              onAction: () => Navigator.pop(context),
            ),
          );
        }
        // Came from the Cart tab: show the order straight away (once).
        if (!_orderOpened && widget.openOrder && items.isNotEmpty) {
          _orderOpened = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) showOrderSheet(context, r);
          });
        }
        if (!_orderOpened && widget.orderAgain != null) {
          _orderOpened = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) orderDishesAgain(context, r, items, widget.orderAgain!);
          });
        }
        final first = !_scrolledToItem;
        _scrolledToItem = true;
        return RestaurantMenuView(
          restaurant: r,
          items: items,
          rating: _rating,
          highlightItemId: widget.highlightItemId,
          scrollToHighlight: first,
          openHighlighted: first && widget.openDish,
        );
      },
    );
  }
}

/// Puts the dishes of an earlier order back in the cart at today's prices and shows the cart. What
/// can't be ordered now is named first. Other dishes already in the cart stay.
Future<void> orderDishesAgain(BuildContext context, Restaurant r, List<MenuItem> menu, List<String> lines) async {
  Future<void> say(String title, String body) => showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('OK')))],
    ),
  );
  // The page says itself that the restaurant isn't taking orders.
  if (!r.hasWhatsapp || !r.takesOrdersAt(DateTime.now())) return;
  final again = Reorder.match(lines, menu, anyDish: r.menuIsSample);
  final cart = OrderCarts.instance.forRestaurant(r.restaurantId)..restaurantName = r.restaurantName;
  for (final (item, quantity) in again.found) {
    cart.setQuantity(item, quantity);
  }
  if (again.missing.isNotEmpty) {
    final names = again.missing.map((n) => '• $n').join('\n');
    await say(
      again.found.isEmpty ? tr('Can’t order this again') : tr('Some dishes aren’t in your cart'),
      '$names\n\n${tr('Not available now, or the restaurant changed its menu. You can pick something else from the menu.')}',
    );
  }
  if (again.found.isNotEmpty && context.mounted) await showOrderSheet(context, r);
}

/// The page itself, once the restaurant and its menu are loaded.
class RestaurantMenuView extends StatefulWidget {
  const RestaurantMenuView({
    super.key,
    required this.restaurant,
    required this.items,
    this.rating,
    this.highlightItemId,
    this.scrollToHighlight = true,
    this.openHighlighted = false,
  });

  final Restaurant restaurant;
  final List<MenuItem> items;
  final Future<RatingSummary?>? rating;
  final String? highlightItemId;
  final bool scrollToHighlight;

  /// Shows the highlighted dish's own sheet too (from a favourite dish).
  final bool openHighlighted;

  @override
  State<RestaurantMenuView> createState() => _RestaurantMenuViewState();
}

class _RestaurantMenuViewState extends State<RestaurantMenuView> {
  static const _coverHeight = 210.0;
  static const _logo = 84.0;
  static const _barHeight = 116.0;

  final _scroll = ScrollController();
  final _tabs = ScrollController();
  final _search = TextEditingController();
  final _keys = <String, GlobalKey>{};
  final _tabKeys = <String, GlobalKey>{};
  String? _active;

  /// While a tapped tab scrolls to its section, the sections passed on the way don't light up.
  bool _jumping = false;

  /// Name in the top bar once the cover is scrolled away.
  bool _collapsed = false;

  Restaurant get r => widget.restaurant;

  /// The codes this restaurant shows to everyone.
  late final Future<List<PromoCode>> _promos = PromoLookup.public(r);

  /// Every visit starts with the restaurant's offer, unless the customer is already somewhere else.
  Future<void> _offerPromo() async {
    final codes = await _promos;
    if (codes.isEmpty || !mounted || _cart == null || ModalRoute.of(context)?.isCurrent == false) return;
    final picked = await showPromoPopup(context, r, codes);
    if (picked != null && mounted) _usePromo(picked);
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    if (_cart != null) WidgetsBinding.instance.addPostFrameCallback((_) => _offerPromo());
    final id = widget.highlightItemId;
    if (id != null && widget.scrollToHighlight) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo('item:$id', alignment: .2));
    }
    if (id != null && widget.openHighlighted) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _showHighlighted(id));
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  void _showHighlighted(String id) {
    if (!mounted) return;
    for (final item in widget.items) {
      if (item.itemId == id) return _open(item);
    }
    toast(context, tr('This dish isn’t on the menu any more.'));
  }

  GlobalKey _key(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  Duration get _slide => MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 350);

  Future<void> _scrollTo(String id, {double alignment = 0}) async {
    final ctx = _keys[id]?.currentContext;
    if (ctx == null) return;
    await Scrollable.ensureVisible(ctx, duration: _slide, curve: Curves.easeOutCubic, alignment: alignment);
  }

  Future<void> _pickSection(String s) async {
    _activate(s);
    _jumping = true;
    await _scrollTo('section:$s');
    _jumping = false;
  }

  void _activate(String s) {
    if (_active == s) return;
    setState(() => _active = s);
    // Keep the lit tab in view.
    final tab = _tabKeys[s]?.currentContext?.findRenderObject();
    if (tab != null && _tabs.hasClients) {
      _tabs.position.ensureVisible(tab, alignment: .3, duration: _slide, curve: Curves.easeOut);
    }
  }

  void _onScroll() {
    final gone = _scroll.offset > _coverHeight;
    if (gone != _collapsed) setState(() => _collapsed = gone);
    if (_jumping) return;
    final edge = MediaQuery.paddingOf(context).top + kToolbarHeight + _barHeight + 24;
    String? now;
    for (final s in MenuRepository.groupByCategory(_shown).keys) {
      final box = _keys['section:$s']?.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      if (now != null && box.localToGlobal(Offset.zero).dy > edge) break;
      now = s;
    }
    if (now != null) _activate(now);
  }

  /// The dishes that match the search field (all of them when it's empty).
  List<MenuItem> get _shown {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) return widget.items;
    return [
      for (final i in widget.items)
        if ('${i.itemName ?? ''} ${i.category ?? ''} ${i.description ?? ''}'.toLowerCase().contains(q)) i,
    ];
  }

  // Order cart: pick dishes, then send them to the restaurant on WhatsApp. Needs WhatsApp.
  // The owner switched "Taking orders" off: no cart, just say so (calling still works).
  OrderCart? get _cart => r.hasWhatsapp && r.takesOrdersAt(DateTime.now())
      ? (OrderCarts.instance.forRestaurant(r.restaurantId)..restaurantName = r.restaurantName)
      : null;

  bool _canAdd(MenuItem i) => _cart != null && (r.menuIsSample || i.isAvailable);

  void _info() => RestaurantDetailsScreen.openInfo(context, r.restaurantId);

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    // The + buttons and the cart bar follow the cart.
    child: ListenableBuilder(
      listenable: OrderCarts.instance,
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.surface,
        body: CustomScrollView(
          controller: _scroll,
          slivers: [
            _top(),
            SliverToBoxAdapter(child: _about()),
            if (widget.items.isEmpty)
              SliverToBoxAdapter(child: _noMenu())
            else ...[
              SliverPersistentHeader(pinned: true, delegate: _BarDelegate(_barHeight, _searchAndTabs())),
              SliverToBoxAdapter(child: _dishes()),
            ],
          ],
        ),
        bottomNavigationBar: _bottom(),
      ),
    ),
  );

  Widget _top() => SliverAppBar(
    pinned: true,
    automaticallyImplyLeading: false,
    backgroundColor: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    expandedHeight: _coverHeight,
    titleSpacing: 12,
    title: Row(
      children: [
        RoundButton(
          icon: Icons.arrow_back,
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onTap: () => Navigator.maybePop(context),
          size: 40,
          shadow: true,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ExcludeSemantics(
            excluding: !_collapsed,
            child: AnimatedOpacity(
              opacity: _collapsed ? 1 : 0,
              duration: const Duration(milliseconds: 180),
              child: Text(
                r.restaurantName ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
            ),
          ),
        ),
        // Heart: save to the account's favourites (guests are asked to log in).
        Material(
          color: AppColors.surface,
          elevation: 3,
          shape: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: IconTheme.merge(
              data: IconThemeData(color: AppColors.primary, size: 21),
              child: FavoriteButton(
                type: Favorite.typeRestaurant,
                itemId: r.restaurantId,
                name: r.restaurantName,
                subtitle: Formatters.locationLine(r),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        RoundButton(
          icon: Icons.info_outline,
          tooltip: tr('Details, map and reviews'),
          onTap: _info,
          size: 40,
          shadow: true,
        ),
        const SizedBox(width: 8),
        Builder(
          builder: (context) => RoundButton(
            icon: Icons.share_outlined,
            tooltip: tr('Share'),
            onTap: () => ShareText.shareRestaurant(context, r),
            size: 40,
            shadow: true,
          ),
        ),
      ],
    ),
    flexibleSpace: FlexibleSpaceBar(
      background: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Positioned.fill(
            bottom: _logo / 2,
            // No photo at all: a soft color (the emoji is in the logo box below).
            child: RestaurantPictures.cover(r) != null
                ? CoverImage(r, height: _coverHeight + 60)
                : DecoratedBox(decoration: BoxDecoration(gradient: AppGradients.header)),
          ),
          Container(
            width: _logo,
            height: _logo,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.outline),
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8, offset: Offset(0, 2))],
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: RestaurantPictures.logo(r) != null
                ? Image(
                    image: RestaurantPictures.image(RestaurantPictures.logo(r)!),
                    width: _logo,
                    height: _logo,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _logoEmoji(),
                  )
                : _logoEmoji(),
          ),
        ],
      ),
    ),
  );

  Widget _logoEmoji() => FoodPicture.fill(FoodPictures.forRestaurant(r.category));

  Widget _about() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          r.restaurantName ?? '',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 23, height: 1.2, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
        ),
        if (notBlank(r.category))
          Text(
            r.category!,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary),
          ),
        const SizedBox(height: 4),
        FutureBuilder<RatingSummary?>(
          future: widget.rating,
          builder: (context, snap) {
            final s = snap.data;
            return InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: _info,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      s == null ? Icons.star_outline_rounded : Icons.star_rounded,
                      size: 20,
                      color: const Color(0xFFFF9800),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        s == null
                            ? tr('No ratings yet')
                            : '${RiderRatings.formatAverage(s.average)}  (${trn(s.count, '1 rating', '{n} ratings')})',
                        style: TextStyle(
                          fontSize: 15,
                          color: AppColors.textPrimary,
                          decoration: s == null ? null : TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 8),
        _deliveryBox(),
        ListenableBuilder(listenable: HomeNews.instance, builder: (context, _) => _deals()),
        if (_cart != null) PromoTickets(restaurant: r, codes: _promos, onPick: _usePromo),
        if (_cart != null) RewardBox(restaurant: r),
        if (Holiday.notice(r, DateTime.now()) case final holiday?) _notice(holiday, AppColors.primaryContainer),
        if (!r.acceptingOrders && !r.closedAt(DateTime.now()))
          _notice(
            trf('🔴 {restaurant} isn’t taking orders right now. You can still see the menu or call them.', {
              'restaurant': r.restaurantName ?? '',
            }),
            AppColors.surfaceVariant,
          ),
        if (r.menuIsSample && widget.items.isNotEmpty)
          _notice(
            '${tr('Sample menu')}\n${trf('These are typical items with estimated prices. {restaurant} hasn’t confirmed '
            'this menu yet, so please confirm items, prices and availability when you contact them.', {'restaurant': r.restaurantName})}',
            AppColors.primaryContainer,
          ),
      ],
    ),
  );

  Widget _notice(String text, Color color) => Container(
    margin: const EdgeInsets.only(top: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
    child: Text(text, style: TextStyle(height: 1.35, color: AppColors.textPrimary)),
  );

  /// Whether they deliver, what it costs and when they're open: what the restaurant said, no guesses.
  Widget _deliveryBox() {
    final hours = OpeningHours.formatRange(r.openingTime, r.closingTime);
    final c = DeliveryFees.amount(r);
    final (title, line) = r.deliveryAvailable == null
        ? (tr('Ask about delivery'), null)
        : !r.isDeliveryConfirmed
        ? (tr('No delivery'), tr('You can collect your order'))
        : (
            tr('Delivery available'),
            c == null
                ? tr('Ask the restaurant about delivery charges')
                : DeliveryFees.isFree(r)
                ? tr('Free delivery')
                : trf('Delivery charges: {amount}', {'amount': c}),
          );
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.textSecondary.withValues(alpha: .35)),
        borderRadius: BorderRadius.circular(14),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _info,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      ),
                      if (line != null) Text(line, style: TextStyle(color: AppColors.primaryDark)),
                      if (r.isDeliveryConfirmed && (r.minOrderAmount ?? 0) > 0)
                        Text(
                          trf('Minimum order for delivery: {amount}', {'amount': Formatters.pkr(r.minOrderAmount!)}),
                          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                        ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          OpenStatusPill(r),
                          Text(
                            hours ?? tr('Timings not provided'),
                            style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  tr('Details'),
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _usePromo(PromoCode p) {
    _cart?.promo = p;
    toast(context, trf('{code} is in your cart: {discount}', {'code': p.code, 'discount': p.label}));
  }

  /// This restaurant's own published deals, as tickets side by side.
  Widget _deals() {
    final deals = [
      for (final NewsPost p in HomeNews.instance.deals)
        if (p.restaurantId == r.restaurantId) p,
    ];
    if (deals.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 92,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final d in deals)
              GestureDetector(
                onTap: () => NewsScreen.open(context),
                child: Container(
                  width: 210,
                  margin: const EdgeInsetsDirectional.only(end: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(14)),
                  child: MediaQuery.withClampedTextScaling(
                    maxScaleFactor: 1.15,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '🏷️ ${d.title}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                        ),
                        const SizedBox(height: 4),
                        Expanded(
                          child: Text(
                            d.body,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 13, height: 1.3, color: AppColors.textPrimary),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _noMenu() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    child: Column(
      children: [
        StateMessage(
          icon: Icons.menu_book_outlined,
          title: tr('Food Menu'),
          body: tr('This restaurant hasn’t added its menu yet. Call or WhatsApp them to ask what’s available.'),
          action: tr('Details, map and reviews'),
          onAction: _info,
        ),
      ],
    ),
  );

  /// Stays at the top while the menu scrolls: search and one tab per section.
  Widget _searchAndTabs() {
    final sections = MenuRepository.groupByCategory(_shown).keys.toList();
    final active = sections.contains(_active) ? _active : sections.firstOrNull;
    return Material(
      color: AppColors.surface,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: SizedBox(
                height: 48,
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: tr('Search menu'),
                    prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: tr('Clear'),
                            onPressed: () => setState(_search.clear),
                            icon: const Icon(Icons.close, size: 20),
                          ),
                    fillColor: AppColors.surfaceVariant,
                    contentPadding: EdgeInsets.zero,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(24),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                controller: _tabs,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [for (final s in sections) _tab(s, s == active)],
                ),
              ),
            ),
            Divider(height: 1, color: AppColors.outline),
          ],
        ),
      ),
    );
  }

  Widget _tab(String s, bool on) => Semantics(
    selected: on,
    button: true,
    child: InkWell(
      key: _tabKeys.putIfAbsent(s, GlobalKey.new),
      onTap: () => _pickSection(s),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(width: 3, color: on ? AppColors.textPrimary : Colors.transparent)),
        ),
        child: Text(
          s,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.bold,
            color: on ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ),
    ),
  );

  Widget _dishes() {
    final sections = MenuRepository.groupByCategory(_shown);
    if (sections.isEmpty) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 40, 24, 200),
        child: Text(
          trf('No dish matches “{text}”.', {'text': _search.text.trim()}),
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final columns = (box.maxWidth / 200).round().clamp(2, 4);
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final e in sections.entries) ...[
                Padding(
                  key: _key('section:${e.key}'),
                  padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
                  child: Text(
                    e.key,
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
                  ),
                ),
                for (var i = 0; i < e.value.length; i += columns)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 18),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var c = 0; c < columns; c++) ...[
                          if (c > 0) const SizedBox(width: 12),
                          Expanded(child: i + c < e.value.length ? _dish(e.value[i + c]) : const SizedBox()),
                        ],
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }

  /// One dish: a square photo with + (or how many are in the cart), its name and price.
  Widget _dish(MenuItem item) {
    final can = _canAdd(item);
    final cart = _cart;
    final q = can ? cart!.quantityOfDish(item) : 0;
    final lit = item.itemId == widget.highlightItemId;
    return Column(
      key: _key('item:${item.itemId}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Material(
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                  side: BorderSide(
                    color: lit || q > 0 ? AppColors.primary : AppColors.outline,
                    width: lit || q > 0 ? 2 : 1,
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Semantics(
                  button: true,
                  label: item.itemName,
                  child: InkWell(
                    onTap: () => _open(item),
                    child: Padding(padding: const EdgeInsets.all(1), child: DishPicture(item)),
                  ),
                ),
              ),
              if (can)
                PositionedDirectional(
                  end: 8,
                  bottom: 8,
                  child: item.hasChoices && q > 0
                      ? _inCart(item, q)
                      : q == 0
                      ? RoundButton(
                          icon: Icons.add,
                          tooltip: trf('Add {item} to your order', {'item': item.itemName}),
                          onTap: () => item.hasChoices ? _open(item) : cart!.change(item, 1),
                          size: 40,
                          shadow: true,
                        )
                      : Material(
                          color: AppColors.surface,
                          elevation: 3,
                          borderRadius: BorderRadius.circular(20),
                          child: CartStepper(
                            quantity: q,
                            itemName: item.itemName,
                            onMinus: () => cart!.change(item, -1),
                            onPlus: () => cart!.change(item, 1),
                          ),
                        ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _open(item),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.itemName ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 15, height: 1.25, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
              ),
              if (item.isDeal)
                Text(
                  item.dealText,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, height: 1.3, color: AppColors.textSecondary),
                ),
              const SizedBox(height: 3),
              Text(
                '${Formatters.dishPrice(item)}${r.menuIsSample ? ' ${tr('(est.)')}' : ''}',
                style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
              ),
              if (item.saving > 0) OldPrice(item),
              if (!r.menuIsSample && !item.isAvailable)
                Padding(padding: const EdgeInsets.only(top: 4), child: Pill(tr('Not available'))),
            ],
          ),
        ),
      ],
    );
  }

  /// How many of a dish with sizes or extras are in the cart; tapping adds another one.
  Widget _inCart(MenuItem item, int q) => Tooltip(
    message: trf('Add {item} to your order', {'item': item.itemName}),
    child: Semantics(
      button: true,
      label: trf('{n} of {item} in your order', {'n': q, 'item': item.itemName ?? ''}),
      excludeSemantics: true,
      child: Material(
        color: AppColors.primary,
        elevation: 3,
        borderRadius: BorderRadius.circular(20),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(item),
          child: Container(
            constraints: const BoxConstraints(minWidth: 40),
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            alignment: Alignment.center,
            child: Text(
              '$q',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
        ),
      ),
    ),
  );

  void _open(MenuItem item) =>
      showDishSheet(context, restaurant: r, item: item, menu: widget.items, cart: _canAdd(item) ? _cart : null);

  /// The cart once something is in it; otherwise Call and WhatsApp.
  Widget _bottom() {
    final cart = _cart;
    final hasOrder = cart != null && !cart.isEmpty;
    final canCall = notBlank(r.phoneNumber), canChat = r.hasWhatsapp;
    final Widget child;
    if (hasOrder) {
      child = FilledButton(
        style: gradientButtonStyle(AppGradients.button, minimumSize: const Size.fromHeight(52)),
        onPressed: () => showOrderSheet(context, r),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 1.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Text('${cart.count}'),
            ),
            const SizedBox(width: 10),
            Expanded(child: Center(heightFactor: 1, child: OneLineText(tr('View your cart')))),
            const SizedBox(width: 10),
            Text(Formatters.pkr(cart.total)),
          ],
        ),
      );
    } else if (canCall || canChat) {
      child = Row(
        children: [
          if (canCall)
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Contact.dial(context, r.phoneNumber),
                icon: const Icon(Icons.call),
                label: OneLineText(tr('Call')),
              ),
            ),
          if (canCall && canChat) const SizedBox(width: 8),
          if (canChat)
            Expanded(
              child: FilledButton.icon(
                style: gradientButtonStyle(AppGradients.rider),
                onPressed: () => Contact.whatsApp(context, r.whatsappNumber, Contact.restaurantMessage),
                icon: const Icon(Icons.chat),
                label: OneLineText(tr('Order on WhatsApp')),
              ),
            ),
        ],
      );
    } else {
      child = Text(
        tr('Contact number not available yet.'),
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.textSecondary),
      );
    }
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.outline)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: const EdgeInsets.fromLTRB(16, 10, 16, 10), child: child),
      ),
    );
  }
}

class _BarDelegate extends SliverPersistentHeaderDelegate {
  const _BarDelegate(this.height, this.child);

  final double height;
  final Widget child;

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) =>
      SizedBox(height: height, child: child);

  @override
  bool shouldRebuild(_BarDelegate old) => true;
}
