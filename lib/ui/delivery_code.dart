import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/delivery_codes.dart';
import 'theme.dart';

/// The customer's delivery code, on their order card until the food is there ([load] is replaced in
/// tests). Shows nothing until the code is known.
class DeliveryCodeBox extends StatelessWidget {
  const DeliveryCodeBox(this.orderId, {super.key, this.load = DeliveryCodes.mine});

  final String orderId;
  final Future<String?> Function(String orderId) load;

  @override
  Widget build(BuildContext context) => FutureBuilder<String?>(
    future: load(orderId),
    builder: (context, snap) {
      final code = snap.data;
      if (code == null) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        decoration: BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.primary, width: 1.5),
        ),
        child: Column(
          children: [
            Text(
              tr('Your delivery code'),
              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
            ),
            const SizedBox(height: 4),
            Semantics(
              label: code.split('').join(' '),
              excludeSemantics: true,
              child: Text(
                code.split('').join('  '),
                textDirection: TextDirection.ltr,
                style: TextStyle(fontSize: 30, height: 1.2, fontWeight: FontWeight.w800, color: AppColors.textPrimary),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              tr('Tell it to the rider only when you have your food in your hands.'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textPrimary),
            ),
          ],
        ),
      );
    },
  );
}

/// Four digits typed by the rider or the restaurant.
class CodeField extends StatelessWidget {
  const CodeField({super.key, required this.controller, required this.label, this.error, this.enabled = true});

  final TextEditingController controller;
  final String label;
  final String? error;
  final bool enabled;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    keyboardType: TextInputType.number,
    textAlign: TextAlign.center,
    maxLength: 4,
    autocorrect: false,
    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, letterSpacing: 8),
    decoration: InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 3,
      counterText: '',
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}

/// "Order 1234 delivered?" for the restaurant. With [askCode] it can type the customer's code as
/// proof, or leave it empty. Gives back the code ('' without one), or null on Cancel.
Future<String?> showDeliveredDialog(BuildContext context, {required String order, required bool askCode}) =>
    showDialog<String>(
      context: context,
      builder: (_) => _DeliveredDialog(order: order, askCode: askCode),
    );

class _DeliveredDialog extends StatefulWidget {
  const _DeliveredDialog({required this.order, required this.askCode});

  final String order;
  final bool askCode;

  @override
  State<_DeliveredDialog> createState() => _DeliveredDialogState();
}

class _DeliveredDialogState extends State<_DeliveredDialog> {
  final _code = TextEditingController();
  bool _wrong = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _done() {
    final code = _code.text.trim();
    if (code.isNotEmpty && !DeliveryCodes.isValid(code)) {
      setState(() => _wrong = true);
      return;
    }
    Navigator.pop(context, code);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(trf('Order {code} delivered?', {'code': widget.order})),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tr('Mark it delivered once the customer has the food. This ends the order.')),
        if (widget.askCode) ...[
          const SizedBox(height: 16),
          CodeField(
            controller: _code,
            label: tr('Customer’s code (optional)'),
            error: _wrong ? tr('The code has 4 digits') : null,
          ),
          const SizedBox(height: 6),
          Text(
            tr('With the customer’s code you have proof that they got it.'),
            style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: OneLineText(tr('Cancel'))),
      FilledButton(onPressed: _done, child: OneLineText(tr('Mark delivered'))),
    ],
  );
}
