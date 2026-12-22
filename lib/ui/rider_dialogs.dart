import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../repositories/backend.dart';
import '../repositories/registration_repository.dart';
import '../repositories/rider_ratings_repository.dart';
import '../utils/rider_online.dart';
import '../utils/rider_ratings.dart';
import '../utils/rider_safety.dart';
import 'theme.dart';
import 'widgets.dart';

/// The green used for "Online today" (same colours as the Android app).
class RiderColors {
  RiderColors._();

  static bool _dark(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

  static Color online(BuildContext context) => _dark(context) ? const Color(0xFF3DD17A) : const Color(0xFF1FA855);

  static Color onlineText(BuildContext context) =>
      _dark(context) ? const Color(0xFF7BE3A5) : const Color(0xFF137A3C);

  static Color onlineContainer(BuildContext context) =>
      _dark(context) ? const Color(0xFF173D27) : const Color(0xFFDDF5E5);
}

/// "● Online today" pill.
class RiderOnlinePill extends StatelessWidget {
  const RiderOnlinePill({super.key});

  @override
  Widget build(BuildContext context) => Pill(tr('● Online today'),
      background: RiderColors.onlineContainer(context), color: RiderColors.onlineText(context));
}

/// "What can riders do?" popup on the Riders tab: riders deliver food and other things in the
/// city; you call or WhatsApp them and agree directly. Opens by itself the first time the tab is
/// shown, and again from "What can riders do?".
class RidersGuide {
  RidersGuide._();

  static const _seenKey = 'riders_guide_seen_v1';

  static Future<bool> shouldShow() async {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(_seenKey) ?? false);
  }

  /// [onRegister]: "I’m a rider: register" (null hides that button).
  static Future<void> show(BuildContext context, {VoidCallback? onRegister}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
    if (!context.mounted) return;
    Widget row(IconData icon, String title, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: AppColors.primary, size: 22),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                Text(text, style: TextStyle(color: AppColors.textSecondary)),
              ]),
            ),
          ]),
        );
    final register = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        scrollable: true,
        content: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: CircleAvatar(
              radius: 34,
              backgroundColor: AppColors.primaryContainer,
              child: Icon(Icons.two_wheeler, color: AppColors.primary, size: 36),
            ),
          ),
          const SizedBox(height: 14),
          Center(
            child: Text(tr('Riders deliver more than food'),
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 6),
          Text(
              tr('Local riders in your city can pick up and drop off almost anything. Ask the rider what they can do.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 16),
          row(Icons.restaurant, tr('Food from any restaurant'),
              tr('Order from a restaurant and ask a rider to bring it to you.')),
          row(Icons.shopping_cart_outlined, tr('Shopping from stores'),
              tr('Groceries, bakery items or anything from a shop in the city.')),
          row(Icons.local_shipping_outlined, tr('Medicines and parcels'),
              tr('Pharmacy items, documents or a parcel from one place to another.')),
          row(Icons.chat_outlined, tr('Call or WhatsApp the rider'),
              tr('Tell them what to pick up and where, and agree on the charges directly with the rider.')),
          row(Icons.info_outline, tr('New riders join often'), tr('Riders who registered recently are marked “New”.')),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Find a rider'))),
          ),
          if (onRegister != null)
            SizedBox(
              width: double.infinity,
              child: TextButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('I’m a rider: register'))),
            ),
        ]),
      ),
    );
    if (register == true) onRegister?.call();
  }
}

/// Asks what the customer needs delivered (food, shopping, medicine or a parcel).
Future<RiderDeliveryKind?> askDeliveryKind(BuildContext context) => showDialog<RiderDeliveryKind>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('What do you need delivered?')),
        children: [
          for (final k in RiderDeliveryKind.all)
            SimpleDialogOption(onPressed: () => Navigator.pop(ctx, k), child: Text(tr(k.label))),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 16),
              child: TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
            ),
          ),
        ],
      ),
    );

/// True if [rider] is this phone's own rider profile (riders can't rate themselves).
bool isOwnRider(DeliveryRider rider) {
  if (rider.riderId.isNotEmpty && rider.riderId == MyRegistrations.instance.riderId) return true;
  if (!Backend.isConfigured) return false;
  final uid = FirebaseAuth.instance.currentUser?.uid;
  return uid != null && (rider.ownerUid == uid || rider.riderId == uid);
}

/// "Rate `<rider>`": 1–5 stars. Shows the user's earlier rating; saving replaces it.
/// Completes with true when a rating was saved.
Future<bool> showRateRiderDialog(BuildContext context, DeliveryRider rider) async {
  if (isOwnRider(rider)) {
    toast(context, tr('You can’t rate your own profile.'));
    return false;
  }
  await RiderContactMemory.clear();
  if (!context.mounted) return false;
  final saved = await showDialog<bool>(context: context, builder: (_) => _RateRiderDialog(rider));
  if (saved == true && context.mounted) toast(context, tr('Thanks for rating!'));
  return saved == true;
}

class _RateRiderDialog extends StatefulWidget {
  const _RateRiderDialog(this.rider);
  final DeliveryRider rider;

  @override
  State<_RateRiderDialog> createState() => _RateRiderDialogState();
}

class _RateRiderDialogState extends State<_RateRiderDialog> {
  int _stars = 0;
  /// Null shows "Tap the stars".
  String? _label;
  bool _saving = false;
  /// Optional short written review, shown to other customers.
  final _review = TextEditingController();

  @override
  void initState() {
    super.initState();
    RiderRatingsRepository.instance.myRating(widget.rider.riderId).then((mine) {
      if (mounted && _stars == 0 && RiderRatings.isValidStars(mine.stars)) {
        setState(() {
          _stars = mine.stars;
          _label = trf('Your rating: {rating}', {'rating': tr(RiderRatings.words[mine.stars - 1])});
          if (_review.text.isEmpty) _review.text = mine.comment;
        });
      }
    }).catchError((_) {
      // Not important: the user can still pick stars.
    });
  }

  @override
  void dispose() {
    _review.dispose();
    super.dispose();
  }

  void _pick(int n) => setState(() {
        _stars = n;
        _label = tr(RiderRatings.words[n - 1]);
      });

  Future<void> _save() async {
    if (!RiderRatings.isValidStars(_stars)) {
      setState(() => _label = tr('Pick 1 to 5 stars first'));
      return;
    }
    setState(() => _saving = true);
    try {
      await RiderRatingsRepository.instance.rate(widget.rider.riderId, _stars, comment: _review.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(trf('Rate {name}', {'name': widget.rider.riderName ?? ''})),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= RiderRatings.maxStars; i++)
              IconButton(
                tooltip: tr(RiderRatings.words[i - 1]),
                onPressed: _saving ? null : () => _pick(i),
                icon: Icon(i <= _stars ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: AppColors.primary, size: 34),
              ),
          ]),
          const SizedBox(height: 8),
          Text(_label ?? tr('Tap the stars'), textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 12),
          TextField(
            controller: _review,
            enabled: !_saving,
            minLines: 1,
            maxLines: 4,
            maxLength: RiderSafety.maxComment,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: tr('Write a short review (optional)')),
          ),
        ]),
        actions: [
          TextButton(onPressed: _saving ? null : () => Navigator.pop(context, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: _saving ? null : _save, child: OneLineText(tr('Save'))),
        ],
      );
}
