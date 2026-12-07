import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/backend.dart';
import '../repositories/data_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/contact.dart';
import '../utils/formatters.dart';
import 'rider_registration_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

/// Verified riders who agreed to show their contact details, for the selected city.
class RidersTab extends StatefulWidget {
  const RidersTab({super.key});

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
    _cityChanged();
  }

  @override
  void dispose() {
    SelectedCity.instance.removeListener(_cityChanged);
    super.dispose();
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
      child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Container(
          margin: const EdgeInsets.all(16),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(18)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Find Food Delivery Riders',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.secondary)),
            const SizedBox(height: 6),
            const Text(
                'Riders listed here have verified their profile and agreed to show their contact details. '
                'FoodConnect Pakistan does not assign riders or take bookings — you contact the rider and agree on delivery directly.'),
            const SizedBox(height: 10),
            Row(children: [
              const Icon(Icons.place, color: AppColors.secondary),
              const SizedBox(width: 4),
              Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
              TextButton(onPressed: () => Shell.goTo(context, ShellTab.cities), child: const Text('Change city')),
            ]),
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
            onPressed: () => RiderRegistrationScreen.open(context),
            icon: const Icon(Icons.two_wheeler),
            label: const Text('Register as a Delivery Rider'),
          ),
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
                  style: const TextStyle(color: AppColors.secondary, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.riderName ?? '', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                Text(vehicleLabel(r.vehicleType), style: const TextStyle(color: AppColors.textSecondary)),
              ]),
            ),
            const Pill('Available', background: AppColors.secondaryContainer, color: AppColors.secondary),
          ]),
          const SizedBox(height: 10),
          Text('Areas: $areas'),
          if (notBlank(r.workingHours)) Text(r.workingHours!, style: const TextStyle(color: AppColors.textSecondary)),
          Text(charges, style: const TextStyle(color: AppColors.textSecondary)),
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
                  style: FilledButton.styleFrom(backgroundColor: AppColors.secondary),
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
