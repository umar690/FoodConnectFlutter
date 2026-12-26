import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/places_repository.dart';
import '../repositories/registration_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/cnic.dart';
import '../utils/rider_ratings.dart';
import '../utils/rider_safety.dart';
import '../utils/validators.dart';
import 'form_widgets.dart';
import 'rider_profile_screen.dart';
import 'rider_safety_dialogs.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Rider registration. The profile starts unverified and appears in the rider directory only
/// after City Food Cart verifies it, and only because the rider agreed to show it.
///
/// An administrator can edit a rider's information; their photo, status and consent stay as
/// they are. A rider can edit their own details the same way ([selfEdit]); a new name or
/// number sends the profile back for verification.
///
/// One rider profile per person: a phone that already has one opens it instead of the form.
class RiderRegistrationScreen extends StatefulWidget {
  const RiderRegistrationScreen({super.key, this.adminEditId, this.selfEdit = false});

  /// The rider being edited (by an administrator, or by the rider when [selfEdit]); null for a
  /// new registration.
  final String? adminEditId;

  /// The rider edits their own details (from My Rider Profile).
  final bool selfEdit;

  /// The registration form, or this phone's existing rider profile.
  static Future<void> open(BuildContext context) {
    final mine = MyRegistrations.instance.riderId;
    if (mine != null) {
      toast(context, tr('You already have a rider profile. Each rider registers once — edit it here.'));
      return RiderProfileScreen.open(context, mine);
    }
    return Navigator.push(context, MaterialPageRoute(builder: (_) => const RiderRegistrationScreen()));
  }

  /// A new profile for this login, when the one on this phone belongs to another login.
  static Future<void> openNew(BuildContext context) =>
      Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => const RiderRegistrationScreen()));

  /// The rider edits their own details. True when saved.
  static Future<bool?> openSelfEdit(BuildContext context, String riderId) => Navigator.push<bool>(
      context, MaterialPageRoute(builder: (_) => RiderRegistrationScreen(adminEditId: riderId, selfEdit: true)));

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
  // Identity as per CNIC (new registrations only; kept private).
  final _father = TextEditingController();
  final _cnic = TextEditingController();
  final _address = TextEditingController();
  bool _fatherBad = false, _cnicBad = false, _addressBad = false;
  // Bike number plate (required for motorcycles).
  final _plate = TextEditingController();
  bool _plateBad = false;
  /// Optional ID photos: CNIC front, CNIC back, selfie (private, for the "ID checked" badge).
  final List<PickedPhoto?> _idPhotos = [null, null, null];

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

  /// Editing an existing profile (administrator, or the rider themself).
  bool get _admin => widget.adminEditId != null;

  bool get _self => _admin && widget.selfEdit;

  @override
  void initState() {
    super.initState();
    if (_admin) _load(widget.adminEditId!);
  }

  Future<void> _load(String id) async {
    setState(() => _loading = true);
    try {
      final r = _self ? await RegistrationRepository.instance.myRider(id) : await AdminRepository.instance.rider(id);
      if (!mounted) return;
      if (r == null) {
        toast(context, tr('This entry no longer exists.'));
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
        _plate.text = r.vehicleNumber ?? '';
        if (r.deliveryCharges != null) _charges.text = r.deliveryCharges!.round().toString();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      toast(context, trf('Couldn’t load: {error}', {'error': e}));
      Navigator.pop(context);
    }
  }

  /// The rider saves their own changes; a new name or numbers need verifying again.
  Future<void> _saveOwnDetails(DeliveryRider rider) async {
    final before = _editing!;
    final reverify = before.isVerified && RiderEdits.needsReverify(before, rider);
    if (reverify) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Verify again?')),
          content: Text(tr('You changed your name, phone or WhatsApp number. Customers won’t see your profile '
              'until City Food Cart verifies the new details. Save anyway?')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Save and verify again'))),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy = true);
    try {
      await RegistrationRepository.instance.updateMyRiderDetails(before, rider);
      if (!mounted) return;
      toast(
          context,
          reverify
              ? tr('Saved. Your profile is hidden until City Food Cart verifies your new details.')
              : tr('Your details are updated'));
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, err);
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
      ..createdAt = e.createdAt
      ..onlineSince = e.onlineSince
      ..reportCount = e.reportCount
      ..verifiedAt = e.verifiedAt
      ..idChecked = e.idChecked;
    setState(() => _busy = true);
    try {
      await AdminRepository.instance.saveRider(rider);
      if (!mounted) return;
      toast(context, tr('Saved'));
      Navigator.pop(context, true);
    } catch (err) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, err);
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _whatsapp, _areas, _hours, _charges, _father, _cnic, _address, _plate]) {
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
    final cnicNumber = Cnic.normalize(_cnic.text);
    // Number plate: needed for motorcycles, so customers can check it's the right rider.
    final plateText = _plate.text.trim();
    final plateNumber = RiderSafety.normalizePlate(plateText);
    setState(() {
      _errors = errors;
      _fatherBad = !_admin && !Cnic.isValidFatherName(_father.text);
      _cnicBad = !_admin && cnicNumber == null;
      _addressBad = !_admin && !Cnic.isValidAddress(_address.text);
      _plateBad = plateText.isEmpty ? RiderSafety.plateRequired(_vehicle) : plateNumber == null;
    });
    if (errors.isNotEmpty || _fatherBad || _cnicBad || _addressBad || _plateBad) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(fixFieldsMessage))));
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
      vehicleNumber: plateNumber,
    );
    if (_self) return _saveOwnDetails(rider);
    if (_admin) return _saveAsAdmin(rider);

    setState(() => _busy = true);
    try {
      await RegistrationRepository.instance.registerRider(
          rider,
          {'fatherName': _father.text.trim(), 'cnic': cnicNumber!, 'cnicAddress': _address.text.trim()},
          photo: withoutPhoto ? null : _photo?.file,
          idPhotos: [for (final p in _idPhotos) p?.file],
          onIdPhotosFailed: () {
            if (mounted) {
              longToast(context, tr('Your ID photos couldn’t be uploaded, so your registration was sent without them. '
                  'Our team may ask for them on WhatsApp.'));
            }
          });
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitted(context,
          title: tr('Registration submitted'),
          body: tr('Thank you! Your profile will appear in the rider directory after City Food Cart '
              'verifies it. You can hide or delete it any time from Account → My Rider Profile.'));
    } on AlreadyRegisteredException catch (e) {
      // One rider profile per person: this login already has one, so open it instead.
      await MyRegistrations.instance.setRiderId(e.riderId);
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, tr('You already have a rider profile. Each rider registers once — edit it here.'));
      Navigator.pushReplacement(
          context, MaterialPageRoute(builder: (_) => RiderProfileScreen(riderId: e.riderId)));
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

  static List<String> get _idPhotoLabels => [tr('CNIC front'), tr('CNIC back'), tr('Selfie')];

  /// One optional ID photo: thumbnail, name and Add button.
  Widget _idPhotoRow(int slot) {
    final picked = _idPhotos[slot];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(children: [
        Container(
          width: 64,
          height: 44,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: AppColors.secondaryContainer, borderRadius: BorderRadius.circular(10)),
          child: picked == null
              ? Icon(Icons.badge_outlined, color: AppColors.primary)
              : Image.memory(picked.bytes, fit: BoxFit.cover),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(_idPhotoLabels[slot], style: const TextStyle(fontSize: 15))),
        OutlinedButton.icon(
          onPressed: () async {
            final p = await pickPhoto(context, maxSide: 1280);
            if (p != null && mounted) setState(() => _idPhotos[slot] = p);
          },
          icon: const Icon(Icons.add),
          label: OneLineText(tr('Add')),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = _self ? tr('Edit my details') : (_admin ? tr('Edit rider') : tr('Rider Registration'));
    if (_loading) {
      return Scaffold(appBar: GradientAppBar(title: Text(title)), body: const Skeleton(SkeletonKind.form));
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
            child: Text(_self
                ? tr('Update your areas, hours, vehicle and charges any time. Changing your name, phone or WhatsApp '
                    'number needs City Food Cart to verify you again.')
                : _admin
                ? tr('Edit the rider’s information. Their photo and their consent to show contact details stay as '
                    'the rider set them.')
                : tr('Your profile is checked by City Food Cart before it is shown. Customers '
                    'contact you directly; the app never assigns orders to you.')),
          ),

          if (!_admin) ...[
          FormSection(tr('Profile photo (optional)')),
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
              label: OneLineText(_photo == null ? tr('Add photo') : tr('Change photo')),
            ),
          ]),
          ],

          FormSection(tr('Your details')),
          FormTextField(
              controller: _name,
              label: tr('Full name'),
              keyboard: TextInputType.name,
              capitalization: TextCapitalization.words,
              error: _err(RiderField.name, tr('Enter your full name'))),
          FormTextField(
              controller: _phone,
              label: tr('Contact number'),
              keyboard: TextInputType.phone,
              error: _err(RiderField.phone, tr(phoneError))),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(tr('WhatsApp is on the same number')),
            value: _whatsappSame,
            onChanged: (v) => setState(() => _whatsappSame = v ?? true),
          ),
          if (!_whatsappSame)
            FormTextField(
                controller: _whatsapp,
                label: tr('WhatsApp number'),
                keyboard: TextInputType.phone,
                error: _err(RiderField.whatsapp, tr(phoneError))),

          if (!_admin) ...[
            FormSection(tr('Identity (as per CNIC)')),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.lock_outline, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                    tr('Kept private: only the City Food Cart team sees this, to verify you. It is never shown to customers.'),
                    style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
              ),
            ]),
            const SizedBox(height: 8),
            FormTextField(
                controller: _father,
                label: tr('Father’s name'),
                keyboard: TextInputType.name,
                capitalization: TextCapitalization.words,
                error: _fatherBad ? tr('Enter your father’s name (at least 3 letters)') : null),
            FormTextField(
                controller: _cnic,
                label: tr('CNIC number'),
                helper: '12345-1234567-1',
                keyboard: TextInputType.number,
                inputFormatters: [CnicInputFormatter()],
                error: _cnicBad ? tr('Enter your 13-digit CNIC number, e.g. 12345-1234567-1') : null),
            FormTextField(
                controller: _address,
                label: tr('Complete address (as per CNIC)'),
                helper: tr('House no., street, area, city: exactly as written on your CNIC'),
                keyboard: TextInputType.streetAddress,
                capitalization: TextCapitalization.words,
                maxLines: 3,
                inputFormatters: [LengthLimitingTextInputFormatter(Cnic.maxAddress)],
                error: _addressBad ? tr('Enter your complete address as written on your CNIC') : null),
            // Optional: CNIC photos and a selfie for the "ID checked" badge (private).
            FormSection(tr('Speed up verification (optional)')),
            Text(
                tr('Add clear photos of your CNIC (front and back) and a selfie. Only our team sees them, and they '
                    'get you the 🪪 ID checked badge.'),
                style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
            for (var i = 0; i < _idPhotos.length; i++) _idPhotoRow(i),
          ],

          FormSection(tr('Where and when you deliver')),
          FormDropdown(
              label: tr('City'),
              items: [for (final c in _cities) c.cityName],
              value: _city?.cityName,
              onChanged: (v) => setState(() => _city = _cities.where((c) => c.cityName == v).firstOrNull),
              error: _err(RiderField.city, tr('Choose your city'))),
          FormTextField(
              controller: _areas,
              label: tr('Delivery areas'),
              helper: tr('Separate areas with commas, e.g. Model Town, Main Bazaar'),
              maxLines: 3,
              capitalization: TextCapitalization.words,
              error: _err(RiderField.areas, tr('Enter 1 to 15 areas, separated by commas'))),
          Text(tr('Vehicle type'), style: const TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, children: [
            for (final v in const [
              DeliveryRider.vehicleMotorcycle,
              DeliveryRider.vehicleBicycle,
              DeliveryRider.vehicleOther,
            ])
              ChoiceChip(label: Text(tr(v)), selected: _vehicle == v, onSelected: (_) => setState(() => _vehicle = v)),
          ]),
          if (_errors.contains(RiderField.vehicle))
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 4, start: 12),
              child: Text(tr('Choose your vehicle type'),
                  style: TextStyle(color: Theme.of(context).colorScheme.error, fontSize: 12)),
            ),
          const SizedBox(height: 16),
          FormTextField(
              controller: _plate,
              label: tr('Bike number plate'),
              helper: tr('As on your bike, e.g. LEB-1234. Customers see it to check it’s you.'),
              capitalization: TextCapitalization.characters,
              inputFormatters: [LengthLimitingTextInputFormatter(RiderSafety.maxPlate)],
              error: _plateBad ? tr('Enter your bike’s number plate, e.g. LEB-1234') : null),
          FormTextField(
              controller: _hours,
              label: tr('Working hours'),
              helper: tr('e.g. 11:00 AM – 11:00 PM, every day'),
              error: _err(RiderField.hours, tr('Enter your working hours'))),
          FormTextField(
              controller: _charges,
              label: tr('Delivery charges (Rs., optional)'),
              keyboard: TextInputType.number,
              inputFormatters: digitsOnly,
              error: _err(RiderField.charges, tr('Enter an amount from 0 to 5000, or leave empty'))),

          if (!_admin) ...[
          FormSection(tr('Consent')),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _consent,
            onChanged: (v) => setState(() {
              _consent = v ?? false;
              if (_consent) _errors.remove(RiderField.consent);
            }),
            title: Text(
                tr('I agree that my name, photo, phone and WhatsApp numbers, areas, hours and charges are shown '
                    'publicly in City Food Cart after verification. I can hide or delete my profile at any time.'),
                style: const TextStyle(fontSize: 14)),
          ),
          if (_errors.contains(RiderField.consent)) FieldError(tr('Please agree to show your details publicly')),
          ],

          const SizedBox(height: 24),
          FilledButton(
            style: gradientButtonStyle(AppGradients.rider, minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : () => _submit(),
            child: _busy
                ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 12),
                    Text(_admin ? tr('Saving…') : tr('Submitting…')),
                  ])
                : Text(_self ? tr('Save changes') : (_admin ? tr('Save rider') : tr('Submit for verification'))),
          ),
        ]),
      ),
    );
  }
}
