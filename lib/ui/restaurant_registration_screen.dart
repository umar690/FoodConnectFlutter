import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/places_repository.dart';
import '../repositories/registration_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import '../utils/opening_hours.dart';
import '../utils/validators.dart';
import 'form_widgets.dart';
import 'menu_item_dialog.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant registration. The restaurant is saved as "pending" with the owner's own
/// (optional) menu, and appears in the app only after an administrator approves it.
///
/// Administrator mode adds a restaurant (approved immediately) or edits one; photos and the
/// menu are left out there (the menu has its own editor).
class RestaurantRegistrationScreen extends StatefulWidget {
  const RestaurantRegistrationScreen({super.key, this.admin = false, this.restaurantId});

  final bool admin;

  /// The restaurant an administrator edits; null adds a new one.
  final String? restaurantId;

  static Future<void> open(BuildContext context) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const RestaurantRegistrationScreen()));

  /// Administrator: add ([restaurantId] null) or edit a restaurant. True when saved.
  static Future<bool?> openAdmin(BuildContext context, [String? restaurantId]) => Navigator.push<bool>(
      context,
      MaterialPageRoute(
          builder: (_) => RestaurantRegistrationScreen(admin: true, restaurantId: restaurantId)));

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
  final _minimum = TextEditingController();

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

  /// The restaurant being edited (administrator); its other fields are kept when saving.
  Restaurant? _editing;
  bool _loading = false;

  late final List<City> _cities = CityRepository.instance.activeCities;
  late final List<String> _categories = [
    for (final c in CategoryRepository.instance.activeCategories) c.categoryName,
  ];

  bool get _admin => widget.admin;

  @override
  void initState() {
    super.initState();
    final id = widget.restaurantId;
    if (_admin && id != null) _load(id);
  }

  Future<void> _load(String id) async {
    setState(() => _loading = true);
    try {
      final r = await AdminRepository.instance.restaurant(id);
      if (!mounted) return;
      if (r == null) {
        toast(context, tr('This entry no longer exists.'));
        Navigator.pop(context);
        return;
      }
      setState(() {
        _editing = r;
        _fill(r);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      toast(context, trf('Couldn’t load: {error}', {'error': e}));
      Navigator.pop(context);
    }
  }

  void _fill(Restaurant r) {
    _name.text = r.restaurantName ?? '';
    _owner.text = r.ownerName ?? '';
    final category = r.category?.trim();
    if (category != null && category.isNotEmpty) {
      if (!_categories.contains(category)) _categories.add(category);
      _category = category;
    }
    _description.text = r.description ?? '';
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
    _area.text = r.area ?? '';
    _address.text = r.address ?? '';
    if (r.hasLocation) _location.text = LocationParser.format(r.latitude, r.longitude);
    if (OpeningHours.parseMinutes(r.openingTime) >= 0) {
      _openingValue = r.openingTime;
      _opening.text = OpeningHours.to12Hour(r.openingTime!);
    }
    if (OpeningHours.parseMinutes(r.closingTime) >= 0) {
      _closingValue = r.closingTime;
      _closing.text = OpeningHours.to12Hour(r.closingTime!);
    }
    _delivery = r.deliveryAvailable == null ? null : (r.deliveryAvailable! ? 'yes' : 'no');
    if (r.deliveryCharges != null) _charges.text = r.deliveryCharges!.round().toString();
    if (r.minOrderAmount != null) _minimum.text = r.minOrderAmount!.round().toString();
  }

  void _clearHours() => setState(() {
        _openingValue = _closingValue = null;
        _opening.clear();
        _closing.clear();
        _errors
          ..remove(RestaurantField.opening)
          ..remove(RestaurantField.closing);
      });

  static String? _orNull(String text) => text.trim().isEmpty ? null : text.trim();

  Future<void> _saveAsAdmin(Restaurant r) async {
    final e = _editing;
    if (e != null) {
      r
        ..restaurantId = e.restaurantId
        ..approvalStatus = e.approvalStatus
        ..isFeatured = e.isFeatured
        ..ownerUid = e.ownerUid
        ..menuIsSample = e.menuIsSample
        ..createdAt = e.createdAt
        ..logoUrl = e.logoUrl
        ..coverImageUrl = e.coverImageUrl
        ..source = e.source;
    }
    setState(() => _busy = true);
    try {
      await AdminRepository.instance.saveRestaurant(r);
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
    for (final c in [_name, _owner, _description, _phone, _whatsapp, _area, _address, _location, _opening, _closing, _charges, _minimum]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _err(RestaurantField f, String message) => _errors.contains(f) ? message : null;

  Future<void> _pickTime(bool opening) async {
    final value = await pickTime(context,
        title: opening ? tr('Opens at') : tr('Closes at'),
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
    final errors = (_admin ? RestaurantValidator.validateAdmin : RestaurantValidator.validate)(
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
      minimumText: _minimum.text,
    );
    setState(() => _errors = errors);
    if (errors.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr(fixFieldsMessage))));
      return;
    }

    final coords = LocationParser.parse(_location.text);
    final delivers = _delivery == 'yes';
    final r = Restaurant(
      restaurantName: _name.text.trim(),
      ownerName: _orNull(_owner.text),
      cityId: _city!.cityId,
      cityName: _city!.cityName,
      area: _area.text.trim(),
      address: _address.text.trim(),
      category: _category,
      description: _orNull(_description.text),
      phoneNumber: _orNull(_phone.text),
      whatsappNumber: _orNull(whatsappText),
      openingTime: _openingValue,
      closingTime: _closingValue,
      // Unknown (administrator left it unchosen) stays null, so the app says "ask the restaurant".
      deliveryAvailable: _delivery == null ? null : delivers,
      deliveryCharges:
          delivers ? RestaurantValidator.parseAmount(_charges.text, RestaurantValidator.maxDeliveryCharges) : null,
      minOrderAmount: delivers ? RestaurantValidator.parseMinimum(_minimum.text) : null,
      latitude: coords?[0] ?? 0,
      longitude: coords?[1] ?? 0,
    );
    if (_admin) return _saveAsAdmin(r);

    setState(() => _busy = true);
    try {
      await RegistrationRepository.instance.registerRestaurant(
        r,
        [for (final m in _menu) MenuItem(
            itemName: m.itemName, category: m.category, price: m.price,
            description: m.description, isAvailable: m.isAvailable, sizes: m.sizes, extras: m.extras,
            oldPrice: m.oldPrice)],
        logo: withoutPhotos ? null : _logo?.file,
        cover: withoutPhotos ? null : _cover?.file,
      );
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitted(context,
          title: tr('Registration submitted'),
          body: tr('Thank you! City Food Cart will review your restaurant. It appears in the app once '
              'approved. You can check the status in Account → My Restaurant Registration.'));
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
    final title = !_admin
        ? tr('Register Your Restaurant')
        : widget.restaurantId == null
            ? tr('Add restaurant')
            : tr('Edit restaurant');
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
            decoration: BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(14)),
            child: Text(tr(_admin
                ? 'Fill in only what you know for sure. Unknown hours, phone numbers or delivery can stay empty '
                    '— the app then asks customers to contact the restaurant.'
                : 'City Food Cart checks every restaurant before it appears in the app. Customers will call '
                    'or WhatsApp you directly to order — the app does not take orders or payments.')),
          ),

          if (!_admin) ...[
          FormSection(tr('Photos (optional)')),
          Row(children: [
            _photoBox(
              label: tr('Logo'),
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
                label: tr('Cover photo'),
                photo: _cover,
                onTap: () async {
                  final p = await pickPhoto(context, maxSide: 1280);
                  if (p != null) setState(() => _cover = p);
                },
              ),
            ),
          ]),
          ],

          FormSection(tr('Restaurant details')),
          FormTextField(
              controller: _name,
              label: tr('Restaurant name'),
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.name, tr('Enter the restaurant name'))),
          FormTextField(
              controller: _owner,
              label: tr('Owner name'),
              keyboard: TextInputType.name,
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.owner, tr('Enter the owner’s name'))),
          FormDropdown(
              label: tr('Food category'),
              items: _categories,
              value: _category,
              onChanged: (v) => setState(() => _category = v),
              error: _err(RestaurantField.category, tr('Choose a category'))),
          FormTextField(
              controller: _description,
              label: tr('Describe your restaurant'),
              maxLines: 5,
              capitalization: TextCapitalization.sentences,
              error: _err(RestaurantField.description, tr('Write at least a short description (10+ characters)'))),

          FormSection(tr('Contact')),
          FormTextField(
              controller: _phone,
              label: tr('Contact number'),
              keyboard: TextInputType.phone,
              error: _err(RestaurantField.phone, tr(phoneError))),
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
                error: _err(RestaurantField.whatsapp, tr(phoneError))),

          FormSection(tr('Location')),
          FormDropdown(
              label: tr('City'),
              items: [for (final c in _cities) c.cityName],
              value: _city?.cityName,
              onChanged: (v) => setState(() => _city = _cities.where((c) => c.cityName == v).firstOrNull),
              error: _err(RestaurantField.city, tr('Choose your city'))),
          FormTextField(
              controller: _area,
              label: tr('Area'),
              helper: tr('e.g. Model Town, Main Bazaar'),
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.area, tr('Enter the area'))),
          FormTextField(
              controller: _address,
              label: tr('Complete address'),
              keyboard: TextInputType.streetAddress,
              maxLines: 3,
              capitalization: TextCapitalization.words,
              error: _err(RestaurantField.address, tr('Enter the complete address'))),
          FormTextField(
              controller: _location,
              label: tr('Google Maps location'),
              keyboard: TextInputType.url,
              helper: tr('Paste a Google Maps link that shows the coordinates, or type them (e.g. 29.6890, 72.5525)'),
              error: _err(RestaurantField.location,
                  tr('Paste a Google Maps link with coordinates, type the coordinates, or use your current location'))),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: OutlinedButton.icon(
              onPressed: _locating ? null : _useMyLocation,
              icon: _locating
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.my_location),
              label: OneLineText(_locating ? tr('Finding your location…') : tr('Use my location')),
            ),
          ),

          FormSection(tr('Opening hours')),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: FormTextField(
                  controller: _opening,
                  label: tr('Opens at'),
                  readOnly: true,
                  onTap: () => _pickTime(true),
                  suffixIcon: const Icon(Icons.schedule),
                  error: _err(RestaurantField.opening, tr('Choose a time'))),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FormTextField(
                  controller: _closing,
                  label: tr('Closes at'),
                  readOnly: true,
                  onTap: () => _pickTime(false),
                  suffixIcon: const Icon(Icons.schedule),
                  error: _err(RestaurantField.closing, tr('Choose a time'))),
            ),
          ]),
          if (_admin && (_openingValue != null || _closingValue != null))
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: _clearHours, child: OneLineText(tr('Hours not known — clear'))),
            ),

          FormSection(tr('Delivery')),
          Wrap(spacing: 8, children: [
            ChoiceChip(
              label: Text(tr('We deliver')),
              selected: _delivery == 'yes',
              onSelected: (_) => setState(() {
                _delivery = 'yes';
                _errors.remove(RestaurantField.delivery);
              }),
            ),
            ChoiceChip(
              label: Text(tr('No delivery')),
              selected: _delivery == 'no',
              onSelected: (_) => setState(() {
                _delivery = 'no';
                _errors.remove(RestaurantField.delivery);
              }),
            ),
            if (_admin)
              ChoiceChip(
                label: Text(tr('Not known')),
                selected: _delivery == null,
                onSelected: (_) => setState(() => _delivery = null),
              ),
          ]),
          if (_errors.contains(RestaurantField.delivery)) FieldError(tr('Choose whether you deliver')),
          if (_delivery == 'yes') ...[
            const SizedBox(height: 12),
            FormTextField(
                  controller: _charges,
                  label: tr('Delivery charges (Rs., optional)'),
                  keyboard: TextInputType.number,
                  inputFormatters: digitsOnly,
                  error: _err(RestaurantField.charges, tr('Enter an amount from 0 to 5000, or leave empty'))),
            FormTextField(
                controller: _minimum,
                label: tr('Minimum order for delivery (Rs., optional)'),
                helper: tr('Pick-up orders can be any amount'),
                keyboard: TextInputType.number,
                inputFormatters: digitsOnly,
                error: _err(RestaurantField.minimum, tr('Enter an amount up to Rs. 20,000'))),
          ],

          if (!_admin) ...[
          FormSection(tr('Your menu (optional)'),
              subtitle: tr('Add your dishes with prices. You can also send your menu later.')),
          for (final section in sections) ...[
            if (sections.length > 1 || section != 'Menu')
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 2),
                child: Text(section == 'Menu' ? tr('Menu') : section,
                    style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryDark)),
              ),
            for (var i = 0; i < _menu.length; i++)
              if ((_menu[i].category ?? 'Menu') == section) _dishRow(i),
          ],
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
                onPressed: () => _editDish(), icon: const Icon(Icons.add), label: OneLineText(tr('Add dish'))),
          ),
          ],

          const SizedBox(height: 24),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            onPressed: _busy ? null : () => _submit(),
            child: _busy
                ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                    const SizedBox(width: 12),
                    Text(_admin ? tr('Saving…') : tr('Submitting…')),
                  ])
                : Text(_admin ? tr('Save restaurant') : tr('Submit for approval')),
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
          Formatters.dishPrice(m),
          if (!m.isAvailable) tr('Not available'),
          if ((m.description ?? '').isNotEmpty) m.description!,
        ].join(' · ')),
        onTap: () => _editDish(i),
        trailing: IconButton(
          tooltip: trf('Remove {name}', {'name': m.itemName}),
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
                Icon(Icons.add_a_photo_outlined, color: AppColors.primary),
                const SizedBox(height: 6),
                Text(label, style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w600)),
              ]),
      ),
    );
  }
}
