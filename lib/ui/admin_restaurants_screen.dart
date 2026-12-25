import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/backend.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/map_places_parser.dart';
import '../utils/phone_utils.dart';
import 'cart_refresh.dart';
import 'admin_widgets.dart';
import 'menu_editor_screen.dart';
import 'restaurant_details_screen.dart';
import 'restaurant_registration_screen.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator: restaurants by status (Pending / Approved / Rejected). Tap one to approve,
/// reject, feature, edit its details or menu, contact the owner or delete it.
class AdminRestaurantsScreen extends StatefulWidget {
  const AdminRestaurantsScreen({super.key, this.initialTab = 0});

  /// 0 pending, 1 approved, 2 rejected.
  final int initialTab;

  @override
  State<AdminRestaurantsScreen> createState() => _AdminRestaurantsScreenState();
}

class _AdminRestaurantsScreenState extends State<AdminRestaurantsScreen> {
  static const _statuses = [Restaurant.statusPending, Restaurant.statusApproved, Restaurant.statusRejected];
  static List<String> get _titles => [tr('Pending'), tr('Approved'), tr('Rejected')];

  final _repo = AdminRepository.instance;
  List<Restaurant>? _all;
  Object? _error;
  bool _imported = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await _repo.allRestaurants();
      final imported = await StarterGate.imported();
      if (!mounted) return;
      setState(() {
        _all = list;
        _imported = imported;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _open(Future<Object?> route) async {
    await route;
    if (mounted) _load();
  }

  void _change(Future<void> Function() change) => runAdminChange(context, change, then: _load);

  void _actions(Restaurant r) {
    final status = AdminFilters.normalizedStatus(r);
    final id = r.restaurantId;
    final name = r.restaurantName ?? tr('Restaurant');
    final whatsapp = (r.whatsappNumber ?? '').trim().isNotEmpty ? r.whatsappNumber : r.phoneNumber;
    showAdminActions(context, name, [
      if (status != Restaurant.statusApproved)
        AdminAction(tr('Approve (show in app)'), Icons.check_circle_outline,
            () => _change(() => _repo.setApprovalStatus(id, Restaurant.statusApproved))),
      if (status == Restaurant.statusPending)
        AdminAction(tr('Reject'), Icons.block, () => _change(() => _repo.setApprovalStatus(id, Restaurant.statusRejected))),
      if (status == Restaurant.statusApproved) ...[
        AdminAction(r.isFeatured ? tr('Remove from featured') : tr('Feature on home screen'),
            r.isFeatured ? Icons.star_outline : Icons.star, () => _change(() => _repo.setFeatured(id, !r.isFeatured))),
        AdminAction(tr('View in app'), Icons.visibility_outlined,
            () => _open(RestaurantDetailsScreen.open(context, id))),
      ],
      AdminAction(tr('Edit details'), Icons.edit_outlined,
          () => _open(RestaurantRegistrationScreen.openAdmin(context, id))),
      AdminAction(tr('Edit menu'), Icons.restaurant_menu, () => _open(MenuEditorScreen.open(context, id, name))),
      if (PhoneUtils.toE164(r.phoneNumber) != null)
        AdminAction(tr('Call'), Icons.call_outlined, () => Contact.dial(context, r.phoneNumber)),
      if (PhoneUtils.toInternationalDigits(whatsapp) != null)
        AdminAction('WhatsApp', Icons.chat_outlined, () => Contact.whatsApp(context, whatsapp,
            'Assalam o Alaikum, this is City Food Cart about your registration.')),
      if (status == Restaurant.statusApproved)
        AdminAction(tr('Move back to pending (hide from app)'), Icons.visibility_off_outlined,
            () => _change(() => _repo.setApprovalStatus(id, Restaurant.statusPending))),
      AdminAction(tr('Delete permanently'), Icons.delete_outline, () async {
        if (await confirmDelete(context, tr('Delete restaurant?'),
            trf('{name} and all of its dishes will be removed permanently. This can’t be undone.', {'name': name}))) {
          if (mounted) _change(() => _repo.deleteRestaurant(id));
        }
      }, destructive: true),
    ]);
  }

  Widget _list(String status) {
    final rows = AdminFilters.withStatus(_all!, status);
    return CartRefresh(
      onRefresh: _load,
      child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 96), children: [
        if (!_imported)
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 8),
            child: Text(tr('The built-in Hasilpur restaurants aren’t in Firestore yet. Open the dashboard once to '
                'import them, then they appear here.'), style: TextStyle(color: AppColors.textSecondary)),
          ),
        if (rows.isEmpty)
          Padding(
            padding: EdgeInsets.all(32),
            child: Text(tr('Nothing here.'), textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
          ),
        for (final r in rows)
          AdminRowCard(
            icon: CategoryIcons.forRestaurant(r.category),
            title: r.restaurantName ?? '',
            subtitle: [if ((r.category ?? '').isNotEmpty) r.category!, Formatters.locationLine(r)].join(' · '),
            detail: [
              if ((r.ownerName ?? '').trim().isNotEmpty) trf('Owner: {name}', {'name': r.ownerName}),
              if ((r.phoneNumber ?? '').isNotEmpty) r.phoneNumber!,
            ].join(' · '),
            badge: [
              if (r.isFeatured) tr('Featured'),
              if (r.menuIsSample) tr('Sample menu'),
              if (r.source == MapPlacesParser.sourceOsm) tr('From map'),
            ].join(' · '),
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
          title: Text(tr('Restaurants & menus')),
          bottom: TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.white,
            tabs: [
              for (var i = 0; i < 3; i++)
                Tab(text: all == null ? _titles[i] : '${_titles[i]} (${AdminFilters.withStatus(all, _statuses[i]).length})'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => _open(RestaurantRegistrationScreen.openAdmin(context)),
          icon: const Icon(Icons.add),
          label: Text(tr('Add restaurant')),
        ),
        body: _error != null
            ? StateMessage.error(_error!, () {
                setState(() => _error = null);
                _load();
              })
            : all == null
                ? const Skeleton(SkeletonKind.rows)
                : TabBarView(children: [for (final s in _statuses) _list(s)]),
      ),
    );
  }
}
