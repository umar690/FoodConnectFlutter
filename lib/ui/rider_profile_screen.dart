import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/registration_repository.dart';
import '../utils/share_text.dart';
import 'theme.dart';
import 'widgets.dart';

/// Lets a rider manage the profile registered on this device: hide their contact details,
/// pause availability, or delete the profile permanently.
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
      if (r == null) await MyRegistrations.instance.setRiderId(null);
      if (!mounted) return;
      setState(() {
        _rider = r;
        _missing = r == null;
        _loading = false;
      });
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
      toast(context, 'Saved.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, 'Couldn’t save: $e');
    }
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete your rider profile?'),
        content: const Text('Your profile and photo will be permanently removed from City Food Cart. '
            'This can’t be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            style: plainButtonStyle(Theme.of(ctx).colorScheme.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await _repo.deleteRider(_rider!);
      if (!mounted) return;
      toast(context, 'Your rider profile was deleted.');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      toast(context, 'Couldn’t delete: $e');
    }
  }

  String _status(DeliveryRider r) {
    if (r.deactivatedByAdmin) return 'Turned off by City Food Cart — customers can’t see you.';
    if (!r.isVerified) return 'Waiting for verification — not shown to customers yet.';
    final visible = r.isAvailable && r.publicContactConsent;
    return 'Verified — ${visible ? 'Customers can see and contact you.' : 'Hidden — customers can’t see you.'}';
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      body = StateMessage.error(_error!, _load);
    } else if (_missing) {
      body = StateMessage(
        icon: Icons.two_wheeler,
        title: 'My Rider Profile',
        body: 'This profile no longer exists. It may have been deleted.',
        action: 'Back',
        onAction: () => Navigator.pop(context),
      );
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
              Text('${r.cityName ?? ''} · ${r.vehicleType ?? ''}',
                  style: TextStyle(color: AppColors.textSecondary)),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Text('Areas: ${r.serviceAreas.join(', ')}'),
        Text('Phone: ${r.phoneNumber ?? ''}'),
        const SizedBox(height: 16),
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
        const SizedBox(height: 8),
        SwitchListTile(
          title: const Text('Show my contact details publicly'),
          value: r.publicContactConsent,
          onChanged: _saving ? null : (v) => _save(showPublicly: v),
        ),
        SwitchListTile(
          title: const Text('Available for deliveries'),
          value: r.isAvailable,
          onChanged: _saving ? null : (v) => _save(available: v),
        ),
        const SizedBox(height: 24),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
          onPressed: _saving ? null : _delete,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete my profile'),
        ),
      ]);
    }
    final rider = _rider;
    return Scaffold(
      appBar: GradientAppBar(
        title: const Text('My Rider Profile'),
        actions: [
          if (rider != null && !_loading && !_missing)
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Share',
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
