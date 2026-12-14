import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/places_repository.dart';
import '../repositories/registration_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/validators.dart';
import 'form_widgets.dart';
import 'theme.dart';
import 'widgets.dart';

/// Rider registration. The profile starts unverified and appears in the rider directory only
/// after City Food Cart verifies it, and only because the rider agreed to show it.
///
/// An administrator can edit a rider's information; their photo, status and consent stay as
/// they are.
class RiderRegistrationScreen extends StatefulWidget {
  const RiderRegistrationScreen({super.key, this.adminEditId});

  /// The rider an administrator edits; null for a new registration.
  final String? adminEditId;

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const RiderRegistrationScreen()));

  /// Administrator: edit a rider. True when saved.
  static Future<bool?> openAdminEdit(BuildContext context, String riderId) => Navigator.push<bool>(
      context, MaterialPageRoute(builder: (_) => RiderRegistrationScreen(adminEditId: riderId)));

  @override
  State<RiderRegistrationScreen> createState() => _RiderRegistrationScreenState();
}

class _RiderRegistrationScreenState extends State<RiderRegistrationScreen> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _areas = TextEditingController();
  final _hours = TextEditingController();
  final _charges = TextEditingController();

  City? _city = SelectedCity.instance.city;
  bool _whatsappSame = true;
  String? _vehicle; // the rider must choose
  bool _consent = false;
  PickedPhoto? _photo;
  Set<RiderField> _errors = {};
  bool _busy = false;

  late final List<City> _cities = CityRepository.instance.activeCities;

  /// The profile an administrator is editing.
  DeliveryRider? _editing;
  bool _loading = false;

  bool get _admin => widget.adminEditId != null;

  @override
  void initState() {
    super.initState();
    if (_admin) _load(widget.adminEditId!);
  }

  Future<void> _load(String id) async {
    setState(() => _loading = true);
    try {
      final r = await AdminRepository.instance.rider(id);
      if (!mounted) return;
      if (r == null) {
        toast(context, 'This entry no longer exists.');
        Navigator.pop(context);
        return;
      }
      setState(() {
        _editing = r;
        _name.text = r.riderName ?? '';
        _phone.text = r.phoneNumber ?? '';
        final wa = r.whatsappNumber?.trim() ?? '';
        _whatsappSame = wa.isEmpty || wa == r.phoneNumber;
        if (!_whatsappSame) _whatsapp.text = wa;
        final cityId = r.cityId;
        if (cityId != null) {
          var city = _cities.where((c) => c.cityId == cityId).firstOrNull;
          if (city == null) {
            city = CityRepository.instance.findById(cityId) ?? City(cityId, r.cityName ?? cityId, '', 0, 0);
            _cities.add(city);
          }
          _city = city;
        }
        _areas.text = r.serviceAreas.join(', ');
        _vehicle = r.vehicleType;
        _hours.text = r.workingHours ?? '';
        if (r.deliveryCharges != null) _charges.text = r.deliveryCharges!.round().toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      toast(context, 'Couldn’t load: $e');
      Navigator.pop(context);
    }
  }

  Future<void> _saveAsAdmin(DeliveryRider rider) async {
    final e = _editing!;
    rider
      ..riderId = e.riderId
      ..profileImage = e.profileImage
      ..isVerified = e.isVerified
      ..isAvailable = e.isAvailable
      ..publicContactConsent = e.publicContactConsent
      ..ownerUid = e.ownerUid
      ..deactivatedByAdmin = e.deactivatedByAdmin
      ..createdAt = e.createdAt;
    setState(() => _busy = true);
    try {
      await AdminRepository.instance.saveRider(rider);
      if (!mounted) return;
      toast(context, 'Saved');
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, err);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _whatsapp, _areas, _hours, _charges]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _err(RiderField f, String message) => _errors.contains(f) ? message : null;

  Future<void> _submit({bool withoutPhoto = false}) async {
    FocusScope.of(context).unfocus();
    final whatsappText = _whatsappSame ? _phone.text.trim() : _whatsapp.text.trim();
    final errors = RiderValidator.validate(
      name: _name.text,
      phone: _phone.text,
      whatsapp: whatsappText,
      cityId: _city?.cityId,
      areasText: _areas.text,
      vehicle: _vehicle,
      hours: _hours.text,
      chargesText: _charges.text,
      consent: _admin || _consent,
    );
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(fixFieldsMessage)));
      return;
    }

    final rider = DeliveryRider(
      riderName: _name.text.trim(),
      phoneNumber: _phone.text.trim(),
      whatsappNumber: whatsappText,
      cityId: _city!.cityId,
      cityName: _city!.cityName,
      serviceAreas: RiderValidator.parseAreas(_areas.text),
      vehicleType: _vehicle,
      workingHours: _hours.text.trim(),
      deliveryCharges: RiderValidator.parseCharges(_charges.text),
    );
    if (_admin) return _saveAsAdmin(rider);

    setState(() => _busy = true);
    try {
      await RegistrationRepository.instance.registerRider(rider, photo: withoutPhoto ? null : _photo?.file);
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitted(context,
          title: 'Registration submitted',
          body: 'Thank you! Your profile will appear in the rider directory after City Food Cart '
              'verifies it. You can hide or delete it any time from More → My Rider Profile.');
    } on PhotoUploadException {
      if (!mounted) return;
      setState(() => _busy = false);
      if (await askSubmitWithoutPhotos(context, single: true)) _submit(withoutPhoto: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _admin ? 'Edit rider' : 'Rider Registration';
    if (_loading) {
      return Scaffold(appBar: GradientAppBar(title: Text(title)), body: const Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: GradientAppBar(title: Text(title)),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(
            // The Scaffold shrinks above the keyboard and the focused field scrolls into view;
            // dragging the form hides the keyboard.
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration:
                BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(14)),
            child: Text(_admin
                ? 'Edit the rider’s information. Their photo and their consent to show contact details stay as '
                    'the rider set them.'
                : 'Your profile is checked by City Food Cart before it is shown. Customers '
                    'contact you directly; the app never assigns orders to you.'),
          ),

          if (!_admin) ...[
          const FormSection('Profile photo (optional)'),
          Row(children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: AppColors.secondaryContainer,
              backgroundImage: _photo == null ? null : MemoryImage(_photo!.bytes),
              child: _photo == null ? Icon(Icons.person, size: 40, color: AppColors.secondary) : null,
            ),
            const SizedBox(width: 16),
            OutlinedButton.icon(
              onPressed: () async {
                final p = await pickPhoto(context, maxSide: 720);
                if (p != null) setState(() => _photo = p);
              },
              icon: const Icon(Icons.add_a_photo_outlined),
              label: Text(_photo == null ? 'Add photo' : 'Change photo'),
            ),
          ]),
          ],

          const FormSection('Your details'),
          FormTextField(
              controller: _name,
              label: 'Full name',
              keyboard: TextInputType.name,
              capitalization: TextCapitalization.words,
              error: _err(RiderField.name, 'Enter your full name')),
          FormTextField(
              controller: _phone,
              label: 'Contact number',
              keyboard: TextInputType.phone,
              error: _err(RiderField.phone, phoneError)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('WhatsApp is on the same number'),
            value: _whatsappSame,
            onChanged: (v) => setState(() => _whatsappSame = v ?? true),
          ),
          if (!_whatsappSame)
            FormTextField(
                controller: _whatsapp,
                label: 'WhatsApp number',
                keyboard: TextInputType.phone,
                error: _err(RiderField.whatsapp, phoneError)),

          const FormSection('Where and when you deliver'),
          FormDropdown(
              label: 'City',
              items: [for (final c in _cities) c.cityName],
              value: _city?.cityName,
              onChanged: (v) => setState(() => _city = _cities.where((c) => c.cityName == v).firstOrNull),
              error: _err(RiderField.city, 'Choose your city')),
          FormTextField(
              controller: _areas,
              label: 'Delivery areas',
              helper: 'Separate areas with commas, e.g. Model Town, Main Bazaar',
              maxLines: 3,
              capitalization: TextCapitalization.words,
              error: _err(RiderField.areas, 'Enter 1 to 15 areas, separated by commas')),
          const Text('Vehicle type', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final v in const [
              DeliveryRider.vehicleMotorcycle,
              DeliveryRider.vehicleBicycle,
              DeliveryRider.vehicleOther,
            ])
              ChoiceChip(label: Text(v), selected: _vehicle == v, onSelected: (_) => setState(() => _vehicle = v)),
          ]),
          if (_errors.contains(RiderField.vehicle))
            Padding(
              padding: const EdgeInsets.only(top: 4, left: 12),
              child: Text('Choose your vehicle type',
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
            ),
          const SizedBox(height: 16),
          FormTextField(
              controller: _hours,
              label: 'Working hours',
              helper: 'e.g. 11:00 AM – 11:00 PM, every day',
              error: _err(RiderField.hours, 'Enter your working hours')),
          FormTextField(
              controller: _charges,
              label: 'Delivery charges (Rs., optional)',
              keyboard: TextInputType.number,
              inputFormatters: digitsOnly,
              error: _err(RiderField.charges, 'Enter an amount from 0 to 5000, or leave empty')),

          if (!_admin) ...[
          const FormSection('Consent'),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged: (v) => setState(() {
              _consent = v ?? false;
              if (_consent) _errors.remove(RiderField.consent);
            }),
            title: const Text(
                'I agree that my name, photo, phone and WhatsApp numbers, areas, hours and charges are shown '
                'publicly in City Food Cart after verification. I can hide or delete my profile at any time.',
                style: TextStyle(fontSize: 14)),
          ),
          if (_errors.contains(RiderField.consent)) const FieldError('Please agree to show your details publicly'),
          ],

          const SizedBox(height: 24),
          FilledButton(
            style: gradientButtonStyle(AppGradients.rider, minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : () => _submit(),
            child: _busy
                ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 12),
                    Text(_admin ? 'Saving…' : 'Submitting…'),
                  ])
                : Text(_admin ? 'Save rider' : 'Submit for verification'),
          ),
        ]),
      ),
    );
  }
}
