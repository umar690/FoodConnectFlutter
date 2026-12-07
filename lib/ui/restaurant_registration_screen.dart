import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/places_repository.dart';
import '../repositories/registration_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import '../utils/opening_hours.dart';
import '../utils/validators.dart';
import 'form_widgets.dart';
import 'menu_item_dialog.dart';
import 'theme.dart';

/// Restaurant registration. The restaurant is saved as "pending" with the owner's own
/// (optional) menu, and appears in the app only after an administrator approves it.
class RestaurantRegistrationScreen extends StatefulWidget {
  const RestaurantRegistrationScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const RestaurantRegistrationScreen()));

  @override
  State<RestaurantRegistrationScreen> createState() => _RestaurantRegistrationScreenState();
}

class _RestaurantRegistrationScreenState extends State<RestaurantRegistrationScreen> {
  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _description = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _area = TextEditingController();
  final _address = TextEditingController();
  final _location = TextEditingController();
  final _opening = TextEditingController();
  final _closing = TextEditingController();
  final _charges = TextEditingController();

  /// Stored "HH:mm" values behind the 12-hour text in [_opening] and [_closing].
  String? _openingValue, _closingValue;
  String? _category;
  City? _city = SelectedCity.instance.city;
  bool _whatsappSame = true;
  String? _delivery; // 'yes', 'no' or null
  PickedPhoto? _logo, _cover;
  final List<MenuItem> _menu = [];
  Set<RestaurantField> _errors = {};
  bool _busy = false, _locating = false;

  late final List<City> _cities = CityRepository.instance.activeCities;
  late final List<String> _categories = [
    for (final c in CategoryRepository.instance.activeCategories) c.categoryName,
  ];

  @override
  void dispose() {
    for (final c in [_name, _owner, _description, _phone, _whatsapp, _area, _address, _location, _opening, _closing, _charges]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _err(RestaurantField f, String message) => _errors.contains(f) ? message : null;

  Future<void> _pickTime(bool opening) async {
    final value = await pickTime(context,
        title: opening ? 'Opens at' : 'Closes at',
        current: opening ? _openingValue : _closingValue,
        defaultHour: opening ? 11 : 23);
    if (value == null) return;
    setState(() {
      if (opening) {
        _openingValue = value;
        _opening.text = OpeningHours.to12Hour(value);
        _errors.remove(RestaurantField.opening);
      } else {
        _closingValue = value;
        _closing.text = OpeningHours.to12Hour(value);
        _errors.remove(RestaurantField.closing);
      }
    });
  }

  Future<void> _useMyLocation() async {
    setState(() => _locating = true);
    final text = await currentLocationText(context);
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (text != null) {
        _location.text = text;
        _errors.remove(RestaurantField.location);
      }
    });
  }

  Future<void> _editDish([int? index]) async {
    final item = await showMenuItemDialog(context,
        existing: index == null ? null : _menu[index],
        sections: _menu.map((m) => m.category ?? '').where((s) => s.isNotEmpty));
    if (item == null) return;
    setState(() {
      if (index == null) {
        _menu.add(item);
      } else {
        _menu[index] = item;
      }
    });
  }

  Future<void> _submit({bool withoutPhotos = false}) async {
    FocusScope.of(context).unfocus();
    final whatsappText = _whatsappSame ? _phone.text.trim() : _whatsapp.text.trim();
    final errors = RestaurantValidator.validate(
      name: _name.text,
      owner: _owner.text,
      cityId: _city?.cityId,
      area: _area.text,
      address: _address.text,
      category: _category,
      phone: _phone.text,
      whatsapp: whatsappText,
      opening: _openingValue,
      closing: _closingValue,
      description: _description.text,
      locationText: _location.text,
      delivery: _delivery,
      chargesText: _charges.text,
    );
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text(fixFieldsMessage)));
      return;
    }

    final coords = LocationParser.parse(_location.text)!;
    final delivers = _delivery == 'yes';
    final r = Restaurant(
      restaurantName: _name.text.trim(),
      ownerName: _owner.text.trim(),
      cityId: _city!.cityId,
      cityName: _city!.cityName,
      area: _area.text.trim(),
      address: _address.text.trim(),
      category: _category,
      description: _description.text.trim(),
      phoneNumber: _phone.text.trim(),
      whatsappNumber: whatsappText,
      openingTime: _openingValue,
      closingTime: _closingValue,
      deliveryAvailable: delivers,
      deliveryCharges:
          delivers ? RestaurantValidator.parseAmount(_charges.text, RestaurantValidator.maxDeliveryCharges) : null,
      latitude: coords[0],
      longitude: coords[1],
    );

    setState(() => _busy = true);
    try {
      await RegistrationRepository.instance.registerRestaurant(
        r,
        [for (final m in _menu) MenuItem(
            itemName: m.itemName, category: m.category, price: m.price,
            description: m.description, isAvailable: m.isAvailable)],
        logo: withoutPhotos ? null : _logo?.file,
        cover: withoutPhotos ? null : _cover?.file,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitted(context,
          title: 'Registration submitted',
          body: 'Thank you! FoodConnect Pakistan will review your restaurant. It appears in the app once '
              'approved. You can check the status in More → My Restaurant Registration.');
    } on PhotoUploadException {
      if (!mounted) return;
      setState(() => _busy = false);
      if (await askSubmitWithoutPhotos(context)) _submit(withoutPhotos: true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = <String>{for (final m in _menu) m.category ?? 'Menu'};
    return Scaffold(
      appBar: AppBar(title: const Text('Register Your Restaurant')),
      body: AbsorbPointer(
        absorbing: _busy,
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(14)),
            child: const Text(
                'FoodConnect Pakistan checks every restaurant before it appears in the app. Customers will call '
                'or WhatsApp you directly to order — the app does not take orders or payments.'),
          ),

          const FormSection('Photos (optional)'),
          Row(children: [
            _photoBox(
              label: 'Logo',
              photo: _logo,
              round: true,
              onTap: () async {
                final p = await pickPhoto(context, maxSide: 512);
                if (p != null) setState(() => _logo = p);
              },
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _photoBox(
                label: 'Cover photo',
                photo: _cover,
                onTap: () async {
                  final p = await pickPhoto(context, maxSide: 1280);
                  if (p != null) setState(() => _cover = p);
                },
              ),
            ),
          ]),

          const FormSection('Restaurant details'),
          FormTextField(
              controller: _name,
              label: 'Restaurant name',
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.name, 'Enter the restaurant name')),
          FormTextField(
              controller: _owner,
              label: 'Owner name',
              keyboard: TextInputType.name,
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.owner, 'Enter the owner’s name')),
          FormDropdown(
              label: 'Food category',
              items: _categories,
              value: _category,
              onChanged: (v) => setState(() => _category = v),
              error: _err(RestaurantField.category, 'Choose a category')),
          FormTextField(
              controller: _description,
              label: 'Describe your restaurant',
              maxLines: 5,
              capitalization: TextCapitalization.sentences,
              error: _err(RestaurantField.description, 'Write at least a short description (10+ characters)')),

          const FormSection('Contact'),
          FormTextField(
              controller: _phone,
              label: 'Contact number',
              keyboard: TextInputType.phone,
              error: _err(RestaurantField.phone, phoneError)),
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
                error: _err(RestaurantField.whatsapp, phoneError)),

          const FormSection('Location'),
          FormDropdown(
              label: 'City',
              items: [for (final c in _cities) c.cityName],
              value: _city?.cityName,
              onChanged: (v) => setState(() => _city = _cities.where((c) => c.cityName == v).firstOrNull),
              error: _err(RestaurantField.city, 'Choose your city')),
          FormTextField(
              controller: _area,
              label: 'Area',
              helper: 'e.g. Model Town, Main Bazaar',
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.area, 'Enter the area')),
          FormTextField(
              controller: _address,
              label: 'Complete address',
              keyboard: TextInputType.streetAddress,
              maxLines: 3,
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.address, 'Enter the complete address')),
          FormTextField(
              controller: _location,
              label: 'Google Maps location',
              keyboard: TextInputType.url,
              helper: 'Paste a Google Maps link that shows the coordinates, or type them (e.g. 29.6890, 72.5525)',
              error: _err(RestaurantField.location,
                  'Paste a Google Maps link with coordinates, type the coordinates, or use your current location')),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _locating ? null : _useMyLocation,
              icon: _locating
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location),
              label: Text(_locating ? 'Finding your location…' : 'Use my current location'),
            ),
          ),

          const FormSection('Opening hours'),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: FormTextField(
                  controller: _opening,
                  label: 'Opens at',
                  readOnly: true,
                  onTap: () => _pickTime(true),
                  suffixIcon: const Icon(Icons.schedule),
                  error: _err(RestaurantField.opening, 'Choose a time')),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FormTextField(
                  controller: _closing,
                  label: 'Closes at',
                  readOnly: true,
                  onTap: () => _pickTime(false),
                  suffixIcon: const Icon(Icons.schedule),
                  error: _err(RestaurantField.closing, 'Choose a time')),
            ),
          ]),

          const FormSection('Delivery'),
          Wrap(spacing: 8, children: [
            ChoiceChip(
              label: const Text('We deliver'),
              selected: _delivery == 'yes',
              onSelected: (_) => setState(() {
                _delivery = 'yes';
                _errors.remove(RestaurantField.delivery);
              }),
            ),
            ChoiceChip(
              label: const Text('No delivery'),
              selected: _delivery == 'no',
              onSelected: (_) => setState(() {
                _delivery = 'no';
                _errors.remove(RestaurantField.delivery);
              }),
            ),
          ]),
          if (_errors.contains(RestaurantField.delivery)) const FieldError('Choose whether you deliver'),
          if (_delivery == 'yes')
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FormTextField(
                  controller: _charges,
                  label: 'Delivery charges (Rs., optional)',
                  keyboard: TextInputType.number,
                  inputFormatters: digitsOnly,
                  error: _err(RestaurantField.charges, 'Enter an amount from 0 to 5000, or leave empty')),
            ),

          const FormSection('Your menu (optional)',
              subtitle: 'Add your dishes with prices. You can also send your menu later.'),
          for (final section in sections) ...[
            if (sections.length > 1 || section != 'Menu')
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: Text(section,
                    style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryDark)),
              ),
            for (var i = 0; i < _menu.length; i++)
              if ((_menu[i].category ?? 'Menu') == section) _dishRow(i),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
                onPressed: () => _editDish(), icon: const Icon(Icons.add), label: const Text('Add dish')),
          ),

          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : () => _submit(),
            child: _busy
                ? const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    SizedBox(width: 12),
                    Text('Submitting…'),
                  ])
                : const Text('Submit for approval'),
          ),
        ]),
      ),
    );
  }

  Widget _dishRow(int i) {
    final m = _menu[i];
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        title: Text(m.itemName ?? ''),
        subtitle: Text([
          Formatters.pkr(m.price),
          if (!m.isAvailable) 'Not available',
          if ((m.description ?? '').isNotEmpty) m.description!,
        ].join(' · ')),
        onTap: () => _editDish(i),
        trailing: IconButton(
          tooltip: 'Remove ${m.itemName}',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => setState(() => _menu.removeAt(i)),
        ),
      ),
    );
  }

  Widget _photoBox({required String label, required PickedPhoto? photo, required VoidCallback onTap, bool round = false}) {
    final radius = BorderRadius.circular(round ? 60 : 14);
    return InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        width: round ? 110 : null,
        height: 110,
        decoration: BoxDecoration(
          color: AppColors.primaryContainer,
          borderRadius: radius,
          image: photo == null ? null : DecorationImage(image: MemoryImage(photo.bytes), fit: BoxFit.cover),
        ),
        child: photo != null
            ? null
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                const Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                const SizedBox(height: 6),
                Text(label, style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
              ]),
      ),
    );
  }
}
