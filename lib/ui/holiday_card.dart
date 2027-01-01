import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/app_data.dart';
import '../repositories/owner_repository.dart';
import '../utils/holiday.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner: the days the restaurant is closed for a holiday. Customers see "Closed until
/// Monday" and can't order; orders open again by themselves on the day after.
class HolidayCard extends StatefulWidget {
  const HolidayCard({super.key, required this.restaurant, this.save, this.pick});

  final Restaurant restaurant;

  /// Saves the closing (tests pass their own).
  final Future<void> Function(DateTime? from, DateTime? until)? save;

  /// Asks for the first and last closed day (tests pass their own).
  final Future<(DateTime, DateTime)?> Function()? pick;

  @override
  State<HolidayCard> createState() => _HolidayCardState();
}

class _HolidayCardState extends State<HolidayCard> {
  bool _busy = false;

  Restaurant get r => widget.restaurant;

  Future<(DateTime, DateTime)?> _askDays() async {
    final today = Holiday.dayOf(DateTime.now());
    final set = Holiday.isSet(r, DateTime.now());
    final first = set && r.closedFrom!.isAfter(today) ? Holiday.dayOf(r.closedFrom!) : today;
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: DateTime(today.year + 1, today.month, today.day),
      helpText: tr('First and last closed day'),
      initialDateRange: set ? DateTimeRange(start: first, end: Holiday.lastDay(r.closedUntil!)) : null,
    );
    return picked == null ? null : (picked.start, picked.end);
  }

  Future<void> _choose() async {
    final days = await (widget.pick ?? _askDays)();
    if (days == null || !mounted) return;
    final (from, until) = Holiday.span(days.$1, days.$2);
    if (Holiday.daysBetween(from, until) > Holiday.maxDays) {
      toast(context, trf('Choose up to {n} days.', {'n': Holiday.maxDays}));
      return;
    }
    await _save(from, until, trf('Saved. Customers see you’re closed: {days}', {'days': Holiday.days(from, until)}));
  }

  Future<void> _save(DateTime? from, DateTime? until, String done) async {
    setState(() => _busy = true);
    try {
      await (widget.save ?? (f, u) => OwnerRepository.instance.setClosedDays(r.restaurantId, f, u))(from, until);
      r
        ..closedFrom = from
        ..closedUntil = until;
      if (widget.save == null) AppData.instance.reload();
      if (mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t save: {error}', {'error': e}));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final set = Holiday.isSet(r, now);
    final closed = r.closedAt(now);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: closed ? AppColors.danger : AppColors.outline, width: closed ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              set ? '🌙 ${Holiday.days(r.closedFrom!, r.closedUntil!)}' : tr('🌙 Holiday closing'),
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 2),
            Text(
              closed
                  ? tr('You’re closed for a holiday. Customers can’t order; orders start again by themselves after it.')
                  : set
                  ? tr('Customers can’t order on these days. Orders start again by themselves after them.')
                  : tr('Closed for Eid or a family event? Choose the days and customers will see when you open again.'),
              style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
            ),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: _busy ? null : _choose,
                    icon: const Icon(Icons.event_outlined, size: 18),
                    label: OneLineText(set ? tr('Change days') : tr('Choose days')),
                  ),
                ),
                if (set)
                  Expanded(
                    child: TextButton.icon(
                      onPressed: _busy ? null : () => _save(null, null, tr('The holiday is removed.')),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: OneLineText(closed ? tr('Open again now') : tr('Remove')),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
