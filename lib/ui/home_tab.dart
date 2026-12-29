import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/news_post.dart';
import '../notifications/app_notifications.dart';
import '../notifications/order_alerts.dart';
import '../repositories/app_data.dart';
import '../repositories/backend.dart';
import '../repositories/data_repository.dart';
import '../repositories/home_news.dart';
import '../repositories/last_order.dart';
import '../repositories/order_requests.dart';
import '../repositories/places_repository.dart';
import '../repositories/selected_city.dart';
import '../repositories/user_location.dart';
import '../utils/contact.dart';
import '../utils/food_pictures.dart';
import '../utils/formatters.dart';
import '../utils/order_time.dart';
import '../utils/receipt.dart';
import '../utils/rider_safety.dart';
import 'cart_refresh.dart';
import 'app_sounds.dart';
import 'food_art.dart';
import 'home_promo.dart';
import 'location_check.dart';
import 'map_screen.dart';
import 'delivery_code.dart';
import 'menu_screen.dart';
import 'order_cancel.dart';
import 'order_problem.dart';
import 'news_screen.dart';
import 'notifications_screen.dart';
import 'orders_screen.dart';
import 'receipt_screen.dart';
import 'restaurant_details_screen.dart';
import 'restaurant_list_screen.dart';
import 'restaurant_ratings.dart';
import 'restaurant_registration_screen.dart';
import 'rider_dialogs.dart';
import 'shell.dart';
import 'skeleton.dart';
import 'tap_guide.dart';
import 'food_picture.dart';
import 'theme.dart';
import 'widgets.dart';

/// Home: the user's city, search, the last order, categories, featured, popular dishes, riders, newest restaurants.
class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  static const _newLimit = 10;
  static const _dishLimit = 10;
  static const _dishMinRestaurants = 2;
  static const _newsLimit = 4;

  @override
  Widget build(BuildContext context) {
    final data = AppData.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([
        data,
        SelectedCity.instance,
        CityRepository.instance,
        CategoryRepository.instance,
        UserLocation.instance,
        HomeNews.instance,
      ]),
      builder: (context, _) {
        final city = SelectedCity.instance.city;
        final cityId = city?.cityId;
        HomeNews.instance.want(cityId);
        final label = city?.cityName ?? tr('All Cities');
        final inCity = data.inCity(cityId);
        final featured = RestaurantRepository.featured(data.restaurants, cityId);
        final newest = RestaurantRepository.newest(data.restaurants, cityId, _newLimit);
        final dishes = DishStats.popularDishes(inCity, data.menuItems, _dishMinRestaurants, _dishLimit);
        String? problem;
        if (!data.loaded && data.error != null) {
          problem = data.error is NotConfiguredException
              ? tr('Restaurant data isn’t connected yet')
              : tr('Couldn’t load restaurants');
        }
        String emptyOr(String message) => problem ?? message;

        final deals = HomeNews.instance.deals;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppColors.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
          child: ColoredBox(
            color: AppColors.surface,
            child: CartRefresh(
              onRefresh: () => Future.wait([data.reload(), HomeNews.instance.want(cityId, refresh: true)]),
              child: GuideTarget('list_home', child: ListView(
                padding: const EdgeInsets.only(bottom: 88),
                children: [
                  _header(context, label, cityId),
                  GuideTarget('home_shortcuts', child: _shortcuts(context, cityId)),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                    child: Divider(height: 1, color: AppColors.outline),
                  ),
                  // Your last WhatsApp order (shown for a day after sending).
                  const _LastOrderCard(),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 118,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      children: [
                        for (final c in CategoryRepository.instance.activeCategories)
                          _CategoryBubble(
                            name: c.categoryName,
                            imageUrl: c.categoryImage,
                            onTap: () => RestaurantListScreen.open(context, cityId: cityId, category: c.categoryName),
                          ),
                      ],
                    ),
                  ),
                  if (deals.isNotEmpty) ...[
                    SectionHeader(tr('Deals from restaurants'), onSeeAll: () => NewsScreen.open(context)),
                    _deals(context, deals),
                  ],
                  SectionHeader(
                    tr('Featured Restaurants'),
                    onSeeAll: () => RestaurantListScreen.open(context, cityId: cityId),
                  ),
                  if (data.loading)
                    const Skeleton(SkeletonKind.strip)
                  else if (featured.isEmpty)
                    EmptyCard(emptyOr(trf('No featured restaurants in {city} yet.', {'city': label})))
                  else
                    _restaurantStrip(context, featured),
                  SectionHeader(tr('Popular Food Items')),
                  if (data.loading || (dishes.isEmpty && data.loadingMenus && problem == null))
                    const Skeleton(SkeletonKind.dishes)
                  else if (dishes.isEmpty)
                    EmptyCard(emptyOr(trf('Food menus from restaurants in {city} will appear here.', {'city': label})))
                  else ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        trf('Dishes offered by the most restaurants in {city}', {'city': label}),
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                    SizedBox(
                      height: TallCard.height,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        children: [
                          for (final (i, d) in dishes.indexed)
                            TallCard(
                              index: i,
                              title: d.name,
                              subtitle:
                                  '${DishStats.priceRange(d)}${d.estimated ? ' ${tr('(est.)')}' : ''}\n${restaurantCount(d.restaurantCount)}',
                              picture: _CardPicture(FoodPictures.forDish(d.name, d.section)),
                              onTap: () => Shell.openSearch(context, d.name),
                            ),
                        ],
                      ),
                    ),
                  ],
                  _banner(
                    icon: Icons.delivery_dining,
                    title: tr('Find Food Delivery Riders'),
                    body: tr('Contact verified local riders directly and arrange delivery yourself.'),
                    action: tr('Find riders'),
                    background: AppGradients.softGreen,
                    color: AppColors.secondary,
                    onTap: () => Shell.goTo(context, ShellTab.riders),
                  ),
                  SectionHeader(
                    tr('Newly Registered Restaurants'),
                    onSeeAll: () => RestaurantListScreen.open(context, cityId: cityId),
                  ),
                  if (data.loading)
                    const Skeleton(SkeletonKind.strip)
                  else if (newest.isEmpty)
                    EmptyCard(emptyOr(trf('No restaurants registered in {city} yet.', {'city': label})))
                  else
                    _restaurantStrip(context, newest),
                  _banner(
                    icon: Icons.storefront,
                    title: tr('Own a restaurant?'),
                    body: tr('List your restaurant and menu on City Food Cart for free.'),
                    action: tr('Register restaurant'),
                    background: AppGradients.soft,
                    color: AppColors.primaryDark,
                    onTap: () => RestaurantRegistrationScreen.open(context),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                    child: FilledButton.icon(
                      onPressed: () => RestaurantListScreen.open(context, cityId: cityId),
                      icon: const Icon(Icons.restaurant),
                      label: OneLineText(
                        inCity.isEmpty
                            ? tr('Browse restaurants')
                            : trn(inCity.length, 'Browse 1 restaurant', 'Browse {n} restaurants'),
                      ),
                    ),
                  ),
                ],
              )),
            ),
          ),
        );
      },
    );
  }

  /// The soft colored top: city, bell, search, sliding banners, then the page's rounded top edge.
  Widget _header(BuildContext context, String label, String? cityId) => Container(
    decoration: BoxDecoration(gradient: AppGradients.soft),
    padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top + 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 8, 0),
          child: Row(
            children: [
              Expanded(
                child: GuideTarget('home_city', child: Semantics(
                  button: true,
                  hint: tr('Choose your city'),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: UserLocation.instance.checking ? null : () => pickCity(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.place, size: 22, color: AppColors.primary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              if (UserLocation.instance.checking)
                                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                              else
                                // The "down" arrow (turned, so it's an icon every installed app has).
                                Directionality(
                                  textDirection: TextDirection.ltr,
                                  child: RotatedBox(
                                    quarterTurns: 1,
                                    child: Icon(Icons.chevron_right, size: 24, color: AppColors.textPrimary),
                                  ),
                                ),
                            ],
                          ),
                          Text(
                            UserLocation.instance.checking
                                ? tr('Finding your location…')
                                : tr('Showing restaurants in this city'),
                            style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                )),
              ),
              // Notifications, with a dot while there are unread ones.
              ListenableBuilder(
                listenable: AppNotifications.instance..load(),
                builder: (context, _) {
                  final unread = AppNotifications.instance.unreadCount;
                  return IconButton(
                    tooltip: unread > 0 ? trf('Notifications, {n} unread', {'n': unread}) : tr('Notifications'),
                    onPressed: () => NotificationsScreen.open(context),
                    icon: Badge(
                      isLabelVisible: unread > 0,
                      smallSize: 9,
                      backgroundColor: Colors.redAccent,
                      child: Icon(Icons.notifications_none, size: 26, color: AppColors.textPrimary),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: GuideTarget('home_search', child: Material(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(26),
            child: InkWell(
              borderRadius: BorderRadius.circular(26),
              onTap: () => Shell.openSearch(context, null),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                child: Row(
                  children: [
                    Icon(Icons.search, color: AppColors.textPrimary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        tr('Search restaurants or food…'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 15, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )),
        ),
        PromoSlider(_slides(context, cityId)),
        Container(
          height: 22,
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          ),
        ),
      ],
    ),
  );

  /// Published news first, then what the app itself offers. No made-up discounts.
  List<PromoSlide> _slides(BuildContext context, String? cityId) {
    Widget emoji(String e) => ExcludeSemantics(
      child: MediaQuery.withNoTextScaling(child: Text(e, style: const TextStyle(fontSize: 84))),
    );
    return [
      for (final p in HomeNews.instance.announcements.take(_newsLimit))
        PromoSlide(
          title: p.title,
          action: tr('Read more'),
          picture: notBlank(p.imageUrl)
              ? ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: Image.network(
                    p.imageUrl!,
                    width: 128,
                    height: 128,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => emoji('📣'),
                  ),
                )
              : emoji('📣'),
          onTap: () => NewsScreen.open(context),
        ),
      PromoSlide(
        title: tr('Hungry? Order from restaurants near you'),
        action: tr('Order now'),
        picture: const FoodArt(FoodArt.cart, size: 132),
        onTap: () => RestaurantListScreen.open(context, cityId: cityId),
      ),
      PromoSlide(
        title: tr('Need a rider? Find one in your city'),
        action: tr('Find riders'),
        picture: const FoodPicture('motor_scooter', size: 112),
        onTap: () => Shell.goTo(context, ShellTab.riders),
      ),
      PromoSlide(
        title: tr('Own a restaurant? List your menu for free'),
        action: tr('Register restaurant'),
        picture: emoji('🏪'),
        onTap: () => RestaurantRegistrationScreen.open(context),
      ),
    ];
  }

  /// Round-cornered pictures with a label: the app's main places.
  Widget _shortcuts(BuildContext context, String? cityId) {
    Widget one(String picture, String label, VoidCallback onTap) => InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SizedBox(
        width: 78,
        child: Column(
          children: [
            FoodPicture(picture, size: 48),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, height: 1.2, color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          one('label', tr('News & deals'), () => NewsScreen.open(context)),
          one('plate', tr('Restaurants'), () => Shell.goTo(context, ShellTab.restaurants)),
          one('motor_scooter', tr('Riders'), () => Shell.goTo(context, ShellTab.riders)),
          one('world_map', tr('Map'), () => MapScreen.open(context, cityId)),
          one('receipt', tr('My orders'), () => OrdersScreen.open(context)),
        ],
      ),
    );
  }

  /// Deals sent by restaurants (published by the administrator).
  Widget _deals(BuildContext context, List<NewsPost> deals) => SizedBox(
    height: TallCard.height,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        for (final (i, d) in deals.indexed)
          TallCard(
            index: i,
            title: d.title,
            subtitle: d.restaurantName ?? '',
            picture: notBlank(d.imageUrl)
                ? Image.network(d.imageUrl!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const _CardPicture('label'))
                : const _CardPicture('label'),
            onTap: () => RestaurantDetailsScreen.open(context, d.restaurantId!),
          ),
      ],
    ),
  );

  Widget _restaurantStrip(BuildContext context, List<Restaurant> list) => SizedBox(
    height: 240,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      itemCount: list.length,
      itemBuilder: (context, i) =>
          RestaurantCompactCard(list[i], onTap: () => RestaurantDetailsScreen.open(context, list[i].restaurantId)),
    ),
  );

  Widget _banner({
    required IconData icon,
    required String title,
    required String body,
    required String action,
    required Gradient background,
    required Color color,
    required VoidCallback onTap,
  }) => Container(
    margin: const EdgeInsets.fromLTRB(16, 24, 16, 0),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(gradient: background, borderRadius: BorderRadius.circular(18)),
    child: Row(
      children: [
        Icon(icon, size: 44, color: color),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: color),
              ),
              const SizedBox(height: 4),
              Text(body),
              const SizedBox(height: 8),
              FilledButton(
                style: color == AppColors.secondary ? gradientButtonStyle(AppGradients.rider) : null,
                onPressed: onTap,
                child: OneLineText(action),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _CategoryBubble extends StatelessWidget {
  const _CategoryBubble({required this.name, this.imageUrl, required this.onTap});

  final String name;
  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final emoji = FoodPicture.fill(FoodPictures.forCategory(name));
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: SizedBox(
        width: 88,
        child: Column(
          children: [
            Container(
              width: 74,
              height: 74,
              alignment: Alignment.center,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border.all(color: AppColors.outline),
                borderRadius: BorderRadius.circular(18),
              ),
              // The admin's category picture when set, otherwise the app's photo.
              child: notBlank(imageUrl)
                  ? Image.network(imageUrl!, width: 74, height: 74, fit: BoxFit.cover, errorBuilder: (_, _, _) => emoji)
                  : emoji,
            ),
            const SizedBox(height: 6),
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.2,
              child: Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.5, height: 1.2, color: AppColors.textPrimary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The picture at the bottom of a tall card: a food photo fills it, a drawing keeps some space around it.
class _CardPicture extends StatelessWidget {
  const _CardPicture(this.name);

  final String name;

  @override
  Widget build(BuildContext context) => FoodPicture.drawings.contains(name)
      ? Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: FittedBox(child: FoodPicture(name, size: 128)),
        )
      : Padding(padding: const EdgeInsets.only(top: 8), child: FoodPicture.fill(name));
}

/// The last order sent on WhatsApp (for a day after sending): what, when, and quick follow-ups.
class _LastOrderCard extends StatefulWidget {
  const _LastOrderCard();

  @override
  State<_LastOrderCard> createState() => _LastOrderCardState();
}

class _LastOrderCardState extends State<_LastOrderCard> {
  Timer? _tick;

  /// The restaurant's answer, followed live (one subscription per order request).
  Stream<OrderRequest?>? _answer;
  String? _answerId;

  /// The order's step as last seen on this card (null until the first answer arrives).
  String? _heard;

  /// The restaurant's step, for the Cancel button; null while waiting or with WhatsApp only.
  final _step = ValueNotifier<String?>(null);

  /// The order as the restaurant has it, for the receipt; null while it isn't known.
  final _order = ValueNotifier<OrderRequest?>(null);

  void _setOrder(OrderRequest? r) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _order.value = r;
  });

  void _setStep(String? status) {
    if (_step.value == status) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _step.value = status;
    });
  }

  /// "Cancel order" until the restaurant confirms; then only a call can cancel it.
  Widget _cancelButton(LastOrderRecord o) => ValueListenableBuilder<String?>(
    valueListenable: _step,
    builder: (context, status, _) {
      final style = TextButton.styleFrom(foregroundColor: AppColors.textSecondary);
      if (status == null || status == OrderRequests.statusSent) {
        return TextButton.icon(
          style: style,
          onPressed: () => OrderCancel.cancel(context, o),
          icon: const Icon(Icons.cancel_outlined),
          label: OneLineText(tr('Cancel order')),
        );
      }
      if (!OrderRequests.canAssignRider(status) || !notBlank(o.phone)) return const SizedBox.shrink();
      return TextButton.icon(
        style: style,
        onPressed: () => Contact.dial(context, o.phone),
        icon: const Icon(Icons.phone_disabled_outlined),
        label: OneLineText(tr('Call to cancel')),
      );
    },
  );

  /// A sound when the order moves on (confirmed, rider, ready, delivered) while it's on screen.
  void _soundIfMoved(OrderRequest? r) {
    if (r == null) return;
    final key = OrderRequests.progressKey(r);
    final before = _heard;
    _heard = key;
    if (before == null || before == key || r.isWaiting) return;
    final m = OrderAlerts.answerMessage(
      LastOrder.instance.recent(DateTime.now())?.restaurantName ?? '',
      r,
      before: OrderRequests.statusOfKey(before),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => AppSounds.orderStep(m.title, m.body));
  }

  Stream<OrderRequest?> _answerFor(String id) {
    if (_answerId != id || _answer == null) {
      _answerId = id;
      _answer = OrderRequests.watch(id);
    }
    return _answer!;
  }

  /// The two steps and the hint under them. No order request = WhatsApp only (the restaurant has
  /// no owner login); otherwise waiting, confirmed (with the ready time) or declined.
  Widget _status(BuildContext context, LastOrderRecord o, Widget Function(String, Color, Color) step) {
    // Each badge gets at most half the row, less the line between them (its text shrinks to fit).
    Widget row(Widget second, Color line) => LayoutBuilder(
      builder: (_, box) {
        Widget badge(Widget child) => ConstrainedBox(
          constraints: BoxConstraints(maxWidth: (box.maxWidth - 24) / 2),
          child: child,
        );
        return Row(
          children: [
            badge(step(tr('✓ Sent on WhatsApp'), AppColors.secondaryContainer, AppColors.secondary)),
            Expanded(
              child: Container(height: 2, margin: const EdgeInsets.symmetric(horizontal: 6), color: line),
            ),
            badge(second),
          ],
        );
      },
    );
    Widget hint(String text) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(text, style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary)),
    );
    // "For later: Today, 8:30 PM", until it's delivered.
    Widget? later(OrderRequest? r) => r?.scheduledFor == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '🕗 ${trf('For later: {time}', {'time': OrderTime.label(r!.scheduledFor!, DateTime.now())})}',
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
            ),
          );
    final restaurant = o.restaurantName.isEmpty ? tr('the restaurant') : o.restaurantName;
    final whatsAppOnly = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row(step(tr('Restaurant confirms'), AppColors.primaryContainer, AppColors.primaryDark), AppColors.outline),
        hint(tr('The restaurant replies on WhatsApp to confirm your order and delivery time.')),
      ],
    );
    final id = LastOrder.instance.requestId;
    if (id == null || !Backend.isConfigured) {
      _setStep(null);
      _setOrder(null);
      return whatsAppOnly;
    }
    return StreamBuilder<OrderRequest?>(
      stream: _answerFor(id),
      builder: (context, snap) {
        if (snap.hasError) return whatsAppOnly;
        final r = snap.data;
        _setStep(r?.id == id ? r?.status : null);
        _setOrder(r?.id == id ? r : null);
        // What the customer tells the rider at the door.
        final code = r != null && r.needsCode && OrderRequests.canAssignRider(r.status)
            ? DeliveryCodeBox(r.id)
            : null;
        // Seen here: the background check won't announce it again.
        if (r != null && !r.isWaiting) OrderAlerts.answerSeen(OrderRequests.progressKey(r));
        _soundIfMoved(r);
        // The rider the restaurant picked (while it's on the way, not after it's delivered).
        final rider = r != null && r.hasRider && OrderRequests.canAssignRider(r.status)
            ? Container(
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 4, 4, 4),
                decoration: BoxDecoration(
                  color: RiderColors.onlineContainer(context),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(trf('🛵 Your rider: {rider}', {'rider': r.riderLine})),
                          if (r.riderAccepted || r.riderDeclined)
                            Text(
                              r.riderPickedUp
                                  ? tr('🛍️ Has your food, on the way to you')
                                  : r.riderAccepted
                                  ? tr('✅ Accepted your delivery')
                                  : tr('Can’t come. The restaurant will pick another rider.'),
                              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                            ),
                        ],
                      ),
                    ),
                    if ((r.riderPhone ?? '').isNotEmpty)
                      TextButton(
                        onPressed: () => Contact.dial(context, r.riderPhone),
                        child: OneLineText(tr('Call rider')),
                      ),
                  ],
                ),
              )
            : null;
        if (r != null && r.isReady) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OrderTracker(step: 2),
              ?later(r),
              hint(
                r.riderPickedUp
                    ? trf('{rider} collected your order from {restaurant}. Keep your phone near you.', {
                        'restaurant': restaurant,
                        'rider': r.riderName ?? '',
                      })
                    : r.hasRider && !r.riderDeclined
                    ? trf('{restaurant} says your order is ready. {rider} is bringing it.', {
                        'restaurant': restaurant,
                        'rider': r.riderName ?? '',
                      })
                    : trf('{restaurant} says your order is ready.', {'restaurant': restaurant}),
              ),
              ?rider,
              ?code,
              OrderProblemLine(r),
            ],
          );
        }
        if (r != null && r.isDelivered) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OrderTracker(step: 3),
              hint(trf('🎉 Delivered. Enjoy your meal from {restaurant}!', {'restaurant': restaurant})),
              if (r.restaurantId.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.tonalIcon(
                    onPressed: () => showRateRestaurantDialog(
                      context,
                      restaurantId: r.restaurantId,
                      restaurantName: restaurant,
                      orderId: r.id,
                    ),
                    icon: const Icon(Icons.star_outline_rounded),
                    label: OneLineText(trf('Rate {name}', {'name': restaurant})),
                  ),
                ),
              OrderProblemLine(r),
            ],
          );
        }
        if (r != null && r.isConfirmed) {
          final readyAt = r.readyAt;
          final time = readyAt == null
              ? null
              : MaterialLocalizations.of(context).formatTimeOfDay(
                  TimeOfDay.fromDateTime(readyAt),
                  alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
                );
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const OrderTracker(step: 1),
              hint(
                r.scheduledFor != null
                    ? trf('🎉 {restaurant} confirmed your order for {time}.', {
                        'restaurant': restaurant,
                        'time': OrderTime.label(r.scheduledFor!, DateTime.now()),
                      })
                    : time == null
                    ? trf('🎉 {restaurant} confirmed your order.', {'restaurant': restaurant})
                    : trf('🎉 {restaurant} confirmed your order. Ready in about {n} min (around {time}).', {
                        'restaurant': restaurant,
                        'n': r.readyInMinutes,
                        'time': time,
                      }),
              ),
              ?rider,
              ?code,
              OrderProblemLine(r),
            ],
          );
        }
        if (r != null && r.isNotTaken) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row(step(tr('Not taken'), AppColors.surfaceVariant, AppColors.textSecondary), AppColors.textSecondary),
              hint(
                trf('{restaurant} says you didn’t take this order. If that’s wrong, call them.', {
                  'restaurant': restaurant,
                }),
              ),
            ],
          );
        }
        if (r != null && r.isDeclined) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              row(step(tr('Not accepted'), AppColors.surfaceVariant, AppColors.textSecondary), AppColors.textSecondary),
              hint(OrderRequests.declinedText(r, restaurant)),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const OrderTracker(step: 0),
            ?later(r),
            hint(
              trf('{restaurant} confirms your order here in the app. You’ll see it on this card as soon as they do.', {
                'restaurant': restaurant,
              }),
            ),
          ],
        );
      },
    );
  }

  @override
  void initState() {
    super.initState();
    LastOrder.instance.load();
    // Keeps "sent 5 min ago" current, and hides the card once it is a day old.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _step.dispose();
    _order.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: LastOrder.instance,
    builder: (context, _) {
      final now = DateTime.now();
      final o = LastOrder.instance.current(now);
      if (o == null) return const SizedBox.shrink();
      final time = MaterialLocalizations.of(context).formatTimeOfDay(
        TimeOfDay.fromDateTime(o.sentAt),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
      final hasWhatsApp = notBlank(o.whatsapp);
      final hasPhone = notBlank(o.phone);
      Widget step(String text, Color background, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
        child: OneLineText(
          text,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color),
        ),
      );
      return Card(
        margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: AppColors.primary, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('YOUR ORDER'),
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                  IconButton(
                    tooltip: tr('Hide this order'),
                    onPressed: () {
                      LastOrder.instance.dismiss();
                      // Hidden: no "did they confirm?" reminder for it either (as on Android).
                      AppNotifications.instance.cancelOrderReminder();
                    },
                    icon: Icon(Icons.close, size: 20, color: AppColors.textSecondary),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(gradient: AppGradients.soft, shape: BoxShape.circle),
                          child: const ExcludeSemantics(child: Text('🧾', style: TextStyle(fontSize: 22))),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                o.restaurantName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                LastOrder.metaText(o, now, time),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      o.lines.join('\n'),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(height: 1.3),
                    ),
                    if (RiderSafety.isValidPickupCode(o.pickupCode)) ...[
                      const SizedBox(height: 8),
                      // With a delivery code this one is only the order's number: two codes would confuse.
                      ValueListenableBuilder<OrderRequest?>(
                        valueListenable: _order,
                        builder: (_, r, _) => Text(
                          r != null && r.needsCode
                              ? trf('Order {code}', {'code': o.pickupCode})
                              : trf('Pickup code: {code} · tell it only to your rider', {'code': o.pickupCode}),
                          style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    // Progress: sent → the restaurant confirms (in the app, live, or on WhatsApp)
                    _status(context, o, step),
                    if (hasWhatsApp || hasPhone) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (hasWhatsApp)
                            Expanded(
                              child: FilledButton.icon(
                                style: gradientButtonStyle(AppGradients.rider),
                                onPressed: () => Contact.whatsApp(context, o.whatsapp, LastOrder.askMessage(time)),
                                icon: const Icon(Icons.chat),
                                label: OneLineText(tr('Ask for update')),
                              ),
                            ),
                          if (hasWhatsApp && hasPhone) const SizedBox(width: 10),
                          if (hasPhone)
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: () => Contact.dial(context, o.phone),
                                icon: const Icon(Icons.call),
                                label: OneLineText(tr('Call')),
                              ),
                            ),
                        ],
                      ),
                    ],
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: () => MenuScreen.open(context, o.restaurantId, orderAgain: o.lines),
                          icon: const Icon(Icons.receipt_long_outlined),
                          label: OneLineText(tr('Order again')),
                        ),
                        ValueListenableBuilder<OrderRequest?>(
                          valueListenable: _order,
                          builder: (context, r, _) => r == null || !Receipt.canShow(r)
                              ? const SizedBox.shrink()
                              : TextButton.icon(
                                  onPressed: () => ReceiptScreen.open(context, Receipt.of(r, phone: o.phone)),
                                  icon: const Icon(Icons.share_outlined),
                                  label: OneLineText(tr('Receipt')),
                                ),
                        ),
                        _cancelButton(o),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// The order's progress for the customer: Sent → Preparing → Ready → Delivered. Done steps are
/// filled, the line grows to the current step, and the current step gently pulses.
class OrderTracker extends StatefulWidget {
  const OrderTracker({super.key, required this.step});

  /// 0 sent (waiting), 1 preparing, 2 ready, 3 delivered.
  final int step;

  @override
  State<OrderTracker> createState() => _OrderTrackerState();
}

class _OrderTrackerState extends State<OrderTracker> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !MediaQuery.of(context).disableAnimations && widget.step < 3) _pulse.repeat(reverse: true);
    });
  }

  @override
  void didUpdateWidget(OrderTracker old) {
    super.didUpdateWidget(old);
    if (widget.step >= 3) _pulse.stop();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final green = RiderColors.onlineText(context);
    final steps = [
      (Icons.receipt_long_outlined, tr('Sent')),
      (Icons.restaurant_menu, tr('Preparing')),
      (Icons.delivery_dining, tr('Ready')),
      (Icons.home, tr('Delivered')),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: widget.step / (steps.length - 1)),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, progress, _) => LayoutBuilder(
          builder: (context, box) {
            const dot = 34.0;
            final lineWidth = box.maxWidth - dot;
            return Stack(
              children: [
                // The track and the filled part, behind the dots.
                Positioned(
                  left: dot / 2,
                  right: dot / 2,
                  top: dot / 2 - 2,
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(color: AppColors.outline, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Positioned(
                  left: dot / 2,
                  top: dot / 2 - 2,
                  child: Container(
                    width: lineWidth * progress,
                    height: 4,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [AppColors.primary, green]),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final (i, (icon, label)) in steps.indexed)
                      SizedBox(
                        width: 64,
                        child: Column(
                          children: [
                            AnimatedBuilder(
                              animation: _pulse,
                              builder: (context, child) => Transform.scale(
                                scale: i == widget.step && widget.step < 3 ? 1 + 0.08 * _pulse.value : 1,
                                child: child,
                              ),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 400),
                                width: dot,
                                height: dot,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: i <= widget.step ? (i == 3 ? green : AppColors.primary) : AppColors.surface,
                                  border: Border.all(
                                    color: i <= widget.step ? Colors.transparent : AppColors.outline,
                                    width: 2,
                                  ),
                                  boxShadow: i == widget.step
                                      ? [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 10)]
                                      : null,
                                ),
                                child: Icon(
                                  icon,
                                  size: 18,
                                  color: i <= widget.step ? Colors.white : AppColors.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: i == widget.step ? FontWeight.bold : FontWeight.normal,
                                color: i <= widget.step ? AppColors.textPrimary : AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
