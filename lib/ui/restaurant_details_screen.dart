import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../repositories/data_repository.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/opening_hours.dart';
import '../utils/share_text.dart';
import 'favorite_button.dart';
import 'menu_screen.dart';
import 'restaurant_ratings.dart';
import 'theme.dart';
import 'widgets.dart';

/// One restaurant: photos, information, contact buttons and the first dishes of its menu.
class RestaurantDetailsScreen extends StatefulWidget {
  const RestaurantDetailsScreen({super.key, required this.restaurantId});

  final String restaurantId;

  static Future<void> open(BuildContext context, String restaurantId) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => RestaurantDetailsScreen(restaurantId: restaurantId)));

  @override
  State<RestaurantDetailsScreen> createState() => _RestaurantDetailsScreenState();
}

class _RestaurantDetailsScreenState extends State<RestaurantDetailsScreen> {
  static const _previewCount = 4;

  late Future<Restaurant?> _restaurant;
  late Future<List<MenuItem>> _menu;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _restaurant = RestaurantRepository.instance.restaurant(widget.restaurantId);
    _menu = MenuRepository.instance.menu(widget.restaurantId);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Restaurant?>(
      future: _restaurant,
      builder: (context, snap) {
        Widget body;
        if (snap.hasError) {
          body = StateMessage.error(snap.error!, () => setState(_load));
        } else if (snap.connectionState != ConnectionState.done) {
          body = const Center(child: CircularProgressIndicator());
        } else if (snap.data == null) {
          body = StateMessage(
            icon: Icons.restaurant,
            title: tr('Restaurant not available'),
            body: tr('This restaurant may have been removed or is awaiting approval.'),
            action: tr('Back'),
            onAction: () => Navigator.pop(context),
          );
        } else {
          return Scaffold(body: _details(snap.data!));
        }
        return Scaffold(appBar: GradientAppBar(), body: body);
      },
    );
  }

  Widget _details(Restaurant r) {
    final canCall = notBlank(r.phoneNumber);
    final canChat = r.hasWhatsapp;
    void call() => Contact.dial(context, r.phoneNumber);
    void chat() => Contact.whatsApp(context, r.whatsappNumber, Contact.restaurantMessage);

    return CustomScrollView(slivers: [
      SliverAppBar(
        pinned: true,
        expandedHeight: 220,
        actions: [
          // Heart: save to the account's favourites (guests are asked to log in).
          FavoriteButton(
            type: Favorite.typeRestaurant,
            itemId: r.restaurantId,
            name: r.restaurantName,
            subtitle: Formatters.locationLine(r),
          ),
          Builder(
            builder: (context) => IconButton(
              tooltip: tr('Share'),
              icon: const Icon(Icons.share),
              onPressed: () => ShareText.shareRestaurant(context, r),
            ),
          ),
        ],
        flexibleSpace: FlexibleSpaceBar(
          title: Text(r.restaurantName ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white, shadows: [Shadow(blurRadius: 6, color: Color(0x99000000))])),
          background: Stack(fit: StackFit.expand, children: [
            CoverImage(r, height: 260, emojiSize: 72),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0x99000000)]),
              ),
            ),
          ]),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              if (notBlank(r.logoUrl))
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 12),
                  child: CircleAvatar(radius: 26, backgroundImage: NetworkImage(r.logoUrl!)),
                ),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.restaurantName ?? '',
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  if (notBlank(r.category))
                    Text(r.category!, style: TextStyle(color: AppColors.textSecondary)),
                ]),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              OpenStatusPill(r),
              DeliveryPill(r),
              if (canChat) Pill('WhatsApp', background: AppColors.secondaryContainer, color: AppColors.secondary),
            ]),
            const SizedBox(height: 16),
            // Quick actions
            Row(children: [
              if (canCall) Expanded(child: _action(Icons.call, tr('Call'), AppColors.primary, call)),
              if (canChat) Expanded(child: _action(Icons.chat, 'WhatsApp', AppColors.secondary, chat)),
              Expanded(
                  child: _action(Icons.directions, tr('Location'), AppColors.primaryDark,
                      () => Contact.openMap(context, r))),
            ]),
            const SizedBox(height: 8),
            _infoCard(r),
            if (notBlank(r.description)) ...[
              SectionHeaderPadless(tr('About')),
              Text(r.description!, style: TextStyle(color: AppColors.textSecondary, height: 1.4)),
            ],
            RestaurantReviewsSection(r.restaurantId),
            SectionHeaderPadless(tr('Food Menu')),
          ]),
        ),
      ),
      SliverToBoxAdapter(child: _menuPreview(r)),
      SliverToBoxAdapter(
        child: SafeArea(
          top: false,
          child: Container(
            margin: const EdgeInsets.fromLTRB(16, 20, 16, 24),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(tr('Contact Restaurant for Delivery'),
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
              const SizedBox(height: 6),
              Text(tr(
                  'City Food Cart does not take orders. Call or WhatsApp the restaurant to order and arrange delivery directly.')),
              const SizedBox(height: 12),
              if (!canCall && !canChat)
                Text(tr('Contact number not available yet.'), style: TextStyle(color: AppColors.textSecondary)),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (canCall)
                  FilledButton.icon(onPressed: call, icon: const Icon(Icons.call), label: OneLineText(tr('Call restaurant'))),
                if (canChat)
                  FilledButton.icon(
                    style: gradientButtonStyle(AppGradients.rider),
                    onPressed: chat,
                    icon: const Icon(Icons.chat),
                    label: const OneLineText('WhatsApp'),
                  ),
              ]),
            ]),
          ),
        ),
      ),
    ]);
  }

  Widget _action(IconData icon, String label, Color color, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
              foregroundColor: color, padding: const EdgeInsets.symmetric(vertical: 12)),
          onPressed: onTap,
          child: Column(children: [Icon(icon), const SizedBox(height: 4), Text(label)]),
        ),
      );

  Widget _infoCard(Restaurant r) {
    final address = (r.address ?? '').trim();
    final location = Formatters.locationLine(r);
    final hours = OpeningHours.formatRange(r.openingTime, r.closingTime);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: [
          _infoRow(Icons.place_outlined, address.isNotEmpty ? address : location,
              address.isNotEmpty && location.isNotEmpty && !address.contains(location) ? location : null),
          _infoRow(Icons.schedule, hours ?? tr('Timings not provided')),
          _infoRow(Icons.call_outlined, notBlank(r.phoneNumber) ? r.phoneNumber! : tr('Phone number not available')),
          if (r.hasWhatsapp) _infoRow(Icons.chat_outlined, r.whatsappNumber!),
          _infoRow(Icons.delivery_dining_outlined, _deliveryText(r)),
        ]),
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, [String? sub]) => ListTile(
        dense: true,
        leading: Icon(icon, color: AppColors.primary),
        title: Text(text, style: const TextStyle(fontSize: 14.5)),
        subtitle: sub == null ? null : Text(sub),
      );

  static String _deliveryText(Restaurant r) {
    if (r.deliveryAvailable == null) return tr('Ask the restaurant whether they deliver');
    if (!r.isDeliveryConfirmed) return tr('No delivery');
    final c = r.deliveryCharges;
    final charges = c == null
        ? tr('Ask the restaurant about delivery charges')
        : c == 0
            ? tr('Free delivery')
            : trf('Delivery charges: {amount}', {'amount': Formatters.pkr(c)});
    return '${tr('Delivery available')}\n$charges';
  }

  Widget _menuPreview(Restaurant r) => FutureBuilder<List<MenuItem>>(
        future: _menu,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
          }
          if (snap.hasError) {
            return Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                Expanded(
                    child: Text(tr('Couldn’t load the menu. Please check your internet connection.'),
                        style: TextStyle(color: AppColors.textSecondary))),
                TextButton(
                  onPressed: () => setState(() => _menu = MenuRepository.instance.menu(widget.restaurantId)),
                  child: OneLineText(tr('Retry')),
                ),
              ]),
            );
          }
          final items = snap.data ?? const [];
          if (items.isEmpty) {
            return EmptyCard(tr(
                'This restaurant hasn’t added its menu yet. Call or WhatsApp them to ask what’s available.'));
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (r.menuIsSample)
              Padding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Text(tr('Sample menu · estimated prices'),
                    style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
              ),
            for (final item in items.take(_previewCount))
              MenuItemTile(
                item,
                showAvailability: !r.menuIsSample,
                onAsk: r.hasWhatsapp
                    ? () => Contact.whatsApp(context, r.whatsappNumber, Contact.itemMessage(item.itemName))
                    : null,
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: FilledButton.tonalIcon(
                onPressed: () => MenuScreen.open(context, r.restaurantId),
                icon: const Icon(Icons.menu_book_outlined),
                label: OneLineText(trn(items.length, 'View full menu (1 item)', 'View full menu ({n} items)')),
              ),
            ),
          ]);
        },
      );
}

/// Section title inside already-padded content.
class SectionHeaderPadless extends StatelessWidget {
  const SectionHeaderPadless(this.title, {super.key});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 8),
        child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      );
}
