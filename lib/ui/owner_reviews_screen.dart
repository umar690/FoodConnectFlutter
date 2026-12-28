import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/restaurant_ratings_repository.dart';
import '../repositories/rider_ratings_repository.dart';
import '../utils/rider_ratings.dart';
import '../utils/sales_report.dart';
import 'cart_refresh.dart';
import 'restaurant_ratings.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner: every rating customers gave, and an answer to each written review.
class OwnerReviewsScreen extends StatefulWidget {
  const OwnerReviewsScreen({super.key, required this.restaurant, this.load, this.reply});

  final Restaurant restaurant;

  /// Reads the ratings and saves an answer (tests pass their own).
  final Future<List<RiderReview>> Function()? load;
  final Future<void> Function(String id, String text)? reply;

  static Future<void> open(BuildContext context, Restaurant r) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => OwnerReviewsScreen(restaurant: r)));

  @override
  State<OwnerReviewsScreen> createState() => _OwnerReviewsScreenState();
}

class _OwnerReviewsScreenState extends State<OwnerReviewsScreen> {
  late Future<List<RiderReview>> _list = _fetch();

  Future<List<RiderReview>> _fetch() =>
      (widget.load ?? () => RestaurantRatingsRepository.instance.all(widget.restaurant.restaurantId))();

  Future<void> _refresh() async {
    final f = _fetch();
    setState(() {
      _list = f;
    });
    await f.catchError((_) => <RiderReview>[]);
  }

  Future<void> _answer(RiderReview r) async {
    final text = await showDialog<String>(context: context, builder: (_) => _ReplyDialog(r));
    if (text == null || !mounted) return;
    try {
      await (widget.reply ?? RestaurantRatingsRepository.instance.reply)(r.id, text);
      if (!mounted) return;
      toast(context, text.trim().isEmpty ? tr('Your reply was removed.') : tr('Reply saved. Everyone can see it.'));
      await _refresh();
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  Widget _card(RiderReview r) => Card(
    margin: const EdgeInsets.only(top: 12),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              StarsRow(r.stars.toDouble(), size: 18),
              const Spacer(),
              if (r.updatedAt != null)
                Text(
                  SalesReport.dayText(r.updatedAt!.toLocal()),
                  style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            r.comment.isEmpty ? tr('No words, only stars.') : r.comment,
            style: TextStyle(height: 1.35, color: r.comment.isEmpty ? AppColors.textSecondary : AppColors.textPrimary),
          ),
          if (r.reply.isNotEmpty) ReviewReply(r.reply),
          if (r.comment.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: () => _answer(r),
                icon: const Icon(Icons.chat_outlined, size: 18),
                label: OneLineText(r.reply.isEmpty ? tr('Reply') : tr('Change reply')),
              ),
            )
          else
            const SizedBox(height: 8),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GradientAppBar(title: Text(tr('Ratings & reviews'))),
    body: FutureBuilder<List<RiderReview>>(
      future: _list,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Skeleton(SkeletonKind.rows);
        if (snap.hasError) return StateMessage.error(snap.error!, _refresh);
        final list = snap.data!;
        final summary = RiderRatings.summarize(list.map((r) => r.stars));
        if (summary == null) {
          return StateMessage(
            icon: Icons.star_outline_rounded,
            title: tr('No ratings yet'),
            body: tr('Customers can rate you after you mark their order delivered.'),
          );
        }
        return CartRefresh(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              Text(
                RiderRatings.line(summary),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                tr('Everyone can read the reviews and your replies.'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              for (final r in list) _card(r),
            ],
          ),
        );
      },
    ),
  );
}

class _ReplyDialog extends StatefulWidget {
  const _ReplyDialog(this.review);

  final RiderReview review;

  @override
  State<_ReplyDialog> createState() => _ReplyDialogState();
}

class _ReplyDialogState extends State<_ReplyDialog> {
  late final _text = TextEditingController(text: widget.review.reply);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final had = widget.review.reply.isNotEmpty;
    return AlertDialog(
      scrollable: true,
      title: Text(tr('Reply to this review')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('“${widget.review.comment}”', style: TextStyle(height: 1.35, color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: RestaurantRatingsRepository.maxReply,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: tr('Your reply'),
              helperText: tr('Don’t write phone numbers or addresses: everyone can read it.'),
              helperMaxLines: 3,
            ),
          ),
        ],
      ),
      actions: [
        if (had) TextButton(onPressed: () => Navigator.pop(context, ''), child: OneLineText(tr('Delete reply'))),
        TextButton(onPressed: () => Navigator.pop(context), child: OneLineText(tr('Cancel'))),
        FilledButton(
          onPressed: _text.text.trim().isEmpty ? null : () => Navigator.pop(context, _text.text),
          child: OneLineText(tr('Save')),
        ),
      ],
    );
  }
}
