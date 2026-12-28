import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/restaurant_ratings_repository.dart';
import '../repositories/rider_ratings_repository.dart';
import '../utils/rider_ratings.dart';
import '../utils/rider_safety.dart';
import 'restaurant_details_screen.dart' show SectionHeaderPadless;
import 'theme.dart';
import 'widgets.dart';

/// "Rate `<restaurant>`": 1–5 stars and an optional short review, for a delivered order.
/// Shows the customer's earlier rating; saving replaces it. Completes with true when saved.
Future<bool> showRateRestaurantDialog(
  BuildContext context, {
  required String restaurantId,
  required String restaurantName,
  required String orderId,
}) async {
  final saved = await showDialog<bool>(
    context: context,
    builder: (_) => _RateRestaurantDialog(restaurantId, restaurantName, orderId),
  );
  if (saved == true && context.mounted) toast(context, tr('Thanks for rating!'));
  return saved == true;
}

class _RateRestaurantDialog extends StatefulWidget {
  const _RateRestaurantDialog(this.restaurantId, this.restaurantName, this.orderId);

  final String restaurantId;
  final String restaurantName;
  final String orderId;

  @override
  State<_RateRestaurantDialog> createState() => _RateRestaurantDialogState();
}

class _RateRestaurantDialogState extends State<_RateRestaurantDialog> {
  int _stars = 0;
  String? _label;
  bool _saving = false;
  final _review = TextEditingController();

  @override
  void initState() {
    super.initState();
    RestaurantRatingsRepository.instance
        .myRating(widget.restaurantId)
        .then((mine) {
          if (mounted && _stars == 0 && RiderRatings.isValidStars(mine.stars)) {
            setState(() {
              _stars = mine.stars;
              _label = trf('Your rating: {rating}', {'rating': RiderRatings.words[mine.stars - 1]});
              if (_review.text.isEmpty) _review.text = mine.comment;
            });
          }
        })
        .catchError((_) {
          // Not important: the customer can still pick stars.
        });
  }

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  void _pick(int n) => setState(() {
    _stars = n;
    _label = RiderRatings.words[n - 1];
  });

  Future<void> _save() async {
    if (!RiderRatings.isValidStars(_stars)) {
      setState(() => _label = tr('Pick 1 to 5 stars first'));
      return;
    }
    setState(() => _saving = true);
    try {
      await RestaurantRatingsRepository.instance.rate(
        widget.restaurantId,
        widget.orderId,
        _stars,
        comment: _review.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(trf('Rate {name}', {'name': widget.restaurantName})),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          tr('How was the food and service? Your stars help other customers choose.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var i = 1; i <= RiderRatings.maxStars; i++)
              IconButton(
                tooltip: RiderRatings.words[i - 1],
                onPressed: _saving ? null : () => _pick(i),
                icon: Icon(
                  i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                  color: AppColors.primary,
                  size: 34,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          _label ?? tr('Tap the stars'),
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _review,
          enabled: !_saving,
          minLines: 1,
          maxLines: 4,
          maxLength: RiderSafety.maxComment,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: tr('Write a short review (optional)')),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: OneLineText(tr('Cancel'))),
      FilledButton(onPressed: _saving ? null : _save, child: OneLineText(tr('Save'))),
    ],
  );
}

/// "Ratings & reviews" on a restaurant's page: the average and the latest written reviews.
class RestaurantReviewsSection extends StatefulWidget {
  const RestaurantReviewsSection(this.restaurantId, {super.key});

  final String restaurantId;

  /// How many written reviews are shown.
  static const shown = 5;

  @override
  State<RestaurantReviewsSection> createState() => _RestaurantReviewsSectionState();
}

class _RestaurantReviewsSectionState extends State<RestaurantReviewsSection> {
  late final Future<({RatingSummary? summary, List<RiderReview> reviews})> _data = RestaurantRatingsRepository.instance
      .details(widget.restaurantId);

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _data,
    builder: (context, snap) {
      // Ratings are extra: while loading or when offline, nothing is shown.
      if (snap.connectionState != ConnectionState.done || snap.hasError) return const SizedBox.shrink();
      final summary = snap.data?.summary;
      final reviews = snap.data?.reviews ?? const <RiderReview>[];
      final muted = TextStyle(color: AppColors.textSecondary, height: 1.35);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SectionHeaderPadless(tr('Ratings & reviews')),
          if (summary == null)
            Text(tr('No ratings yet. Customers can rate a restaurant after it delivers their order.'), style: muted)
          else ...[
            Row(
              children: [
                Text(
                  RiderRatings.formatAverage(summary.average),
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StarsRow(summary.average),
                      Text(trn(summary.count, '1 rating', '{n} ratings'), style: muted),
                    ],
                  ),
                ),
              ],
            ),
            for (final r in reviews.take(RestaurantReviewsSection.shown))
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(12)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [StarsRow(r.stars.toDouble(), size: 16), const SizedBox(height: 4), Text(r.comment), if (r.reply.isNotEmpty) ReviewReply(r.reply)],
                ),
              ),
            if (reviews.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(tr('No written reviews yet.'), style: muted),
              ),
          ],
        ],
      );
    },
  );
}

/// What the restaurant answered to a review.
class ReviewReply extends StatelessWidget {
  const ReviewReply(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
    decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(10)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          tr('Reply from the restaurant'),
          style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
        ),
        const SizedBox(height: 2),
        Text(text, style: TextStyle(height: 1.35, color: AppColors.textPrimary)),
      ],
    ),
  );
}

/// Five stars, filled up to [value] (rounded to the nearest whole star).
class StarsRow extends StatelessWidget {
  const StarsRow(this.value, {super.key, this.size = 20});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final full = value.round();
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= RiderRatings.maxStars; i++)
          Icon(i <= full ? Icons.star_rounded : Icons.star_outline_rounded, color: AppColors.primary, size: size),
      ],
    );
  }
}
