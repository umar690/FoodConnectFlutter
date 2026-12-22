import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/data_repository.dart';
import '../repositories/rider_ratings_repository.dart';
import '../utils/rider_ratings.dart';
import '../utils/rider_safety.dart';
import 'theme.dart';
import 'widgets.dart';

/// Labels for [RiderSafety.reasons], same order, in the app's language.
List<String> get reportReasonLabels => [
  tr('Asked for money in advance'),
  tr('Took the order but didn’t deliver'),
  tr('Fake profile or a different person came'),
  tr('Charged more than agreed'),
  tr('Rude or unsafe behaviour'),
  tr('Something else'),
];

/// The label of a saved report reason (the raw value if unknown).
String reportReasonLabel(String? reason) {
  final i = reason == null ? -1 : RiderSafety.reasons.indexOf(reason);
  return i >= 0 ? reportReasonLabels[i] : (reason ?? '');
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Dec 2026" in the app's language.
String monthYear(DateTime d) => '${tr(_months[d.month - 1])} ${d.year}';

/// "3 Dec 2026" in the app's language.
String dayMonthYear(DateTime d) => '${d.day} ${monthYear(d)}';

/// "✔ Verified by City Food Cart since Dec 2026 · 🪪 ID checked".
String riderTrustLine(DeliveryRider r) {
  final at = r.verifiedAt;
  final verified = at == null
      ? tr('✔ Verified by City Food Cart')
      : trf('✔ Verified by City Food Cart since {date}', {'date': monthYear(at)});
  return r.idChecked ? '$verified  ·  ${tr('🪪 ID checked')}' : verified;
}

/// Customer protection on the Riders tab: safety tips, reporting a rider, reading reviews.
class RiderSafetyDialogs {
  RiderSafetyDialogs._();

  static const _tipsSeenKey = 'rider_safety_tips_seen';

  /// The safety tips; true after "I understand" (then they aren't shown again before contacting
  /// a rider). [withCancel] adds a Cancel button (before contacting a rider).
  static Future<bool> showTips(BuildContext context, {bool withCancel = false}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        icon: Icon(Icons.shield_outlined, color: AppColors.primary),
        title: Text(tr('Stay safe with riders')),
        content: Text(
          tr(
            '• Pay only when your food or parcel arrives (cash on delivery).\n'
            '• Never send JazzCash, Easypaisa or bank money in advance.\n'
            '• Check that the rider’s name, photo and bike number match the app.\n'
            '• Give the restaurant’s pickup code only to the rider you chose.\n'
            '• Something wrong? Tap the flag on the rider’s card to report them.\n\n'
            'City Food Cart lists independent riders checked by our team. We don’t employ riders or take any payments.',
          ),
        ),
        actions: [
          if (withCancel) TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('I understand'))),
        ],
      ),
    );
    if (ok == true) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_tipsSeenKey, true);
    }
    return ok == true;
  }

  /// Before the first call or WhatsApp to any rider, show the tips once; then [contact].
  static Future<void> beforeContact(BuildContext context, Future<void> Function() contact) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_tipsSeenKey) ?? false) {
      await contact();
      return;
    }
    if (!context.mounted) return;
    if (await showTips(context, withCancel: true)) await contact();
  }

  /// "Report `<rider>`": pick what happened, add a note, send.
  static Future<void> showReport(BuildContext context, DeliveryRider rider) async {
    if (rider.riderId.isEmpty) return;
    final message = await showDialog<String>(context: context, builder: (_) => _ReportDialog(rider));
    if (message != null && context.mounted) longToast(context, message);
  }

  /// Written reviews of a rider, with a button to rate them ([rate]; none when null: own profile).
  static Future<void> showReviews(BuildContext context, DeliveryRider rider, VoidCallback? rate) async {
    List<RiderReview> reviews;
    try {
      reviews = await RiderRatingsRepository.instance.reviews(rider.riderId);
    } catch (_) {
      if (rate != null) {
        rate(); // reviews are extra: still let the customer rate
      } else if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(tr('Please check your internet connection and try again.'))));
      }
      return;
    }
    if (!context.mounted) return;
    final sb = StringBuffer();
    for (final r in reviews.take(30)) {
      if (sb.isNotEmpty) sb.write('\n\n');
      for (var i = 0; i < RiderRatings.maxStars; i++) {
        sb.write(i < r.stars ? '★' : '☆');
      }
      if (r.updatedAt != null) sb.write('  ·  ${dayMonthYear(r.updatedAt!)}');
      sb.write('\n${r.comment}');
    }
    final wantsRate = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        title: Text(trf('Reviews of {name}', {'name': rider.riderName ?? ''})),
        content: Text(sb.isEmpty ? tr('No written reviews yet.') : sb.toString()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Close'))),
          if (rate != null)
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Rate this rider'))),
        ],
      ),
    );
    if (wantsRate == true) rate?.call();
  }
}

/// A snack bar that stays long enough to read a sentence or two.
void longToast(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 5)));
}

/// Pops with the message to show afterwards (null when cancelled).
class _ReportDialog extends StatefulWidget {
  const _ReportDialog(this.rider);
  final DeliveryRider rider;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  int _chosen = -1;
  bool _pickError = false;
  bool _sending = false;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_chosen < 0) {
      setState(() => _pickError = true);
      return;
    }
    setState(() => _sending = true);
    try {
      await RiderRepository.instance.report(widget.rider.riderId, RiderSafety.reasons[_chosen], _note.text);
      if (mounted) Navigator.pop(context, tr('Thank you. Our team will check this rider.'));
    } on AlreadyReportedException {
      if (mounted) Navigator.pop(context, tr('You’ve already reported this rider. Our team is checking.'));
    } on OwnProfileException {
      if (mounted) Navigator.pop(context, tr('You can’t report your own profile.'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      toast(context, trf('Couldn’t do that: {error}', {'error': '$e'}));
    }
  }

  @override
  Widget build(BuildContext context) {
    final labels = reportReasonLabels;
    return AlertDialog(
      scrollable: true,
      title: Text(trf('Report {name}', {'name': widget.rider.riderName ?? ''})),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RadioGroup<int>(
            groupValue: _chosen < 0 ? null : _chosen,
            onChanged: (v) {
              if (_sending || v == null) return;
              setState(() {
                _chosen = v;
                _pickError = false;
              });
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < labels.length; i++)
                  RadioListTile<int>(value: i, dense: true, contentPadding: EdgeInsets.zero, title: Text(labels[i])),
              ],
            ),
          ),
          if (_pickError)
            Text(
              tr('Choose what happened'),
              style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12),
            ),
          const SizedBox(height: 8),
          TextField(
            controller: _note,
            enabled: !_sending,
            minLines: 1,
            maxLines: 4,
            maxLength: RiderSafety.maxNote,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: tr('What happened? (optional)')),
          ),
          TextButton.icon(
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: () => RiderSafetyDialogs.showTips(context),
            icon: const Icon(Icons.shield_outlined, size: 18),
            label: OneLineText(tr('Safety tips')),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: OneLineText(tr('Cancel'))),
        FilledButton(onPressed: _sending ? null : _send, child: OneLineText(tr('Send report'))),
      ],
    );
  }
}
