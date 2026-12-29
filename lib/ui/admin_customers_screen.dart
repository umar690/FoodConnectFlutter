import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/customer_reports.dart';
import '../repositories/order_requests.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/sales_report.dart';
import 'admin_widgets.dart';
import 'cart_refresh.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: customers who didn't take their orders, as reported by restaurants, with "Block"
/// and "Unblock". The Firestore rules refuse a blocked customer's orders.
class AdminCustomersScreen extends StatefulWidget {
  const AdminCustomersScreen({super.key, this.load});

  /// Reads the reports and what is blocked (tests pass their own).
  final Future<(List<CustomerReport>, Set<String>)> Function()? load;

  @override
  State<AdminCustomersScreen> createState() => _AdminCustomersScreenState();
}

class _AdminCustomersScreenState extends State<AdminCustomersScreen> {
  List<ReportedCustomer>? _all;
  Set<String> _blocked = const {};
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static Future<(List<CustomerReport>, Set<String>)> _read() async =>
      (CustomerReports.recent(DateTime.now()), CustomerReports.blockedKeys()).wait;

  Future<void> _load() async {
    try {
      final (reports, blocked) = await (widget.load ?? _read)();
      if (!mounted) return;
      setState(() {
        _all = CustomerReports.byCustomer(reports);
        _blocked = blocked;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<bool> _ask(String title, String body, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(yes)),
          ],
        ),
      ) ??
      false;

  Future<void> _setBlocked(Set<String> keys, bool block) async {
    if (block) {
      final yes = await _ask(
        tr('Block this customer?'),
        tr(
          'They can’t send orders from this login or with this phone number, to any restaurant. The number was typed '
          'by the customer, so it can belong to someone else: call it first.',
        ),
        tr('Block'),
      );
      if (!yes) return;
    }
    if (!mounted) return;
    await runAdminChange(
      context,
      () => CustomerReports.setBlocked(keys, block),
      done: block ? tr('Blocked. They can’t order any more.') : tr('Unblocked. They can order again.'),
      then: _load,
    );
  }

  Future<void> _dismiss(ReportedCustomer c) async {
    final yes = await _ask(
      tr('Remove these reports?'),
      tr('For a mistake by the restaurant. The reports about this customer are deleted and can’t be brought back.'),
      tr('Remove'),
    );
    if (!yes || !mounted) return;
    await runAdminChange(context, () => CustomerReports.dismiss(c), done: tr('Removed'), then: _load);
  }

  Widget _card(ReportedCustomer c) {
    final blocked = c.keys.any(_blocked.contains);
    final phone = c.phone ?? '';
    final muted = TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: blocked ? AppColors.danger : AppColors.outline, width: blocked ? 1.5 : 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    (c.name ?? '').isEmpty ? tr('Customer without a name') : c.name!,
                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                ),
                if (blocked) Pill(tr('Blocked')),
              ],
            ),
            Row(
              children: [
                Expanded(child: Text(phone.isEmpty ? tr('No phone number') : phone)),
                if (phone.isNotEmpty)
                  TextButton.icon(
                    onPressed: () => Contact.dial(context, phone),
                    icon: const Icon(Icons.call, size: 18),
                    label: OneLineText(tr('Call')),
                  ),
              ],
            ),
            Text(
              trn(c.reports.length, '1 order not taken', '{n} orders not taken'),
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.danger),
            ),
            for (final r in c.reports.take(5))
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '• ${r.restaurantName} · ${OrderRequests.notTakenLabel(r.reason)} · ${Formatters.pkr(r.total)} · '
                  '${SalesReport.timeText(r.createdAt)}',
                  style: muted,
                ),
              ),
            if (c.reports.length > 5) Text(trf('and {n} more', {'n': c.reports.length - 5}), style: muted),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(onPressed: () => _dismiss(c), child: OneLineText(tr('Remove report'))),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => _setBlocked(c.keys, !blocked),
                    child: OneLineText(blocked ? tr('Unblock') : tr('Block')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final shown = {for (final c in all ?? const <ReportedCustomer>[]) ...c.keys};
    final others = _blocked.where((k) => !shown.contains(k)).toList()..sort();
    return Scaffold(
      appBar: GradientAppBar(title: Text(tr('Fake orders'))),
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
                    tr(
                      'Customers who didn’t take their order in the last 90 days, as restaurants reported. Block one to '
                      'stop their orders.',
                    ),
                    style: TextStyle(height: 1.35, color: AppColors.textSecondary),
                  ),
                  if (all.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        tr('No fake orders reported.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  for (final c in all) _card(c),
                  if (others.isNotEmpty) ...[
                    const SizedBox(height: 24),
                    Text(tr('Also blocked'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    for (final k in others)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              k.startsWith('+')
                                  ? k
                                  : trf('Login {id}', {'id': k.length > 8 ? '${k.substring(0, 8)}…' : k}),
                            ),
                          ),
                          TextButton(onPressed: () => _setBlocked({k}, false), child: OneLineText(tr('Unblock'))),
                        ],
                      ),
                  ],
                ],
              ),
            ),
    );
  }
}
