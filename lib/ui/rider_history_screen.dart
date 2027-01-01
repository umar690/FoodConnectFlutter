import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/rider_history.dart';
import '../utils/formatters.dart';
import '../utils/sales_report.dart';
import 'cart_refresh.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// The rider's finished deliveries: how many today, in the last 7 days and this month, the delivery
/// charges of them, and the list.
class RiderHistoryScreen extends StatefulWidget {
  const RiderHistoryScreen({super.key, required this.riderId, this.load = RiderHistory.load, this.now});

  final String riderId;

  /// Replaced in tests.
  final Future<List<RiderDelivery>> Function(String riderId, DateTime now) load;
  final DateTime? now;

  static Future<void> open(BuildContext context, String riderId) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => RiderHistoryScreen(riderId: riderId)));

  @override
  State<RiderHistoryScreen> createState() => _RiderHistoryScreenState();
}

class _RiderHistoryScreenState extends State<RiderHistoryScreen> {
  List<RiderDelivery>? _all;
  Object? _error;

  DateTime get _now => widget.now ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = await widget.load(widget.riderId, _now);
      if (!mounted) return;
      setState(() {
        _all = all;
        _error = null;
      });
    } catch (e) {
      debugPrint('Delivery history: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  Widget _box(String label, DeliveryTotal t) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          OneLineText(
            label,
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          OneLineText(
            '${t.count}',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
          ),
          OneLineText(
            Formatters.pkr(t.fees),
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
          ),
        ],
      ),
    ),
  );

  Widget _row(RiderDelivery d) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.outline))),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.restaurantName, style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(
                [SalesReport.timeText(d.at), if (d.code != null) trf('Order {code}', {'code': d.code})].join(' · '),
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Text(
          d.fee == null ? '–' : Formatters.pkr(d.fee!),
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final now = _now;
    final muted = TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary);
    return Scaffold(
      appBar: GradientAppBar(title: Text(tr('Delivery history'))),
      body: _error != null && all == null
          ? StateMessage(
              icon: Icons.cloud_off,
              title: tr('Couldn’t load your deliveries'),
              body: tr('Please check your internet connection and try again.'),
              action: tr('Try again'),
              onAction: () {
                setState(() => _error = null);
                _load();
              },
            )
          : all == null
          ? const Skeleton(SkeletonKind.rows)
          : CartRefresh(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Row(
                    children: [
                      _box(tr('Today'), RiderHistory.today(all, now)),
                      const SizedBox(width: 8),
                      _box(tr('Last 7 days'), RiderHistory.week(all, now)),
                      const SizedBox(width: 8),
                      _box(tr('This month'), RiderHistory.month(all, now)),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    tr('The amounts are the delivery charges of the orders you brought. Settle the money with each restaurant.'),
                    style: muted,
                  ),
                  const SizedBox(height: 8),
                  if (all.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        tr('No deliveries yet. Each order you bring shows here after it’s marked delivered.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(height: 1.4, color: AppColors.textSecondary),
                      ),
                    ),
                  for (final d in all) _row(d),
                ],
              ),
            ),
    );
  }
}
