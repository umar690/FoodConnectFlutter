import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/order_requests.dart';
import 'rider_safety_dialogs.dart' show longToast;
import 'theme.dart';

/// Under the customer's order: a button to report a problem or, once reported, what was said and
/// whether the restaurant sorted it out.
class OrderProblemLine extends StatelessWidget {
  const OrderProblemLine(this.order, {super.key});

  final OrderRequest order;

  @override
  Widget build(BuildContext context) {
    if (OrderRequests.canReportProblem(order)) {
      return Align(
        alignment: AlignmentDirectional.centerStart,
        child: TextButton.icon(
          style: TextButton.styleFrom(foregroundColor: AppColors.textSecondary, padding: EdgeInsets.zero),
          onPressed: () => showReportProblem(context, order),
          icon: const Icon(Icons.outlined_flag, size: 20),
          label: OneLineText(tr('Report a problem')),
        ),
      );
    }
    if (order.problem == null) return const SizedBox.shrink();
    final solved = order.problemSolvedAt != null;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Text(
        solved
            ? trf('✅ Your report “{problem}” was marked as solved.', {
                'problem': OrderRequests.problemLabel(order.problem),
              })
            : trf('🚩 You reported “{problem}”. The restaurant and City Food Cart can see it.', {
                'problem': OrderRequests.problemLabel(order.problem),
              }),
        style: TextStyle(height: 1.35, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
      ),
    );
  }
}

/// What went wrong with an order, for the restaurant and the administrator: the reason, the
/// customer's words and, while it's open, "Mark as solved".
class OrderProblemBox extends StatelessWidget {
  const OrderProblemBox(this.order, {super.key, required this.onSolve});

  final OrderRequest order;
  final VoidCallback onSolve;

  @override
  Widget build(BuildContext context) {
    final open = order.hasOpenProblem;
    final color = open ? AppColors.danger : AppColors.textSecondary;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        border: Border.all(color: color, width: open ? 1.5 : 1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            trf('🚩 Customer reported: {problem}', {'problem': OrderRequests.problemLabel(order.problem)}),
            style: TextStyle(fontWeight: FontWeight.bold, color: open ? color : AppColors.textPrimary),
          ),
          if ((order.problemNote ?? '').isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 4), child: Text('“${order.problemNote}”')),
          if (open)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: OutlinedButton(onPressed: onSolve, child: OneLineText(tr('Mark as solved'))),
            )
          else
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(tr('✅ Solved'), style: TextStyle(color: AppColors.textSecondary)),
            ),
        ],
      ),
    );
  }
}

Future<void> showReportProblem(BuildContext context, OrderRequest order) async {
  final sent = await showDialog<bool>(context: context, builder: (_) => _ReportProblem(order));
  if (sent == true && context.mounted) {
    longToast(context, tr('Thank you. The restaurant and City Food Cart can see your report.'));
  }
}

class _ReportProblem extends StatefulWidget {
  const _ReportProblem(this.order);

  final OrderRequest order;

  @override
  State<_ReportProblem> createState() => _ReportProblemState();
}

class _ReportProblemState extends State<_ReportProblem> {
  final _note = TextEditingController();
  String? _problem;
  String? _error;
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final problem = _problem;
    if (problem == null) return setState(() => _error = tr('Choose what went wrong'));
    if (problem == 'other' && _note.text.trim().isEmpty) {
      return setState(() => _error = tr('Write what went wrong'));
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await OrderRequests.reportProblem(widget.order.id, problem, _note.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      debugPrint('Report problem: $e');
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = tr('Couldn’t send it. Check your internet and try again, or call the restaurant.');
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(tr('What went wrong?')),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final p in OrderRequests.problems)
          Semantics(
            inMutuallyExclusiveGroup: true,
            checked: _problem == p,
            child: InkWell(
              onTap: _sending
                  ? null
                  : () => setState(() {
                      _problem = p;
                      _error = null;
                    }),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      _problem == p ? Icons.radio_button_checked : Icons.radio_button_off,
                      color: _problem == p ? AppColors.primary : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(OrderRequests.problemLabel(p))),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        TextField(
          controller: _note,
          enabled: !_sending,
          maxLength: OrderRequests.maxNote,
          minLines: 2,
          maxLines: 4,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: _problem == 'other' ? tr('What happened?') : tr('What happened? (optional)'),
            counterText: '',
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        const SizedBox(height: 10),
        Text(
          tr(
            'The restaurant and City Food Cart’s team see this with your order, name and phone, so they can call '
            'you. You pay the restaurant directly, so it also decides about money back.',
          ),
          style: TextStyle(fontSize: 12.5, height: 1.35, color: AppColors.textSecondary),
        ),
      ],
    ),
    actions: [
      TextButton(onPressed: _sending ? null : () => Navigator.pop(context), child: OneLineText(tr('Cancel'))),
      FilledButton(onPressed: _sending ? null : _send, child: OneLineText(_sending ? tr('Sending…') : tr('Send'))),
    ],
  );
}
