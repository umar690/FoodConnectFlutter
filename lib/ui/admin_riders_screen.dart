import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/registration_repository.dart';
import '../utils/contact.dart';
import '../utils/phone_utils.dart';
import 'cart_refresh.dart';
import 'admin_widgets.dart';
import 'rider_registration_screen.dart';
import 'rider_safety_dialogs.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: delivery riders (Pending / Verified / Deactivated). A verified rider appears
/// publicly only while they also consent and mark themselves available.
class AdminRidersScreen extends StatefulWidget {
  const AdminRidersScreen({super.key, this.initialTab = 0});

  /// 0 pending, 1 verified, 2 deactivated.
  final int initialTab;

  @override
  State<AdminRidersScreen> createState() => _AdminRidersScreenState();
}

class _AdminRidersScreenState extends State<AdminRidersScreen> {
  static const _tabs = RiderTab.values;
  static List<String> get _titles => [tr('Pending'), tr('Verified'), tr('Deactivated')];

  final _repo = AdminRepository.instance;
  List<DeliveryRider>? _all;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _repo.allRiders();
      if (!mounted) return;
      setState(() {
        _all = list;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _change(Future<void> Function() change) => runAdminChange(context, change, then: _load);

  void _actions(DeliveryRider r) {
    final tab = AdminFilters.tabOf(r);
    final id = r.riderId;
    final name = r.riderName ?? tr('Rider');
    final whatsapp = (r.whatsappNumber ?? '').trim().isNotEmpty ? r.whatsappNumber : r.phoneNumber;
    showAdminActions(context, name, [
      switch (tab) {
        RiderTab.pending => AdminAction(tr('Verify (show publicly if rider consents)'), Icons.verified_outlined,
            () => _change(() => _repo.setRiderVerified(id, true))),
        RiderTab.verified =>
          AdminAction(tr('Remove verification'), Icons.remove_moderator_outlined, () => _change(() => _repo.setRiderVerified(id, false))),
        RiderTab.deactivated =>
          AdminAction(tr('Reactivate'), Icons.restart_alt, () => _change(() => _repo.setRiderDeactivated(id, false))),
      },
      AdminAction(tr('View CNIC details'), Icons.badge_outlined, () => _showIdentity(r)),
      if (r.reportCount > 0)
        AdminAction(trf('View reports ({n})', {'n': r.reportCount}), Icons.outlined_flag, () => _showReports(r)),
      r.idChecked
          ? AdminAction(tr('Remove ID checked'), Icons.remove_done, () => _change(() => _repo.setRiderIdChecked(id, false)))
          : AdminAction(tr('Mark ID checked'), Icons.done_all, () => _change(() => _repo.setRiderIdChecked(id, true))),
      AdminAction(tr('Edit details'), Icons.edit_outlined, () async {
        await RiderRegistrationScreen.openAdminEdit(context, id);
        if (mounted) _load();
      }),
      if (PhoneUtils.toE164(r.phoneNumber) != null)
        AdminAction(tr('Call'), Icons.call_outlined, () => Contact.dial(context, r.phoneNumber)),
      if (PhoneUtils.toInternationalDigits(whatsapp) != null)
        AdminAction('WhatsApp', Icons.chat_outlined, () => Contact.whatsApp(context, whatsapp,
            'Assalam o Alaikum, this is City Food Cart about your registration.')),
      if (tab != RiderTab.deactivated)
        AdminAction(tr('Deactivate'), Icons.block, () => _change(() => _repo.setRiderDeactivated(id, true))),
      AdminAction(tr('Delete permanently'), Icons.delete_outline, () async {
        if (await confirmDelete(
            context, tr('Delete rider profile?'), trf('{name}’s profile will be removed permanently. This can’t be undone.', {'name': name}))) {
          if (mounted) _change(() => _repo.deleteRider(id));
        }
      }, destructive: true),
    ]);
  }

  /// The rider's private identity as per CNIC, to check before verifying them.
  Future<void> _showIdentity(DeliveryRider r) async {
    try {
      final id = await _repo.riderIdentity(r.riderId);
      if (!mounted) return;
      // Buttons for the private ID photos the rider added (if any).
      final labels = [tr('CNIC front'), tr('CNIC back'), tr('Selfie')];
      final photos = <(String, String)>[
        for (var i = 0; i < RegistrationRepository.idPhotoKeys.length; i++)
          if (id?[RegistrationRepository.idPhotoKeys[i]] case final String path when path.isNotEmpty) (labels[i], path),
      ];
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          scrollable: true,
          title: Text(tr('View CNIC details')),
          content: SelectableText(id == null
              ? tr('No CNIC details: this rider registered before they were asked for. Ask them on WhatsApp before verifying.')
              : trf('Name: {name}\nFather’s name: {father}\nCNIC: {cnic}\n\nAddress (as per CNIC):\n{address}', {
                  'name': r.riderName ?? '',
                  'father': '${id['fatherName'] ?? ''}',
                  'cnic': '${id['cnic'] ?? ''}',
                  'address': '${id['cnicAddress'] ?? ''}',
                })),
          actions: [
            for (final (label, path) in photos)
              TextButton.icon(
                onPressed: () => _openIdPhoto(label, path),
                icon: const Icon(Icons.image_outlined),
                label: OneLineText(label),
              ),
            TextButton(onPressed: () => Navigator.pop(c), child: OneLineText(tr('OK'))),
          ],
        ),
      );
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t do that: {error}', {'error': '$e'}));
    }
  }

  /// One of the rider's private ID photos, full screen.
  Future<void> _openIdPhoto(String label, String path) async {
    try {
      final url = await _repo.idPhotoUrl(path);
      if (mounted) showImage(context, url, label);
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t do that: {error}', {'error': '$e'}));
    }
  }

  /// Customers' reports about the rider, with "Clear reports" once checked.
  Future<void> _showReports(DeliveryRider r) async {
    try {
      final reports = await _repo.riderReports(r.riderId);
      if (!mounted) return;
      final sb = StringBuffer();
      for (final rep in reports) {
        if (sb.isNotEmpty) sb.write('\n\n');
        sb.write('• ${reportReasonLabel(rep.reason)}');
        if (rep.createdAt != null) sb.write('  (${dayMonthYear(rep.createdAt!)})');
        final note = (rep.note ?? '').trim();
        if (note.isNotEmpty) sb.write('\n$note');
      }
      final clear = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          scrollable: true,
          title: Text(trf('Reports about {name}', {'name': r.riderName ?? ''})),
          content: SelectableText(sb.isEmpty ? tr('No reports about this rider.') : sb.toString()),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: OneLineText(tr('Close'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: OneLineText(tr('Clear reports'))),
          ],
        ),
      );
      if (clear == true && mounted) _change(() => _repo.clearRiderReports(r.riderId));
    } catch (e) {
      if (mounted) toast(context, trf('Couldn’t do that: {error}', {'error': '$e'}));
    }
  }

  Widget _list(RiderTab tab) {
    final rows = AdminFilters.inTab(_all!, tab);
    return CartRefresh(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
        if (rows.isEmpty)
          Padding(
            padding: EdgeInsets.all(32),
            child: Text(tr('Nothing here.'), textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (final r in rows)
          AdminRowCard(
            icon: (r.riderName ?? '').isEmpty ? '?' : r.riderName!.substring(0, 1).toUpperCase(),
            title: r.riderName ?? '',
            subtitle: [r.cityName ?? '', if (r.vehicleType != null) r.vehicleType!, if (r.phoneNumber != null) r.phoneNumber!]
                .where((s) => s.isNotEmpty)
                .join(' · '),
            detail: r.serviceAreas.join(', '),
            // Reported by customers: check the reports before verifying again.
            badge: r.reportCount > 0
                ? trf('Reported {n}×', {'n': r.reportCount})
                : tab == RiderTab.verified
                    ? (AdminFilters.isPublic(r) ? tr('Public') : tr('Hidden by rider'))
                    : null,
            onTap: () => _actions(r),
          ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final all = _all;
    return DefaultTabController(
      length: 3,
      initialIndex: widget.initialTab.clamp(0, 2),
      child: Scaffold(
        appBar: GradientAppBar(
          title: Text(tr('Delivery riders')),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              for (var i = 0; i < 3; i++)
                Tab(text: all == null ? _titles[i] : '${_titles[i]} (${AdminFilters.inTab(all, _tabs[i]).length})'),
            ],
          ),
        ),
        body: _error != null
            ? StateMessage.error(_error!, () {
                setState(() => _error = null);
                _load();
              })
            : all == null
                ? const Skeleton(SkeletonKind.rows)
                : TabBarView(children: [for (final t in _tabs) _list(t)]),
      ),
    );
  }
}
