import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../l10n/app_language.dart';
import '../utils/formatters.dart';
import '../utils/payment.dart';
import '../utils/receipt.dart';
import '../utils/sales_report.dart';
import 'cart_mascot.dart';
import 'theme.dart';
import 'widgets.dart';

/// The bill of an order, and a button that shares it as a picture (WhatsApp, or any other app).
class ReceiptScreen extends StatefulWidget {
  const ReceiptScreen(this.receipt, {super.key});

  final Receipt receipt;

  static Future<void> open(BuildContext context, Receipt receipt) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => ReceiptScreen(receipt)));

  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen> {
  final _paper = GlobalKey();
  bool _busy = false;

  Future<void> _share(BuildContext button) async {
    // iPad needs to know where to anchor the share popover.
    final box = button.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize ? box.localToGlobal(Offset.zero) & box.size : null;
    setState(() => _busy = true);
    try {
      final paper = _paper.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await paper.toImage(pixelRatio: 3);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('${(await getTemporaryDirectory()).path}/${widget.receipt.fileName}');
      await file.writeAsBytes(data!.buffer.asUint8List(), flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'image/png')], sharePositionOrigin: origin),
      );
    } catch (e) {
      debugPrint('Receipt: $e');
      if (mounted) toast(context, tr('Couldn’t make the picture. Please try again.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: GradientAppBar(title: Text(tr('Receipt'))),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Center(
                child: RepaintBoundary(key: _paper, child: ReceiptPaper(widget.receipt)),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: Builder(
                builder: (button) => FilledButton.icon(
                  onPressed: _busy ? null : () => _share(button),
                  icon: const Icon(Icons.share_outlined),
                  label: OneLineText(_busy ? tr('Please wait…') : tr('Share receipt')),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// The paper itself. Always dark on white, whatever theme and text size the phone uses, because it
/// is sent to other people.
class ReceiptPaper extends StatelessWidget {
  const ReceiptPaper(this.r, {super.key});

  final Receipt r;

  static const width = 360.0;
  static const _ink = Color(0xFF221E1C);
  static const _soft = Color(0xFF6B625D);

  Widget _row(String label, String value, {bool bold = false, Color color = _ink}) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: bold ? 18 : 14,
              height: 1.35,
              color: color,
              fontWeight: bold ? FontWeight.w800 : FontWeight.normal,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: bold ? 18 : 14,
            height: 1.35,
            color: color,
            fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  static const _line = Padding(
    padding: EdgeInsets.symmetric(vertical: 12),
    child: CustomPaint(size: Size(double.infinity, 1), painter: _Dashes()),
  );

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 13, height: 1.4, color: _soft);
    return MediaQuery.withNoTextScaling(
      child: Container(
        width: width,
        color: const Color(0xFFF1ECE8),
        padding: const EdgeInsets.all(14),
        child: Container(
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(height: 7, color: CartMascot.red),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      r.restaurant,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 21, height: 1.25, fontWeight: FontWeight.w800, color: _ink),
                    ),
                    if (r.address != null || r.phone != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text([?r.address, ?r.phone].join('\n'), textAlign: TextAlign.center, style: small),
                      ),
                    _line,
                    if (r.code != null) _row(tr('Order code'), r.code!),
                    if (r.date != null) _row(tr('Date'), SalesReport.timeText(r.date)),
                    if (r.customer != null) _row(tr('Customer'), r.customer!),
                    _line,
                    for (final (dish, price) in r.lines) _row(dish, price == null ? '' : Formatters.pkr(price)),
                    _line,
                    if (r.discount > 0 || r.deliveryFee != null) _row(tr('Subtotal'), Formatters.pkr(r.subtotal)),
                    if (r.discount > 0)
                      _row(
                        r.discountName == null ? tr('Discount') : '${tr('Discount')} (${r.discountName})',
                        '−${Formatters.pkr(r.discount)}',
                        color: const Color(0xFF1B7F3B),
                      ),
                    if (r.deliveryFee != null)
                      _row(tr('Delivery'), r.deliveryFee == 0 ? tr('Free') : Formatters.pkr(r.deliveryFee!)),
                    _row(tr('Total'), Formatters.pkr(r.total), bold: true),
                    if (r.isDelivery && r.deliveryFee == null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(tr('Delivery charges are not included.'), style: small),
                      ),
                    if (Payment.line(r.payment) case final pay?)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(pay, style: small),
                      ),
                    _line,
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CartMascot(size: 26),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            r.delivered
                                ? tr('Thank you! Ordered with City Food Cart')
                                : tr('Ordered with City Food Cart'),
                            style: small,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Dashes extends CustomPainter {
  const _Dashes();

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFCFC6C0)
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 0), Offset((x + 4).clamp(0, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => false;
}
