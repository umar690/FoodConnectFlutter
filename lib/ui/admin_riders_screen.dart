import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../utils/contact.dart';
import '../utils/phone_utils.dart';
import 'admin_widgets.dart';
import 'rider_registration_screen.dart';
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
  static const _titles = ['Pending', 'Verified', 'Deactivated'];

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
    final name = r.riderName ?? 'Rider';
    final whatsapp = (r.whatsappNumber ?? '').trim().isNotEmpty ? r.whatsappNumber : r.phoneNumber;
    showAdminActions(context, name, [
      switch (tab) {
        RiderTab.pending => AdminAction('Verify (show publicly if rider consents)', Icons.verified_outlined,
            () => _change(() => _repo.setRiderVerified(id, true))),
        RiderTab.verified =>
          AdminAction('Remove verification', Icons.remove_moderator_outlined, () => _change(() => _repo.setRiderVerified(id, false))),
        RiderTab.deactivated =>
          AdminAction('Reactivate', Icons.restart_alt, () => _change(() => _repo.setRiderDeactivated(id, false))),
      },
      AdminAction('Edit details', Icons.edit_outlined, () async {
        await RiderRegistrationScreen.openAdminEdit(context, id);
        if (mounted) _load();
      }),
      if (PhoneUtils.toE164(r.phoneNumber) != null)
        AdminAction('Call', Icons.call_outlined, () => Contact.dial(context, r.phoneNumber)),
      if (PhoneUtils.toInternationalDigits(whatsapp) != null)
        AdminAction('WhatsApp', Icons.chat_outlined, () => Contact.whatsApp(context, whatsapp,
            'Assalam o Alaikum, this is FoodConnect Pakistan about your registration.')),
      if (tab != RiderTab.deactivated)
        AdminAction('Deactivate', Icons.block, () => _change(() => _repo.setRiderDeactivated(id, true))),
      AdminAction('Delete permanently', Icons.delete_outline, () async {
        if (await confirmDelete(
            context, 'Delete rider profile?', '$name’s profile will be removed permanently. This can’t be undone.')) {
          if (mounted) _change(() => _repo.deleteRider(id));
        }
      }, destructive: true),
    ]);
  }

  Widget _list(RiderTab tab) {
    final rows = AdminFilters.inTab(_all!, tab);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 24), children: [
        if (rows.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Text('Nothing here.', textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (final r in rows)
          AdminRowCard(
            icon: (r.riderName ?? '').isEmpty ? '?' : r.riderName!.substring(0, 1).toUpperCase(),
            title: r.riderName ?? '',
            subtitle: [r.cityName ?? '', if (r.vehicleType != null) r.vehicleType!, if (r.phoneNumber != null) r.phoneNumber!]
                .where((s) => s.isNotEmpty)
                .join(' · '),
            detail: r.serviceAreas.join(', '),
            badge: tab == RiderTab.verified ? (AdminFilters.isPublic(r) ? 'Public' : 'Hidden by rider') : null,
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
          title: const Text('Delivery riders'),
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
                ? const Center(child: CircularProgressIndicator())
                : TabBarView(children: [for (final t in _tabs) _list(t)]),
      ),
    );
  }
}
