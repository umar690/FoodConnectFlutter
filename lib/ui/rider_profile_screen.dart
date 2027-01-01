import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/registration_repository.dart';
import '../repositories/rider_ratings_repository.dart';
import '../utils/guide_steps.dart';
import '../utils/rider_online.dart';
import '../utils/share_text.dart';
import 'my_deliveries_screen.dart';
import 'rider_dialogs.dart';
import 'rider_login.dart';
import 'rider_history_screen.dart';
import 'rider_registration_screen.dart';
import 'riders_tab.dart';
import 'skeleton.dart';
import 'tap_guide.dart';
import 'theme.dart';
import 'widgets.dart';

/// Lets a rider manage the profile registered on this device: go online for today, edit their
/// details, hide their contact details, pause availability, or delete the profile permanently.
class RiderProfileScreen extends StatefulWidget {
  const RiderProfileScreen({super.key, required this.riderId});

  final String riderId;

  static Future<void> open(BuildContext context, String riderId) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => RiderProfileScreen(riderId: riderId)));

  @override
  State<RiderProfileScreen> createState() => _RiderProfileScreenState();
}

class _RiderProfileScreenState extends State<RiderProfileScreen> {
  final _repo = RegistrationRepository.instance;
  DeliveryRider? _rider;
  Object? _error;
  bool _loading = true, _saving = false, _missing = false;

  /// Made with another login: the server would refuse every button here.
  bool _notMine = false;

  /// The rider's average stars from customers; null until loaded (or if loading failed).
  String? _ratingText;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await _repo.myRider(widget.riderId);
      // Unreadable with another login: hidden, not deleted.
      final notMine = r == null ? !_repo.isLoginId(widget.riderId) : !await _repo.isMyRider(widget.riderId);
      if (r == null && !notMine) await MyRegistrations.instance.setRiderId(null);
      if (!mounted) return;
      setState(() {
        _rider = r;
        _missing = r == null && !notMine;
        _notMine = notMine;
        _loading = false;
      });
      if (r != null) {
        _loadMyRating(r.riderId);
        // The first time: the Urdu guide for riders.
        TapGuide.showOnce(context, GuideRole.rider, onRiderProfile: true);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _save({bool? available, bool? showPublicly}) async {
    final r = _rider!;
    final newAvailable = available ?? r.isAvailable;
    final newPublic = showPublicly ?? r.publicContactConsent;
    setState(() => _saving = true);
    try {
      await _repo.updateRiderVisibility(r.riderId, available: newAvailable, showPublicly: newPublic);
      if (!mounted) return;
      setState(() {
        r
          ..isAvailable = newAvailable
          ..publicContactConsent = newPublic;
        _saving = false;
      });
      toast(context, tr('Saved.'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  /// The rider's average stars from customers.
  Future<void> _loadMyRating(String riderId) async {
    try {
      final s = (await RiderRatingsRepository.instance.summaries([riderId]))[riderId];
      if (!mounted) return;
      setState(() => _ratingText =
          s == null
          ? tr('No customer ratings yet.')
          : trf('Your rating from customers: {rating}', {'rating': RiderCard.ratingLine(s)}));
    } catch (_) {
      // Leave it hidden.
    }
  }

  /// Go online for today (until midnight) or go offline.
  Future<void> _setOnline(bool online) async {
    final r = _rider!;
    setState(() => _saving = true);
    try {
      await _repo.setRiderOnline(r.riderId, online);
      if (!mounted) return;
      setState(() {
        r.onlineSince = online ? DateTime.now() : null;
        if (online) r.isAvailable = true;
        _saving = false;
      });
      toast(context, online ? tr('You’re online until midnight') : tr('You’re offline now'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  void _openGuide() =>
      TapGuide.show(context, GuideSteps.of(GuideRole.rider, onRiderProfile: true), role: GuideRole.rider);

  Future<void> _editDetails() async {
    await RiderRegistrationScreen.openSelfEdit(context, widget.riderId);
    if (mounted) _load(); // show the saved changes
  }

  /// The Online today card: green when online, grey when offline, waiting when unverified.
  Widget _onlineCard(DeliveryRider r) {
    final verified = r.isVerified;
    final online = verified && RiderOnline.riderIsOnline(r, DateTime.now());
    final title = !verified
        ? tr('Waiting for approval')
        : online
            ? tr('You’re online today')
            : tr('You’re offline');
    final body = !verified
        ? tr('You can go online once the administrator verifies your profile.')
        : online
            ? tr('Customers see a green Online badge on your card and you’re listed first. It switches off by itself at midnight.')
            : tr('Tap Go online when you’re ready to take deliveries today, so customers know they can call you.');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: online ? RiderColors.onlineContainer(context) : null,
        border: Border.all(color: online ? RiderColors.online(context) : AppColors.outline, width: online ? 2 : 1),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: online ? RiderColors.online(context) : AppColors.textSecondary.withValues(alpha: 0.5),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(title,
                style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: online ? RiderColors.onlineText(context) : null)),
          ),
        ]),
        const SizedBox(height: 6),
        Text(body),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: online
              ? OutlinedButton(
                  onPressed: _saving ? null : () => _setOnline(false),
                  child: OneLineText(tr('Go offline')),
                )
              : FilledButton(
                  style: plainButtonStyle(RiderColors.online(context)),
                  onPressed: verified && !_saving ? () => _setOnline(true) : null,
                  child: OneLineText(tr('Go online for today')),
                ),
        ),
      ]),
    );
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Delete your rider profile?')),
        content: Text(tr('Your profile and photo will be permanently removed from City Food Cart. '
            'This can’t be undone.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(
            style: plainButtonStyle(Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: OneLineText(tr('Delete')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await _repo.deleteRider(_rider!);
      if (!mounted) return;
      toast(context, tr('Your rider profile was deleted.'));
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, trf('Couldn’t delete: {error}', {'error': e}));
    }
  }

  String _status(DeliveryRider r) {
    if (r.deactivatedByAdmin) return tr('Turned off by City Food Cart — customers can’t see you.');
    if (!r.isVerified) return tr('Waiting for verification — not shown to customers yet.');
    final visible = r.isAvailable && r.publicContactConsent;
    return trf('Verified — {status}', {
      'status': visible ? tr('Customers can see and contact you.') : tr('Hidden — customers can’t see you.'),
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Skeleton(SkeletonKind.profile);
    } else if (_error != null) {
      body = StateMessage.error(_error!, _load);
    } else if (_missing) {
      body = StateMessage(
        icon: Icons.two_wheeler,
        title: tr('My Rider Profile'),
        body: tr('This profile no longer exists. It may have been deleted.'),
        action: tr('Back'),
        onAction: () => Navigator.pop(context),
      );
    } else if (_notMine) {
      body = RiderLogin.message(context);
    } else {
      final r = _rider!;
      final verified = r.isVerified && !r.deactivatedByAdmin;
      body = ListView(padding: const EdgeInsets.all(16), children: [
        Row(children: [
          CircleAvatar(
            radius: 32,
            backgroundColor: AppColors.secondaryContainer,
            backgroundImage: (r.profileImage ?? '').isEmpty ? null : NetworkImage(r.profileImage!),
            child: (r.profileImage ?? '').isEmpty
                ? Icon(Icons.two_wheeler, color: AppColors.secondary, size: 30)
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(r.riderName ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              Text('${r.cityName ?? ''} · ${RiderCard.vehicleLabel(r.vehicleType)}',
                  style: TextStyle(color: AppColors.textSecondary)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Text(trf('Areas: {areas}', {'areas': r.serviceAreas.join(', ')})),
        Text(trf('Phone: {phone}', {'phone': r.phoneNumber ?? ''})),
        const SizedBox(height: 16),
        GuideTarget('rider_online', child: _onlineCard(r)),
        const SizedBox(height: 12),
        const GuideTarget('rider_deliveries', child: MyDeliveriesButton()),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => RiderHistoryScreen.open(context, r.riderId),
          icon: const Icon(Icons.receipt_long_outlined, size: 18),
          label: OneLineText(tr('Delivery history')),
        ),
        const SizedBox(height: 8),
        GuideTarget('rider_guide', child: OutlinedButton.icon(
          onPressed: _openGuide,
          icon: const Icon(Icons.help_outline, size: 18),
          label: OneLineText(tr('App guide in Urdu')),
        )),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: verified ? AppColors.secondaryContainer : AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(children: [
            Icon(verified ? Icons.verified : Icons.hourglass_top,
                color: verified ? AppColors.secondary : AppColors.primaryDark),
            const SizedBox(width: 10),
            Expanded(child: Text(_status(r))),
          ]),
        ),
        if (_ratingText != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(_ratingText!, style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
          ),
        const SizedBox(height: 8),
        SwitchListTile(
          title: Text(tr('Show my contact details publicly')),
          value: r.publicContactConsent,
          onChanged: _saving ? null : (v) => _save(showPublicly: v),
        ),
        SwitchListTile(
          title: Text(tr('Available for deliveries')),
          value: r.isAvailable,
          onChanged: _saving ? null : (v) => _save(available: v),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _saving ? null : _editDetails,
          icon: const Icon(Icons.edit_outlined),
          label: OneLineText(tr('Edit my details')),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          onPressed: _saving ? null : _delete,
          icon: const Icon(Icons.delete_outline),
          label: OneLineText(tr('Delete my profile')),
        ),
      ]);
    }
    final rider = _rider;
    return Scaffold(
      appBar: GradientAppBar(
        title: Text(tr('My Rider Profile')),
        actions: [
          if (rider != null && !_loading && !_missing)
            Builder(
              builder: (context) => IconButton(
                tooltip: tr('Share'),
                icon: const Icon(Icons.share),
                onPressed: () => ShareText.shareRider(context, rider),
              ),
            ),
        ],
      ),
      body: body,
    );
  }
}
