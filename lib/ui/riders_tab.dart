import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/backend.dart';
import '../repositories/data_repository.dart';
import '../repositories/registration_repository.dart';
import '../repositories/selected_city.dart';
import '../repositories/user_location.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import '../utils/share_text.dart';
import 'location_check.dart';
import 'rider_profile_screen.dart';
import 'rider_registration_screen.dart';
import 'theme.dart';
import 'widgets.dart';

/// Verified riders who agreed to show their contact details, for the selected city.
class RidersTab extends StatefulWidget {
  const RidersTab({super.key});

  /// Bumped by the shell each time the Riders tab is opened, so the list is fresh.
  static final shown = ValueNotifier<int>(0);

  @override
  State<RidersTab> createState() => _RidersTabState();
}

class _RidersTabState extends State<RidersTab> {
  Future<List<DeliveryRider>>? _riders;
  String? _loadedFor = '\u0000';

  @override
  void initState() {
    super.initState();
    SelectedCity.instance.addListener(_cityChanged);
    RidersTab.shown.addListener(_refresh);
    _cityChanged();
  }

  @override
  void dispose() {
    SelectedCity.instance.removeListener(_cityChanged);
    RidersTab.shown.removeListener(_refresh);
    super.dispose();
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
    final future = RiderRepository.instance.publicRiders(id);
    // Block body: an arrow would hand the Future back to setState, which Flutter rejects.
    setState(() {
      _riders = future;
    });
  }

  Future<void> _refresh() async {
    final future = RiderRepository.instance.publicRiders(SelectedCity.instance.city?.cityId);
    setState(() {
      _riders = future;
    });
    await future.catchError((_) => <DeliveryRider>[]);
  }

  @override
  Widget build(BuildContext context) {
    final label = SelectedCity.instance.city?.cityName ?? 'All Cities';
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(physics: const AlwaysScrollableScrollPhysics(), padding: const EdgeInsets.only(bottom: 24), children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Find Food Delivery Riders',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.secondary)),
            const SizedBox(height: 6),
            const Text(
                'Riders listed here have verified their profile and agreed to show their contact details. '
                'City Food Cart does not assign riders or take bookings — you contact the rider and agree on delivery directly.'),
            const SizedBox(height: 10),
            // Tap to check the phone's location again (the city isn't picked by hand).
            ListenableBuilder(
              listenable: UserLocation.instance,
              builder: (context, _) => InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: UserLocation.instance.checking ? null : () => checkUserCity(context),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    Icon(Icons.place, color: AppColors.secondary),
                    const SizedBox(width: 4),
                    Expanded(
                        child: Text(UserLocation.instance.checking ? 'Finding your location…' : label,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
                    UserLocation.instance.checking
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(Icons.my_location, color: AppColors.secondary, size: 20),
                  ]),
                ),
              ),
            ),
          ]),
        ),
        FutureBuilder<List<DeliveryRider>>(
          future: _riders,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator()));
            }
            if (snap.hasError) {
              return EmptyCard(snap.error is NotConfiguredException
                  ? 'The rider directory needs the Firebase connection. Riders appear here once they register and are verified.'
                  : 'Please check your internet connection and try again.');
            }
            final riders = snap.data ?? const [];
            if (riders.isEmpty) return EmptyCard('No verified riders listed in $label yet.');
            return Column(children: [for (final r in riders) _RiderCard(r)]);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: OutlinedButton.icon(
            onPressed: () => _openThenRefresh(RiderRegistrationScreen.open(context)),
            icon: const Icon(Icons.two_wheeler),
            label: const Text('Register as a Delivery Rider'),
          ),
        ),
        // Riders who registered on this phone can manage their profile from here too.
        ListenableBuilder(
          listenable: MyRegistrations.instance,
          builder: (context, _) {
            final riderId = MyRegistrations.instance.riderId;
            if (riderId == null) return const SizedBox.shrink();
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: TextButton.icon(
                onPressed: () => _openThenRefresh(RiderProfileScreen.open(context, riderId)),
                icon: const Icon(Icons.manage_accounts_outlined),
                label: const Text('Manage my rider profile'),
              ),
            );
          },
        ),
      ]),
    );
  }
}

class _RiderCard extends StatelessWidget {
  const _RiderCard(this.r);
  final DeliveryRider r;

  static String vehicleLabel(String? type) => switch (type) {
        DeliveryRider.vehicleMotorcycle => '🏍 Motorcycle',
        DeliveryRider.vehicleBicycle => '🚲 Bicycle',
        _ => 'Other',
      };

  static String initials(String? name) {
    final parts = (name ?? '').trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty);
    final s = parts.take(2).map((p) => p[0].toUpperCase()).join();
    return s.isEmpty ? '?' : s;
  }

  /// Asks which area the delivery is for, then opens WhatsApp with that in the message.
  Future<void> _whatsApp(BuildContext context) async {
    final areas = r.serviceAreas;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Where do you need delivery?'),
        children: [
          for (final a in areas) SimpleDialogOption(onPressed: () => Navigator.pop(ctx, a), child: Text(a)),
          SimpleDialogOption(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Another area…')),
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
    await Contact.whatsApp(context, r.whatsappNumber, Contact.riderMessage(area));
  }

  Future<String?> _typeArea(BuildContext context) {
    final input = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Your area'),
        content: TextField(
          controller: input,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'e.g. Model Town'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, input.text.trim()), child: const Text('Continue')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final areas = r.serviceAreas.isEmpty ? (r.cityName ?? '') : r.serviceAreas.join(', ');
    final charges = r.deliveryCharges == null
        ? 'Ask about delivery charges'
        : 'Delivery charges: ${Formatters.pkr(r.deliveryCharges!)}';
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: AppColors.secondaryContainer,
              foregroundImage: notBlank(r.profileImage) ? NetworkImage(r.profileImage!) : null,
              child: Text(initials(r.riderName),
                  style: TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.riderName ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(vehicleLabel(r.vehicleType), style: TextStyle(color: AppColors.textSecondary)),
              ]),
            ),
            Pill('Available', background: AppColors.secondaryContainer, color: AppColors.secondary),
            Builder(
              builder: (context) => IconButton(
                tooltip: 'Share',
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.share_outlined, color: AppColors.textSecondary, size: 20),
                onPressed: () => ShareText.shareRider(context, r),
              ),
            ),
          ]),
          const SizedBox(height: 10),
          Text('Areas: $areas'),
          if (notBlank(r.workingHours)) Text(r.workingHours!, style: TextStyle(color: AppColors.textSecondary)),
          Text(charges, style: TextStyle(color: AppColors.textSecondary)),
          if (notBlank(r.phoneNumber)) Text(r.phoneNumber!, style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 10),
          Row(children: [
            if (notBlank(r.phoneNumber))
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => Contact.dial(context, r.phoneNumber),
                  icon: const Icon(Icons.call),
                  label: const Text('Call Rider'),
                ),
              ),
            if (notBlank(r.phoneNumber) && notBlank(r.whatsappNumber)) const SizedBox(width: 8),
            if (notBlank(r.whatsappNumber))
              Expanded(
                child: FilledButton.icon(
                  style: gradientButtonStyle(AppGradients.rider),
                  onPressed: () => _whatsApp(context),
                  icon: const Icon(Icons.chat),
                  label: const Text('WhatsApp'),
                ),
              ),
          ]),
        ]),
      ),
    );
  }
}
