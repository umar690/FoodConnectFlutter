import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/data_repository.dart';
import '../repositories/order_requests.dart';
import '../utils/formatters.dart';
import '../utils/sales_report.dart';
import 'cart_refresh.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner: total sales, completed and cancelled orders for a period, and a file of them
/// for Excel.
class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key, required this.restaurant, this.load, this.menu, this.now});

  final Restaurant restaurant;

  /// Reads the orders of some days (tests pass their own).
  final Future<List<OrderRequest>> Function(List<String> days)? load;

  /// Reads the menu, to name the dishes nobody ordered (tests pass their own).
  final Future<List<MenuItem>> Function()? menu;
  final DateTime? now;

  static Future<void> open(BuildContext context, Restaurant r) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => SalesScreen(restaurant: r)));

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

enum _Show { completed, cancelled, all }

class _SalesScreenState extends State<SalesScreen> {
  SalesPeriod _period = SalesPeriod.today;
  (DateTime, DateTime)? _custom;
  _Show _show = _Show.completed;
  bool _exporting = false;
  late (DateTime, DateTime) _range;
  late Future<SalesReport> _report;
  List<MenuItem> _menu = const [];

  @override
  void initState() {
    super.initState();
    _fetch();
    // A sample menu isn't really theirs.
    if (!widget.restaurant.menuIsSample) {
      (widget.menu ?? () => MenuRepository.instance.menu(widget.restaurant.restaurantId))()
          .then((m) {
            if (mounted) setState(() => _menu = m);
          })
          .catchError((_) {}); // only an extra
    }
  }

  void _fetch() {
    _range = SalesReport.range(_period, widget.now ?? DateTime.now(), custom: _custom);
    final days = SalesReport.days(_range.$1, _range.$2);
    final load = widget.load ?? (d) => OrderRequests.getDays(widget.restaurant.restaurantId, d);
    _report = load(days).then(SalesReport.new);
  }

  Future<void> _refresh() async {
    setState(_fetch);
    try {
      await _report;
    } catch (_) {
      // Shown by the page.
    }
  }

  Future<void> _choose(SalesPeriod p) async {
    if (p == SalesPeriod.custom) {
      final today = SalesReport.dateOf(widget.now ?? DateTime.now());
      final end = DateTime(today.year, today.month, today.day);
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2026, 12),
        lastDate: end,
        initialDateRange: DateTimeRange(
          start: DateTime(_range.$1.year, _range.$1.month, _range.$1.day).isBefore(DateTime(2026, 12))
              ? end
              : DateTime(_range.$1.year, _range.$1.month, _range.$1.day),
          end: DateTime(_range.$2.year, _range.$2.month, _range.$2.day).isBefore(DateTime(2026, 12))
              ? end
              : DateTime(_range.$2.year, _range.$2.month, _range.$2.day),
        ),
      );
      if (picked == null || !mounted) return;
      final first = DateTime.utc(picked.start.year, picked.start.month, picked.start.day);
      final last = DateTime.utc(picked.end.year, picked.end.month, picked.end.day);
      if (last.difference(first).inDays >= SalesReport.maxDays) {
        toast(context, trf('Choose up to {n} days.', {'n': SalesReport.maxDays}));
        return;
      }
      _custom = (first, last);
    }
    setState(() {
      _period = p;
      _fetch();
    });
  }

  Future<void> _export(BuildContext button, SalesReport report) async {
    // iPad needs to know where to anchor the share popover.
    final box = button.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
    setState(() => _exporting = true);
    try {
      final name = widget.restaurant.restaurantName ?? '';
      final fileName = SalesReport.fileName(name, _range.$1, _range.$2);
      final file = File('${(await getTemporaryDirectory()).path}/$fileName');
      await file.writeAsString(report.csv(name, _range.$1, _range.$2), flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'text/csv')], sharePositionOrigin: origin),
      );
    } catch (e) {
      debugPrint('Sales file: $e');
      if (mounted) toast(context, tr('Couldn’t make the file. Please try again.'));
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  String _periodName(SalesPeriod p) => switch (p) {
    SalesPeriod.today => tr('Today'),
    SalesPeriod.yesterday => tr('Yesterday'),
    SalesPeriod.week => tr('Last 7 days'),
    SalesPeriod.month => tr('This month'),
    SalesPeriod.lastMonth => tr('Last month'),
    SalesPeriod.custom => tr('Choose dates'),
  };

  Widget _periods() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Row(
      children: [
        for (final p in SalesPeriod.values)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              avatar: p == SalesPeriod.custom ? const Icon(Icons.event_outlined, size: 18) : null,
              showCheckmark: false,
              label: Text(_periodName(p)),
              selected: p == _period,
              onSelected: (_) => _choose(p),
            ),
          ),
      ],
    ),
  );

  Widget _total(SalesReport s) {
    final (first, last) = _range;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(gradient: AppGradients.header, borderRadius: BorderRadius.circular(20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(tr('Total sales'), style: const TextStyle(fontSize: 15, color: Colors.white)),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              Formatters.pkr(s.sales),
              style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white),
            ),
          ),
          Text(
            first == last
                ? SalesReport.dayText(first)
                : '${SalesReport.dayText(first)} – ${SalesReport.dayText(last)}',
            style: const TextStyle(fontSize: 13, color: Colors.white),
          ),
        ],
      ),
    );
  }

  Widget _box(String value, String label, Color color, {String? sub}) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(value, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: color)),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
          ),
          if (sub != null)
            Text(
              sub,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
        ],
      ),
    ),
  );

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(label, style: TextStyle(color: AppColors.textSecondary)),
        ),
        const SizedBox(width: 12),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    ),
  );

  /// Which dishes sell most, least and not at all.
  Widget _dishes(SalesReport s) {
    if (s.dishes.isEmpty) return const SizedBox.shrink();
    Widget title(String t) => Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 2),
      child: Text(t, style: const TextStyle(fontWeight: FontWeight.bold)),
    );
    Widget row((String, int) d) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(d.$1, maxLines: 2, overflow: TextOverflow.ellipsis)),
          const SizedBox(width: 12),
          Text('× ${d.$2}', style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
    final none = s.notSold(_menu);
    const most = 12;
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          title(tr('🏆 Best sellers')),
          for (final d in s.best) row(d),
          if (s.least.isNotEmpty) ...[title(tr('Sold least')), for (final d in s.least) row(d)],
          if (none.isNotEmpty) ...[
            title(tr('Not sold in these dates')),
            Text(
              none.take(most).join(', ') +
                  (none.length > most ? ' ${trf('and {n} more', {'n': none.length - most})}' : ''),
              style: TextStyle(height: 1.4, color: AppColors.textSecondary),
            ),
          ],
        ],
      ),
    );
  }

  Widget _order(OrderRequest o) {
    final off = o.isDeclined || o.isCancelled || o.isNotTaken;
    final code = (o.pickupCode ?? '').isEmpty ? '' : ' · #${o.pickupCode}';
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.outline)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${SalesReport.timeText(o.createdAt)}$code',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 2),
                Text(o.lines.join(', '), maxLines: 2, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text(
                  SalesReport.statusText(o),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: off ? AppColors.danger : (o.isDelivered ? AppColors.secondary : AppColors.textSecondary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(
            Formatters.pkr(o.total),
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: off ? AppColors.textSecondary : AppColors.textPrimary,
              decoration: off ? TextDecoration.lineThrough : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _page(SalesReport s) {
    final shown = switch (_show) {
      _Show.completed => s.completed,
      _Show.cancelled => s.cancelled,
      _Show.all => s.orders,
    };
    final notes = [
      if (s.inProgress > 0)
        trf('Still in progress: {n} ({amount}). They count here once you mark them delivered.', {
          'n': s.inProgress,
          'amount': Formatters.pkr(s.inProgressValue),
        }),
      if (s.unanswered > 0) trf('Orders without an answer: {n}', {'n': s.unanswered}),
      tr('Sales are for food only. Delivery charges are not included.'),
    ];
    return CartRefresh(
      onRefresh: _refresh,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        itemCount: shown.length + 1,
        itemBuilder: (context, i) {
          if (i > 0) return _order(shown[i - 1]);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _total(s),
              const SizedBox(height: 12),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _box('${s.completed.length}', tr('Completed orders'), AppColors.secondary),
                    const SizedBox(width: 12),
                    _box(
                      '${s.cancelled.length}',
                      tr('Cancelled orders'),
                      AppColors.danger,
                      sub: s.cancelled.isEmpty ? null : Formatters.pkr(s.cancelledValue),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _row(tr('Average order'), Formatters.pkr(s.average.roundToDouble())),
              if (s.discounts > 0) _row(tr('Discounts given'), Formatters.pkr(s.discounts)),
              _row(tr('Declined by restaurant'), '${s.byRestaurant}'),
              _row(tr('Cancelled by customer'), '${s.byCustomer}'),
              if (s.notTaken > 0) _row(tr('Not taken by customer'), '${s.notTaken}'),
              const SizedBox(height: 6),
              for (final n in notes)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(n, style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary)),
                ),
              _dishes(s),
              const SizedBox(height: 14),
              Builder(
                builder: (button) => FilledButton.icon(
                  onPressed: s.orders.isEmpty || _exporting ? null : () => _export(button, s),
                  icon: const Icon(Icons.share_outlined),
                  label: OneLineText(tr('Export for Excel')),
                ),
              ),
              const SizedBox(height: 20),
              SegmentedButton<_Show>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: _Show.completed, label: OneLineText(tr('Completed'))),
                  ButtonSegment(value: _Show.cancelled, label: OneLineText(tr('Cancelled'))),
                  ButtonSegment(value: _Show.all, label: OneLineText(tr('All orders'))),
                ],
                selected: {_show},
                onSelectionChanged: (v) => setState(() => _show = v.first),
              ),
              if (shown.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Text(
                    tr('No orders to show for these dates.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GradientAppBar(title: Text(tr('Sales report'))),
    body: Column(
      children: [
        _periods(),
        Expanded(
          child: FutureBuilder<SalesReport>(
            future: _report,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) return const Skeleton(SkeletonKind.rows);
              if (snap.hasError) {
                return StateMessage(
                  icon: Icons.cloud_off,
                  title: tr('Couldn’t load your sales'),
                  body: tr('Check your internet and try again.'),
                  action: tr('Try again'),
                  onAction: _refresh,
                );
              }
              return _page(snap.data!);
            },
          ),
        ),
      ],
    ),
  );
}
