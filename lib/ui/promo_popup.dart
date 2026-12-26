import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/promo_codes.dart';
import 'promo_box.dart';
import 'theme.dart';

/// The offer popup: each time a customer opens a restaurant that shows promo codes to everyone.
/// Gives back the code they want to use, or null.
Future<PromoCode?> showPromoPopup(BuildContext context, Restaurant r, List<PromoCode> codes) =>
    showGeneralDialog<PromoCode>(
      context: context,
      barrierDismissible: true,
      barrierLabel: tr('Close'),
      barrierColor: Colors.black54,
      transitionDuration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 420),
      pageBuilder: (_, _, _) => PromoPopup(restaurant: r, codes: codes),
      transitionBuilder: (_, a, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: ScaleTransition(
          scale: Tween(
            begin: 0.82,
            end: 1.0,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack, reverseCurve: Curves.easeInCubic)),
          child: child,
        ),
      ),
    );

class PromoPopup extends StatelessWidget {
  const PromoPopup({super.key, required this.restaurant, required this.codes});

  final Restaurant restaurant;

  /// At least one; the first is shown big.
  final List<PromoCode> codes;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final p = codes.first;
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: math.min(size.width - 40, 380), maxHeight: size.height - 48),
          child: Material(
            color: AppColors.surface,
            elevation: 12,
            borderRadius: BorderRadius.circular(28),
            clipBehavior: Clip.antiAlias,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(p),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(child: _code(p)),
                        if (p.terms.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            p.terms,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 13.5, height: 1.4, color: AppColors.textSecondary),
                          ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                          onPressed: () => Navigator.pop(context, p),
                          child: OneLineText(tr('Use this code')),
                        ),
                        if (codes.length > 1) ...[
                          const SizedBox(height: 16),
                          Text(
                            tr('More offers here'),
                            style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                          ),
                          const SizedBox(height: 8),
                          for (final other in codes.skip(1))
                            PromoTicket(promo: other, onTap: () => Navigator.pop(context, other)),
                        ],
                        const SizedBox(height: 4),
                        TextButton(onPressed: () => Navigator.pop(context), child: OneLineText(tr('Not now'))),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(PromoCode p) => Container(
    decoration: BoxDecoration(gradient: AppGradients.header),
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    child: Column(
      children: [
        Container(
          width: 56,
          height: 56,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          child: Icon(Icons.local_offer, size: 28, color: AppColors.primaryDark),
        ),
        const SizedBox(height: 12),
        Text(
          trf('Special offer at {restaurant}', {'restaurant': restaurant.restaurantName ?? ''}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, height: 1.35, color: Colors.white),
        ),
        const SizedBox(height: 4),
        FittedBox(
          child: Text(
            p.label,
            style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900, color: Colors.white),
          ),
        ),
      ],
    ),
  );

  Widget _code(PromoCode p) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
    decoration: BoxDecoration(
      color: AppColors.primaryContainer,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.primary, width: 1.5),
    ),
    child: FittedBox(
      child: Text(
        p.code,
        textDirection: TextDirection.ltr,
        style: TextStyle(fontSize: 22, letterSpacing: 2, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
      ),
    ),
  );
}
