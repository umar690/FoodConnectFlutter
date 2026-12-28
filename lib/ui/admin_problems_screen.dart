import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/order_requests.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import 'admin_widgets.dart';
import 'cart_refresh.dart';
import 'order_problem.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: orders customers reported a problem with in the last 30 days, open ones first.
class AdminProblemsScreen extends StatefulWidget {
  const AdminProblemsScreen({super.key});

  @override
  State<AdminProblemsScreen> createState() => _AdminProblemsScreenState();
}

class _AdminProblemsScreenState extends State<AdminProblemsScreen> {
  List<OrderRequest>? _all;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = OrderRequests.openFirst(await OrderRequests.reported(DateTime.now()));
      if (!mounted) return;
      setState(() {
        _all = all;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return Scaffold(
      appBar: GradientAppBar(title: Text(tr('Order problems'))),
      body: _error != null && all == null
          ? StateMessage.error(_error!, () {
              setState(() => _error = null);
              _load();
            })
          : all == null
          ? const Skeleton(SkeletonKind.rows)
          : CartRefresh(
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                children: [
                  Text(
                    tr('What customers reported in the last 30 days. The restaurant sees it too and answers first.'),
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                  if (all.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        tr('No problems reported.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  for (final o in all)
                    ReportedOrderCard(
                      order: o,
                      onSolve: () => runAdminChange(
                        context,
                        () => OrderRequests.solveProblem(o.id),
                        done: tr('Marked as solved'),
                        then: _load,
                      ),
                    ),
                ],
              ),
            ),
    );
  }
}

/// One reported order: the restaurant, the problem, the dishes and how to reach the customer.
class ReportedOrderCard extends StatelessWidget {
  const ReportedOrderCard({super.key, required this.order, required this.onSolve});

  final OrderRequest order;
  final VoidCallback onSolve;

  @override
  Widget build(BuildContext context) {
    final m = MaterialLocalizations.of(context);
    final at = order.problemAt;
    final muted = TextStyle(fontSize: 13, color: AppColors.textSecondary);
    final phone = order.customerPhone ?? '';
    return Card(
      margin: const EdgeInsets.only(top: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(order.restaurantName, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 2),
            Text(
              [
                trf('Order {code}', {'code': order.pickupCode ?? ''}),
                Formatters.pkr(order.total),
                if (at != null)
                  '${m.formatShortMonthDay(at)}, ${m.formatTimeOfDay(TimeOfDay.fromDateTime(at), alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context))}',
              ].join(' · '),
              style: muted,
            ),
            OrderProblemBox(order, onSolve: onSolve),
            const SizedBox(height: 10),
            Text(order.lines.join('\n'), style: const TextStyle(height: 1.35)),
            if ((order.customerName ?? '').isNotEmpty || phone.isNotEmpty)
              Row(
                children: [
                  Expanded(
                    child: Text([if ((order.customerName ?? '').isNotEmpty) '👤 ${order.customerName}', phone].join('\n')),
                  ),
                  if (phone.isNotEmpty)
                    TextButton.icon(
                      onPressed: () => Contact.dial(context, phone),
                      icon: const Icon(Icons.call, size: 18),
                      label: OneLineText(tr('Call')),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
