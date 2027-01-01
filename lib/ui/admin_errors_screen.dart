import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/app_errors.dart';
import '../utils/sales_report.dart';
import 'admin_widgets.dart';
import 'cart_refresh.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: errors the app had on people's phones, the same ones together.
class AdminErrorsScreen extends StatefulWidget {
  const AdminErrorsScreen({super.key, this.load = AppErrors.recent, this.remove = AppErrors.remove});

  /// Replaced in tests.
  final Future<List<AppError>> Function() load;
  final Future<void> Function(AppErrorGroup g) remove;

  @override
  State<AdminErrorsScreen> createState() => _AdminErrorsScreenState();
}

class _AdminErrorsScreenState extends State<AdminErrorsScreen> {
  List<AppErrorGroup>? _all;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final all = AppErrors.grouped(await widget.load());
      if (!mounted) return;
      setState(() {
        _all = all;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Widget _card(AppErrorGroup g) {
    final e = g.last;
    final versions = {for (final x in g.errors) x.version}.join(', ');
    final muted = TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary);
    return Card(
      margin: const EdgeInsets.only(top: 12),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        key: ValueKey('${e.app}|${e.message}'),
        shape: const Border(),
        title: Text(e.message, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
        subtitle: Text(
          [
            e.app == 'iphone' ? tr('iPhone app') : tr('Android app'),
            versions,
            trn(g.errors.length, '1 time', '{n} times'),
            SalesReport.timeText(e.at),
          ].join(' · '),
          style: muted,
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(
              [e.system, e.message, e.details].where((s) => s.isNotEmpty).join('\n\n'),
              style: const TextStyle(fontSize: 12, height: 1.4, fontFamily: 'monospace'),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => runAdminChange(context, () => widget.remove(g), done: tr('Removed'), then: _load),
            icon: const Icon(Icons.check_circle_outline, size: 18),
            label: OneLineText(tr('Solved, remove it')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return Scaffold(
      appBar: GradientAppBar(title: Text(tr('App errors'))),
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
                      'When the app fails on someone’s phone it is listed here. Send the text to your developer. Names, '
                      'numbers and addresses are not included.',
                    ),
                    style: TextStyle(height: 1.4, color: AppColors.textSecondary),
                  ),
                  if (all.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Text(
                        tr('No errors. The app is working well.'),
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  for (final g in all) _card(g),
                ],
              ),
            ),
    );
  }
}
