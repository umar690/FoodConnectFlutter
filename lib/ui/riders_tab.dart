import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../models/user_profile.dart';
import '../repositories/backend.dart';
import '../repositories/data_repository.dart';
import '../repositories/last_order.dart';
import '../repositories/registration_repository.dart';
import '../repositories/rider_ratings_repository.dart';
import '../repositories/selected_city.dart';
import '../repositories/user_location.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/rider_online.dart';
import '../utils/rider_ratings.dart';
import '../utils/rider_safety.dart';
import '../utils/share_text.dart';
import 'favorite_button.dart';
import 'location_check.dart';
import 'rider_dialogs.dart';
import 'rider_profile_screen.dart';
import 'rider_registration_screen.dart';
import 'rider_safety_dialogs.dart';
import 'theme.dart';
import 'widgets.dart';

/// Verified riders who agreed to show their contact details, for the selected city. Riders who
/// went online today come first, and the "Online today" chip shows only them.
class RidersTab extends StatefulWidget {
  const RidersTab({super.key});

  /// Bumped by the shell each time the Riders tab is opened, so the list is fresh.
  static final shown = ValueNotifier<int>(0);

  @override
  State<RidersTab> createState() => _RidersTabState();
}

class _RidersTabState extends State<RidersTab> with WidgetsBindingObserver {
  String? _loadedFor = '\u0000';
  int _generation = 0;
  bool _loading = true;
  Object? _error;

  /// Everyone loaded for the city; the list shows all of them or only those online today.
  List<DeliveryRider> _all = const [];
  Map<String, RatingSummary> _ratings = const {};
  bool _onlineOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SelectedCity.instance.addListener(_cityChanged);
    RidersTab.shown.addListener(_onShown);
    _cityChanged();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SelectedCity.instance.removeListener(_cityChanged);
    RidersTab.shown.removeListener(_onShown);
    super.dispose();
  }

  /// Back from a call or WhatsApp: offer to rate the rider (if this tab is the one showing).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || !mounted) return;
    if (Visibility.of(context) && (ModalRoute.of(context)?.isCurrent ?? true)) _maybeAskForRating();
  }

  void _onShown() {
    _refresh();
    _maybeShowGuide();
    _maybeAskForRating();
  }

  /// Opens [screen], then reloads the list (a rider may have registered or changed their profile).
  Future<void> _openThenRefresh(Future<void> screen) async {
    await screen;
    if (mounted) _refresh();
  }

  void _cityChanged() {
    final id = SelectedCity.instance.city?.cityId;
    if (id == _loadedFor) return;
    _loadedFor = id;
    _all = const []; // another city: show the spinner, not the old list
    _ratings = const {};
    _refresh();
  }

  Future<void> _refresh() async {
    final generation = ++_generation;
    setState(() {
      _loading = _all.isEmpty;
      _error = null;
    });
    try {
      final riders = await RiderRepository.instance.publicRiders(SelectedCity.instance.city?.cityId);
      if (!mounted || generation != _generation) return;
      setState(() {
        _all = riders;
        _loading = false;
      });
      _loadRatings(riders, generation);
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _all = const [];
        _error = e;
        _loading = false;
      });
    }
  }

  Future<void> _loadRatings(List<DeliveryRider> riders, int generation) async {
    try {
      final ratings = await RiderRatingsRepository.instance.summaries([for (final r in riders) r.riderId]);
      if (mounted && generation == _generation) setState(() => _ratings = ratings);
    } catch (_) {
      // Ratings are extra: the list works without them.
    }
  }

  Future<void> _rate(DeliveryRider rider) async {
    if (await showRateRiderDialog(context, rider) && mounted) _loadRatings(_all, _generation);
  }

  /// First time the Riders tab is opened: what riders can do for you.
  Future<void> _maybeShowGuide() async {
    if (await RidersGuide.shouldShow() && mounted) _showGuide();
  }

  void _showGuide() =>
      RidersGuide.show(context, onRegister: () => _openThenRefresh(RiderRegistrationScreen.open(context)));

  /// Back on the Riders tab a while after calling or WhatsApping a rider: offer to rate them
  /// (once per contact).
  Future<void> _maybeAskForRating() async {
    final rider = await RiderContactMemory.takeReminder(DateTime.now());
    if (rider == null || !mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(trf('Did {name} deliver for you? Rate them', {'name': rider.riderName ?? ''})),
          duration: const Duration(seconds: 8),
          action: SnackBarAction(label: tr('Rate this rider'), onPressed: () => _rate(rider)),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final label = SelectedCity.instance.city?.cityName ?? tr('All Cities');
    final now = DateTime.now();
    final onlineCount = RiderOnline.onlineOnly(_all, now).length;
    final shown = _onlineOnly ? RiderOnline.onlineOnly(_all, now) : RiderOnline.onlineFirst(_all, now);
    final myId = MyRegistrations.instance.riderId;

    Widget list;
    if (_loading) {
      list = const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_error != null) {
      list = EmptyCard(
        _error is NotConfiguredException
            ? tr(
                'The rider directory needs the Firebase connection. Riders appear here once they register and are verified.',
              )
            : tr('Please check your internet connection and try again.'),
      );
    } else {
      list = Column(
        children: [
          if (_all.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
              child: Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(tr('All riders')),
                    selected: !_onlineOnly,
                    onSelected: (_) => setState(() => _onlineOnly = false),
                  ),
                  ChoiceChip(
                    label: Text(trf('🟢 Online today ({n})', {'n': onlineCount})),
                    selected: _onlineOnly,
                    onSelected: (_) => setState(() => _onlineOnly = true),
                  ),
                ],
              ),
            ),
          if (shown.isEmpty)
            EmptyCard(
              _onlineOnly && _all.isNotEmpty
                  ? trf('No riders in {city} have gone online today yet. Tap All riders to call someone anyway.', {
                      'city': label,
                    })
                  : trf('No verified riders listed in {city} yet.', {'city': label}),
            ),
          for (final r in RiderCard.mineFirst(shown, myId))
            r.riderId == myId
                ? RiderCard(
                    r,
                    rating: _ratings[r.riderId],
                    mine: true,
                    onManage: () => _openThenRefresh(RiderProfileScreen.open(context, myId!)),
                  )
                : RiderCard(r, rating: _ratings[r.riderId], onRate: () => _rate(r)),
          // A rider whose own card isn't listed (waiting for approval, paused, another city, or
          // the Online filter) is told why, instead of wondering where they went.
          if (myId != null && !shown.any((r) => r.riderId == myId))
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
              child: Text(
                tr(
                  'Your profile isn’t in this list yet. It shows here once it’s approved and not paused, in its own city. Tap My rider profile to see its status.',
                ),
                style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
              ),
            ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(18)),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: _showGuide,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Find Food Delivery Riders'),
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.secondary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        tr(
                          'Verified riders deliver food, shopping, medicines and parcels in your city. '
                          'Call or WhatsApp a rider and agree on the delivery and charges directly.',
                        ),
                        style: const TextStyle(height: 1.35),
                      ),
                      const SizedBox(height: 10),
                      // What riders do, and safety tips (pay on delivery, never in advance), side by side.
                      Row(
                        children: [
                          Expanded(
                            child: _HeaderLink(
                              icon: Icons.info_outline,
                              label: tr('What riders do'),
                              onTap: _showGuide,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _HeaderLink(
                              icon: Icons.shield_outlined,
                              label: tr('Safety tips'),
                              onTap: () => RiderSafetyDialogs.showTips(context),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      // Tap to check the phone's location again (the city isn't picked by hand).
                      ListenableBuilder(
                        listenable: UserLocation.instance,
                        builder: (context, _) => InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: UserLocation.instance.checking ? null : () => checkUserCity(context),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            child: Row(
                              children: [
                                Icon(Icons.place, color: AppColors.secondary),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    UserLocation.instance.checking ? tr('Finding your location…') : label,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                  ),
                                ),
                                UserLocation.instance.checking
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(strokeWidth: 2),
                                      )
                                    : Icon(Icons.my_location, color: AppColors.secondary, size: 20),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          list,
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
            child: ListenableBuilder(
              listenable: MyRegistrations.instance,
              builder: (context, _) {
                final riderId = MyRegistrations.instance.riderId;
                final register = OutlinedButton.icon(
                  onPressed: () => _openThenRefresh(RiderRegistrationScreen.open(context)),
                  icon: const Icon(Icons.two_wheeler),
                  label: OneLineText(tr('Register as a rider')),
                );
                // Riders who registered on this phone can manage their profile from here too.
                if (riderId == null) return register;
                return Row(
                  children: [
                    Expanded(child: register),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _openThenRefresh(RiderProfileScreen.open(context, riderId)),
                        icon: const Icon(Icons.manage_accounts_outlined),
                        label: OneLineText(tr('My rider profile')),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// A small tappable link in the Riders header: an icon and one line of bold text.
class _HeaderLink extends StatelessWidget {
  const _HeaderLink({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface.withAlpha(0xB3),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: AppColors.secondary, size: 18),
              const SizedBox(width: 6),
              Flexible(
                child: OneLineText(
                  label,
                  style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.secondary),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A rider's card: photo, name, New / Online today badges, stars, details, Call and WhatsApp.
/// Customers and riders arrange delivery directly; the app doesn't assign riders.
class RiderCard extends StatelessWidget {
  const RiderCard(this.r, {super.key, this.rating, this.onRate, this.mine = false, this.onManage});

  final DeliveryRider r;

  /// Average stars (null when nobody has rated the rider yet).
  final RatingSummary? rating;
  final VoidCallback? onRate;

  /// This phone's own rider profile: marked "You", outlined, with a tip and "Manage my profile"
  /// in place of the customer actions (calling, rating, reporting or saving yourself).
  final bool mine;
  final VoidCallback? onManage;

  /// The own profile first, everyone else in the given order.
  static List<DeliveryRider> mineFirst(List<DeliveryRider> list, String? myId) {
    final i = myId == null ? -1 : list.indexWhere((r) => r.riderId == myId);
    if (i <= 0) return list;
    return [list[i], ...list.take(i), ...list.skip(i + 1)];
  }

  /// "👋 This is your profile…" plus a tip that fits today: go online, or you're online.
  static String youHint(bool onlineToday) =>
      '${tr('👋 This is your profile. Customers see it like this.')}\n'
      '${onlineToday ? tr('🟢 You’re online today, so customers know they can call you now.') : tr('💡 Working today? Tap Manage my profile, then Go online for today, so customers see you first.')}';

  static String vehicleLabel(String? type) => switch (type) {
    DeliveryRider.vehicleMotorcycle => tr('🏍 Motorcycle'),
    DeliveryRider.vehicleBicycle => tr('🚲 Bicycle'),
    _ => tr('Other'),
  };

  /// "★ 4.6 (12 ratings)" in the app's language.
  static String ratingLine(RatingSummary s) =>
      trn(s.count, '★ {avg} (1 rating)', '★ {avg} ({n} ratings)', {'avg': RiderRatings.formatAverage(s.average)});

  static String initials(String? name) {
    final parts = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final s = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return s.isEmpty ? '?' : s;
  }

  /// "🏍 Motorcycle · LEB-1234" (the plate lets customers check it's the right rider).
  static String vehicleLine(DeliveryRider r) {
    final plate = (r.vehicleNumber ?? '').trim();
    final vehicle = vehicleLabel(r.vehicleType);
    return plate.isEmpty ? vehicle : '$vehicle · $plate';
  }

  // First contact with any rider: safety tips (pay on delivery, never in advance).
  Future<void> _call(BuildContext context) => RiderSafetyDialogs.beforeContact(context, () async {
    await RiderContactMemory.setLastContacted(r);
    if (context.mounted) await Contact.dial(context, r.phoneNumber);
  });

  Future<void> _whatsApp(BuildContext context) =>
      RiderSafetyDialogs.beforeContact(context, () => _askThenWhatsApp(context));

  /// The WhatsApp message says what is to be delivered and where, so ask both first.
  Future<void> _askThenWhatsApp(BuildContext context) async {
    final kind = await askDeliveryKind(context);
    if (kind == null || !context.mounted) return;
    final areas = r.serviceAreas;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(tr('Where do you need delivery?')),
        children: [
          for (final a in areas) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, a), child: Text(a)),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: Text(tr('Another area…'))),
        ],
      ),
    );
    if (picked == null || !context.mounted) return;
    var area = picked;
    if (area.isEmpty) {
      final typed = await _typeArea(context);
      if (typed == null || !context.mounted) return;
      area = typed.isNotEmpty ? typed : (SelectedCity.instance.city?.cityName ?? r.cityName ?? '');
    }
    await RiderContactMemory.setLastContacted(r);
    await LastOrder.instance.load();
    if (!context.mounted) return;
    await Contact.whatsApp(
      context,
      r.whatsappNumber,
      RiderDeliveryKind.message(kind.phrase, area) + LastOrder.instance.pickupLine(DateTime.now()),
    );
  }

  Future<String?> _typeArea(BuildContext context) {
    final input = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(tr('Your area')),
        content: TextField(
          controller: input,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(hintText: tr('e.g. Model Town')),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, input.text.trim()), child: OneLineText(tr('Continue'))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final online = RiderOnline.riderIsOnline(r, now);
    final areas = r.serviceAreas.isEmpty ? (r.cityName ?? '') : r.serviceAreas.join(', ');
    final charges = r.deliveryCharges == null
        ? tr('Ask about delivery charges')
        : trf('Delivery charges: {amount}', {'amount': Formatters.pkr(r.deliveryCharges!)});
    final rating = this.rating;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      shape: mine
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: AppColors.primary, width: 2),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (mine)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(16)),
                child: Text(
                  youHint(online),
                  style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.textSecondary),
                ),
              ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: online ? RiderColors.online(context) : Colors.transparent, width: 2),
                  ),
                  child: CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.secondaryContainer,
                    foregroundImage: notBlank(r.profileImage) ? NetworkImage(r.profileImage!) : null,
                    child: Text(
                      initials(r.riderName),
                      style: TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.riderName ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(vehicleLine(r), style: TextStyle(color: AppColors.textSecondary)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (mine)
                            Pill(tr('You'), background: AppColors.primaryContainer, color: AppColors.primaryDark),
                          online
                              ? const RiderOnlinePill()
                              : Pill(
                                  tr('Available for deliveries'),
                                  background: AppColors.secondaryContainer,
                                  color: AppColors.secondary,
                                ),
                          // "New" until the rider has a few ratings, so customers know there's little history yet.
                          if (RiderSafety.isNewRider(rating?.count ?? 0))
                            Pill(tr('New'), background: AppColors.primaryContainer, color: AppColors.primaryDark),
                        ],
                      ),
                    ],
                  ),
                ),
                if (!mine)
                  FavoriteButton(
                    type: Favorite.typeRider,
                    itemId: r.riderId,
                    name: r.riderName,
                    subtitle: r.serviceAreas.isNotEmpty ? r.serviceAreas.join(', ') : (r.cityName ?? ''),
                  ),
                Builder(
                  builder: (context) => IconButton(
                    tooltip: tr('Share'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.share_outlined, color: AppColors.textSecondary, size: 20),
                    onPressed: () => ShareText.shareRider(context, r),
                  ),
                ),
                // Report the rider (fraud, no delivery, ...)
                if (!mine)
                  IconButton(
                    tooltip: tr('Report rider'),
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.outlined_flag, color: AppColors.textSecondary, size: 20),
                    onPressed: () => RiderSafetyDialogs.showReport(context, r),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // Why customers can trust this rider: verified since, ID checked.
            Text(
              riderTrustLine(r),
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.secondary),
            ),
            const SizedBox(height: 2),
            InkWell(
              borderRadius: BorderRadius.circular(8),
              // Tapping the rating line: read the written reviews (riders can read their own, not rate).
              onTap: mine
                  ? () => RiderSafetyDialogs.showReviews(context, r, null)
                  : onRate == null
                  ? null
                  : () => RiderSafetyDialogs.showReviews(context, r, onRate!),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  rating == null
                      ? (mine
                            ? tr('☆ No ratings yet. They show here after customers rate you.')
                            : tr('☆ No ratings yet · tap to rate'))
                      : ratingLine(rating),
                  style: TextStyle(
                    color: rating == null ? AppColors.textSecondary : AppColors.primaryDark,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Text(trf('Areas: {areas}', {'areas': areas})),
            if (notBlank(r.workingHours)) Text(r.workingHours!, style: TextStyle(color: AppColors.textSecondary)),
            Text(charges, style: TextStyle(color: AppColors.textSecondary)),
            if (notBlank(r.phoneNumber)) Text(r.phoneNumber!, style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            if (mine)
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onManage,
                  icon: const Icon(Icons.manage_accounts_outlined),
                  label: OneLineText(tr('Manage my profile')),
                ),
              )
            else
              Row(
                children: [
                  if (notBlank(r.phoneNumber))
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => _call(context),
                        icon: const Icon(Icons.call),
                        label: OneLineText(tr('Call')),
                      ),
                    ),
                  if (notBlank(r.phoneNumber) && notBlank(r.whatsappNumber)) const SizedBox(width: 8),
                  if (notBlank(r.whatsappNumber))
                    Expanded(
                      child: FilledButton.icon(
                        style: gradientButtonStyle(AppGradients.rider),
                        onPressed: () => _whatsApp(context),
                        icon: const Icon(Icons.chat),
                        label: const OneLineText('WhatsApp'),
                      ),
                    ),
                ],
              ),
            if (onRate != null)
              Center(
                child: TextButton.icon(
                  onPressed: onRate,
                  icon: const Icon(Icons.star_outline_rounded),
                  label: OneLineText(tr('Rate this rider')),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
