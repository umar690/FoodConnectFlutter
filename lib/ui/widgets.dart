
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/backend.dart';
import '../utils/food_pictures.dart';
import '../utils/formatters.dart';
import '../utils/opening_hours.dart';
import '../utils/restaurant_pictures.dart';
import 'home_promo.dart';
import 'food_picture.dart';
import 'theme.dart';

bool notBlank(String? s) => s != null && s.trim().isNotEmpty;

/// Small rounded label (Open now, Delivery available, ...).
class Pill extends StatelessWidget {
  Pill(this.text, {super.key, Color? background, Color? color})
      : background = background ?? AppColors.surfaceVariant,
        color = color ?? AppColors.textSecondary;

  final String text;
  final Color background;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w600)),
      );
}

/// "Open now", "Closes in 25 min", "Opens in 40 min" or "Closed · opens 11:00 AM", or nothing
/// when the timings are unknown.
class OpenStatusPill extends StatelessWidget {
  const OpenStatusPill(this.r, {super.key});
  final Restaurant r;

  @override
  Widget build(BuildContext context) {
    final status = OpeningHours.statusAt(r.openingTime, r.closingTime, DateTime.now());
    if (status == null) return const SizedBox.shrink();
    if (!status.open) return Pill(status.text);
    return status.soon
        ? Pill(status.text, background: AppColors.primaryContainer, color: AppColors.primaryDark)
        : Pill(status.text, background: AppColors.secondaryContainer, color: AppColors.secondary);
  }
}

/// "Delivery available", "No delivery" or "Ask about delivery" (the restaurant hasn't said).
class DeliveryPill extends StatelessWidget {
  const DeliveryPill(this.r, {super.key});
  final Restaurant r;

  @override
  Widget build(BuildContext context) {
    if (r.deliveryAvailable == null) return Pill(tr('Ask about delivery'));
    return r.isDeliveryConfirmed
        ? Pill(tr('Delivery available'), background: AppColors.primaryContainer, color: AppColors.primaryDark)
        : Pill(tr('No delivery'));
  }
}

/// Cover photo (or logo), or a sample photo of the restaurant's kind of food.
class CoverImage extends StatelessWidget {
  const CoverImage(this.r, {super.key, this.height = 140, this.tagAt = AlignmentDirectional.bottomStart});

  final Restaurant r;
  final double height;

  /// Where a sample photo says that it is one.
  final AlignmentGeometry tagAt;

  @override
  Widget build(BuildContext context) {
    final picture = RestaurantPictures.cover(r);
    final placeholder = SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          FoodPicture.fill(FoodPictures.forRestaurant(r.category)),
          Align(alignment: tagAt, child: const SamplePhotoTag()),
        ],
      ),
    );
    if (picture == null) return placeholder;
    return Image(
        image: RestaurantPictures.image(picture),
        height: height,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
        loadingBuilder: (_, child, progress) =>
            progress == null ? child : Container(height: height, color: AppColors.surfaceVariant));
  }
}

/// Narrow card for the horizontal lists on Home and the map.
class RestaurantCompactCard extends StatelessWidget {
  const RestaurantCompactCard(this.r, {super.key, required this.onTap, this.width = 220});

  final Restaurant r;
  final VoidCallback onTap;
  final double width;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return SizedBox(
      width: width,
      child: Card(
        margin: const EdgeInsetsDirectional.fromSTEB(4, 4, 8, 8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Rows have a fixed height: the photo gives way when the labels need two lines
              // ("Closed · opens 11:00 AM").
              Flexible(child: CoverImage(r, height: 100)),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.restaurantName ?? '',
                        style: t.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    Text(notBlank(r.category) ? r.category! : Formatters.locationLine(r),
                        style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 6),
                    Wrap(spacing: 4, runSpacing: 4, children: [OpenStatusPill(r), DeliveryPill(r)]),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Section title with an optional round "See all" arrow.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.onSeeAll});

  final String title;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 24, 12, 8),
        child: Row(children: [
          Expanded(
              child: Text(title,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textPrimary))),
          if (onSeeAll != null) IconButton(tooltip: tr('See all'), onPressed: onSeeAll, icon: const RoundChevron()),
        ]),
      );
}

/// Grey card with a message, for empty sections.
class EmptyCard extends StatelessWidget {
  const EmptyCard(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
        child: Text(text, style: TextStyle(color: AppColors.textSecondary)),
      );
}

/// Full-screen loading / message / error state.
class StateMessage extends StatelessWidget {
  const StateMessage({super.key, required this.icon, required this.title, this.body, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String? body;
  final String? action;
  final VoidCallback? onAction;

  /// "Couldn't load" with Try again, or "not connected" when Firebase is missing.
  factory StateMessage.error(Object error, VoidCallback onRetry) {
    final notConnected = error is NotConfiguredException;
    return StateMessage(
      icon: Icons.cloud_off,
      title: notConnected ? tr('Restaurant data isn’t connected yet') : tr('Couldn’t load restaurants'),
      body: notConnected
          ? tr('This build isn’t connected to Firebase, so this can’t be loaded.')
          : tr('Please check your internet connection and try again.'),
      action: tr('Try again'),
      onAction: onRetry,
    );
  }

  @override
  Widget build(BuildContext context) => Center(
        child: SingleChildScrollView(
          // Large text on a small phone scrolls instead of being cut off.
          primary: false,
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            StateIllustration(icon),
            const SizedBox(height: 18),
            Text(title,
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            if (body != null) ...[
              const SizedBox(height: 8),
              Text(body!, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            ],
            if (action != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: OneLineText(action!)),
            ],
          ]),
        ),
      );
}

/// One dish: photo or emoji, name, description, price, availability, WhatsApp "ask" button.
class MenuItemTile extends StatelessWidget {
  const MenuItemTile(this.item, {super.key, this.onAsk, this.showAvailability = true, this.highlighted = false});

  final MenuItem item;
  final VoidCallback? onAsk;

  /// Hidden for sample menus, where availability isn't known.
  final bool showAvailability;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final emoji = SizedBox.square(
      dimension: 64,
      child: FoodPicture.fill(FoodPictures.forDish(item.itemName, item.category)),
    );
    final photo = notBlank(item.imageUrl)
        ? GestureDetector(
            onTap: () => showImage(context, item.imageUrl!, item.itemName),
            child: Image.network(item.imageUrl!,
                width: 64, height: 64, fit: BoxFit.cover, errorBuilder: (_, _, _) => emoji),
          )
        : emoji;
    return Container(
      color: highlighted ? AppColors.primaryContainer : null,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(12), child: photo),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(item.itemName ?? '', style: t.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
            if (notBlank(item.description))
              Text(item.description!, style: t.bodySmall?.copyWith(color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Row(children: [
              Text(Formatters.dishPrice(item),
                  style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              if (showAvailability)
                item.isAvailable
                    ? Pill(tr('Available'), background: AppColors.secondaryContainer, color: AppColors.secondary)
                    : Pill(tr('Not available')),
            ]),
          ]),
        ),
        if (onAsk != null)
          IconButton(
            tooltip: trf('Ask about {item} on WhatsApp', {'item': item.itemName}),
            onPressed: onAsk,
            icon: Icon(Icons.chat_outlined, color: AppColors.secondary),
          ),
      ]),
    );
  }
}

/// A dish photo full screen; tap or Close to dismiss.
void showImage(BuildContext context, String url, String? title) {
  showDialog<void>(
    context: context,
    builder: (ctx) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(children: [
        Center(child: InteractiveViewer(child: Image.network(url))),
        SafeArea(
          child: Row(children: [
            IconButton(
                tooltip: tr('Close'),
                onPressed: () => Navigator.pop(ctx),
                icon: const Icon(Icons.close, color: Colors.white)),
            Expanded(
                child: Text(title ?? '', style: const TextStyle(color: Colors.white), overflow: TextOverflow.ellipsis)),
          ]),
        ),
      ]),
    ),
  );
}

/// "Showing restaurants in X" snackbar.
void toast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
}

String restaurantCount(int n) =>
    n == 0 ? tr('No restaurants yet') : trn(n, '1 restaurant', '{n} restaurants');

/// Single-choice picker dialog; returns the chosen index or null.
Future<int?> pickOne(BuildContext context, String title, List<String> options, int selected) =>
    showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(title),
        children: [
          for (var i = 0; i < options.length; i++)
            ListTile(
              title: Text(options[i]),
              leading: Icon(i == selected ? Icons.radio_button_checked : Icons.radio_button_off,
                  color: i == selected ? AppColors.primary : AppColors.textSecondary),
              onTap: () => Navigator.pop(ctx, i),
            ),
        ],
      ),
    );

/// The picture on empty and error screens, drawn in code: the icon on a soft gradient disc with
/// rings and dots around it, springing in when the screen opens.
class StateIllustration extends StatelessWidget {
  const StateIllustration(this.icon, {super.key, this.size = 132});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: Duration(milliseconds: MediaQuery.of(context).disableAnimations ? 1 : 700),
        curve: Curves.easeOutBack,
        builder: (context, v, child) => Opacity(
          opacity: v.clamp(0.0, 1.0),
          child: Transform.scale(scale: 0.6 + 0.4 * v, child: child),
        ),
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _IllustrationPainter(AppColors.primary, AppColors.primaryContainer),
            child: Center(
              child: Container(
                width: size * 0.5,
                height: size * 0.5,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: AppGradients.button,
                  boxShadow: [BoxShadow(color: AppColors.primary.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
                ),
                child: Icon(icon, size: size * 0.26, color: Colors.white),
              ),
            ),
          ),
        ),
      );
}

class _IllustrationPainter extends CustomPainter {
  _IllustrationPainter(this.color, this.container);

  final Color color;
  final Color container;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r * 0.92, Paint()..color = container);
    canvas.drawCircle(
      c,
      r * 0.98,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final dot = Paint()..color = color.withValues(alpha: 0.55);
    canvas.drawCircle(c + Offset(r * 0.78, -r * 0.55), r * 0.06, dot);
    canvas.drawCircle(c + Offset(-r * 0.85, r * 0.35), r * 0.045, dot);
    canvas.drawCircle(c + Offset(-r * 0.55, -r * 0.8), r * 0.035, dot);
    canvas.drawCircle(c + Offset(r * 0.5, r * 0.85), r * 0.05, Paint()..color = color.withValues(alpha: 0.3));
  }

  @override
  bool shouldRepaint(_IllustrationPainter old) => old.color != color || old.container != container;
}

/// A dish's price before the deal, crossed out, and how much is saved.
class OldPrice extends StatelessWidget {
  const OldPrice(this.item, {super.key, this.big = false});

  final MenuItem item;
  final bool big;

  @override
  Widget build(BuildContext context) => Semantics(
    label: trf('Was {old}. You save {amount}', {
      'old': Formatters.pkr(item.oldPrice!),
      'amount': Formatters.pkr(item.saving),
    }),
    excludeSemantics: true,
    child: Wrap(
      spacing: 6,
      runSpacing: 2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          Formatters.pkr(item.oldPrice!),
          style: TextStyle(
            fontSize: big ? 15 : 13,
            color: AppColors.textSecondary,
            decoration: TextDecoration.lineThrough,
            decorationColor: AppColors.textSecondary,
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(8)),
          child: Text(
            trf('Save {amount}', {'amount': Formatters.pkr(item.saving)}),
            style: TextStyle(fontSize: big ? 13 : 11.5, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
          ),
        ),
      ],
    ),
  );
}
