import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/news_post.dart';
import '../utils/delivery_fees.dart';
import '../utils/opening_hours.dart';
import '../utils/rider_ratings.dart';
import 'theme.dart';
import 'widgets.dart';

/// A restaurant in the listings: a wide photo, then name and rating, open or closed, food type and
/// area, what delivery costs, and its own deals as tags. Only facts the restaurant gave: a line
/// with nothing to say is left out.
class RestaurantCard extends StatelessWidget {
  const RestaurantCard(this.r, {super.key, required this.onTap, this.rating, this.deals = const []});

  final Restaurant r;
  final VoidCallback onTap;

  /// Null when nobody rated it yet.
  final RatingSummary? rating;

  /// This restaurant's published deals.
  final List<NewsPost> deals;

  /// Width : height of the photo.
  static const photoShape = 2.13;
  static const _maxTags = 3;

  /// "12", "500+", "1K+": the exact number while it is small.
  static String shortCount(int n) => n < 100
      ? '$n'
      : n < 1000
      ? '${n ~/ 100 * 100}+'
      : '${n ~/ 1000}K+';

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _photo(),
          const SizedBox(height: 10),
          _nameAndRating(),
          _facts(),
          const SizedBox(height: 4),
          _delivery(),
          if (deals.isNotEmpty || _paused) ...[const SizedBox(height: 8), _tags()],
        ],
      ),
    ),
  );

  Widget _photo() => ClipRRect(
    borderRadius: BorderRadius.circular(16),
    child: AspectRatio(
      aspectRatio: photoShape,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CoverImage(r, height: double.infinity),
          if (r.isFeatured)
            PositionedDirectional(
              end: 12,
              bottom: 12,
              child: Pill(tr('Featured'), background: const Color(0xB3000000), color: Colors.white),
            ),
        ],
      ),
    ),
  );

  Widget _nameAndRating() {
    final s = rating;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            r.restaurantName ?? '',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 17, height: 1.25, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
          ),
        ),
        if (s != null) ...[
          const SizedBox(width: 10),
          Semantics(
            label: RiderRatings.line(s),
            excludeSemantics: true,
            child: Row(
              children: [
                const Icon(Icons.star_rounded, size: 20, color: Color(0xFFFF9800)),
                const SizedBox(width: 3),
                Text.rich(
                  TextSpan(
                    text: RiderRatings.formatAverage(s.average),
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textPrimary),
                    children: [
                      TextSpan(
                        text: ' (${shortCount(s.count)})',
                        style: TextStyle(fontWeight: FontWeight.w400, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  /// Switched off by the owner; during a holiday "Closed until …" already says it.
  bool get _paused => !r.acceptingOrders && !r.closedAt(DateTime.now());

  /// "Open now · Fast Food · Johar Town".
  Widget _facts() {
    final status = OpeningHours.statusOf(r, DateTime.now());
    final rest = [
      if (notBlank(r.category)) r.category!.trim(),
      if (notBlank(r.area)) r.area!.trim() else if (notBlank(r.cityName)) r.cityName!.trim(),
    ].join(' · ');
    if (status == null && rest.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text.rich(
        TextSpan(
          children: [
            if (status != null)
              TextSpan(
                text: status.text,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: status.open && !status.soon ? AppColors.secondary : AppColors.textPrimary,
                ),
              ),
            TextSpan(text: status != null && rest.isNotEmpty ? ' · $rest' : rest),
          ],
        ),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
      ),
    );
  }

  Widget _delivery() {
    final c = DeliveryFees.amount(r);
    final free = DeliveryFees.isFree(r);
    final text = r.deliveryAvailable == null
        ? tr('Ask about delivery')
        : !r.isDeliveryConfirmed
        ? tr('No delivery')
        : c == null
        ? tr('Delivery available')
        : free
        ? tr('Free delivery')
        : trf('Delivery charges: {amount}', {'amount': c});
    return Row(
      children: [
        Icon(Icons.delivery_dining, size: 19, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: free ? FontWeight.w600 : FontWeight.w400,
              color: free ? AppColors.primaryDark : AppColors.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _tags() => Wrap(
    spacing: 8,
    runSpacing: 6,
    children: [
      if (_paused)
        _tag(null, tr('Not taking orders now'), AppColors.surfaceVariant, AppColors.textSecondary),
      for (final d in deals.take(_maxTags))
        _tag(Icons.local_offer_outlined, d.title, AppColors.primaryContainer, AppColors.primaryDark),
    ],
  );

  static Widget _tag(IconData? icon, String text, Color back, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(20)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 15, color: color), const SizedBox(width: 5)],
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
          ),
        ),
      ],
    ),
  );
}
