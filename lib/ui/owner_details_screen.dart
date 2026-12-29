import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/owner_repository.dart';
import '../repositories/places_repository.dart';
import '../utils/delivery_fees.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'form_widgets.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// Restaurant owner: edit their own restaurant's details and photos. Only the fields the
/// Firestore rules allow an owner to change are saved (see [OwnerAccess.ownerFields]); the
/// approval and featured status stay with the administrator.
class OwnerDetailsScreen extends StatefulWidget {
  const OwnerDetailsScreen({super.key, required this.restaurantId});

  final String restaurantId;

  /// True when something was saved.
  static Future<bool?> open(BuildContext context, String restaurantId) => Navigator.push<bool>(
      context, MaterialPageRoute(builder: (_) => OwnerDetailsScreen(restaurantId: restaurantId)));

  @override
  State<OwnerDetailsScreen> createState() => _OwnerDetailsScreenState();
}

class _OwnerDetailsScreenState extends State<OwnerDetailsScreen> {
  final _repo = OwnerRepository.instance;
  Restaurant? _r;
  Object? _error;
  bool _busy = false;
  Set<RestaurantField> _errors = {};

  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _area = TextEditingController();
  final _address = TextEditingController();
  final _description = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _charges = TextEditingController();
  final _minimum = TextEditingController();
  final _location = TextEditingController();

  /// Charges by distance: (up to km, Rs.) per line; none for one charge everywhere.
  final _tiers = <(TextEditingController, TextEditingController)>[];
  String? _tiersError;
  City? _city;
  String? _category;
  String? _opening, _closing;

  /// 'yes', 'no' or null (not said).
  String? _delivery;
  PickedPhoto? _logo, _cover;
  String? _logoUrl, _coverUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [_name, _owner, _area, _address, _description, _phone, _whatsapp, _charges, _minimum, _location]) {
      c.dispose();
    }
    for (final (km, fee) in _tiers) {
      km.dispose();
      fee.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final r = await _repo.restaurant(widget.restaurantId);
      if (!mounted) return;
      if (r == null) throw StateError(tr('This restaurant no longer exists.'));
      setState(() {
        _r = r;
        _error = null;
        _name.text = r.restaurantName ?? '';
        _owner.text = r.ownerName ?? '';
        _area.text = r.area ?? '';
        _address.text = r.address ?? '';
        _description.text = r.description ?? '';
        _phone.text = r.phoneNumber ?? '';
        _whatsapp.text = r.whatsappNumber ?? '';
        final c = r.deliveryCharges;
        _charges.text = c == null || c == 0 ? '' : c.toStringAsFixed(c == c.roundToDouble() ? 0 : 2);
        _minimum.text = r.minOrderAmount?.toStringAsFixed(0) ?? '';
        for (final t in r.deliveryTiers) {
          _addTier(DeliveryFees.plain(t.km), DeliveryFees.plain(t.fee));
        }
        _location.text = r.hasLocation ? LocationParser.format(r.latitude, r.longitude) : '';
        _city = CityRepository.instance.findById(r.cityId);
        _category = r.category;
        _opening = r.openingTime;
        _closing = r.closingTime;
        _delivery = r.deliveryAvailable == null ? null : (r.deliveryAvailable! ? 'yes' : 'no');
        _logoUrl = r.logoUrl;
        _coverUrl = r.coverImageUrl;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  void _addTier([String km = '', String fee = '']) =>
      _tiers.add((TextEditingController(text: km), TextEditingController(text: fee)));

  /// One charge for every place, or a short table: "up to 3 km → Rs. 50".
  Widget _chargesForm() {
    final byDistance = _tiers.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text(tr('One charge')),
              selected: !byDistance,
              onSelected: (_) => setState(() {
                _tiers.clear();
                _tiersError = null;
              }),
            ),
            ChoiceChip(
              label: Text(tr('By distance')),
              selected: byDistance,
              onSelected: (_) => setState(() {
                if (_tiers.isNotEmpty) return;
                _addTier('3');
                _addTier('6');
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (!byDistance)
          FormTextField(
            controller: _charges,
            label: tr('Delivery charges (Rs., optional)'),
            keyboard: TextInputType.number,
            inputFormatters: digitsOnly,
            error: _errors.contains(RestaurantField.charges) ? tr('Enter an amount up to Rs. 5000') : null,
          )
        else ...[
          for (final row in _tiers)
            Row(
              key: ObjectKey(row.$1),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FormTextField(
                    controller: row.$1,
                    label: tr('Up to (km)'),
                    keyboard: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FormTextField(
                    controller: row.$2,
                    label: tr('Charge (Rs.)'),
                    keyboard: TextInputType.number,
                    inputFormatters: digitsOnly,
                  ),
                ),
                IconButton(
                  tooltip: tr('Remove'),
                  onPressed: () => setState(() => _tiers.remove(row)),
                  icon: const Icon(Icons.close, size: 20),
                ),
              ],
            ),
          if (_tiersError != null) FieldError(_tiersError!),
          if (_tiers.length < DeliveryTier.max)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => setState(_addTier),
                icon: const Icon(Icons.add, size: 20),
                label: OneLineText(tr('Add a distance')),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              tr(
                'Measured in a straight line from your map location to the place the customer shares. Customers '
                'further than the last distance can only choose pick-up.',
              ),
              style: TextStyle(fontSize: 13, height: 1.35, color: AppColors.textSecondary),
            ),
          ),
        ],
      ],
    );
  }

  /// What is wrong with the table, or null.
  String? _tiersProblem() {
    if (_delivery != 'yes' || _tiers.isEmpty) return null;
    final typed = DeliveryFees.parse([for (final (km, fee) in _tiers) (km.text, fee.text)]);
    if (typed == null || typed.isEmpty) return tr('Type a distance (0.5 to 50 km) and a charge (up to Rs. 5000) on every line');
    if (LocationParser.parse(_location.text) == null) return tr('Add your map location above first, so the distance can be measured');
    return null;
  }

  String? _orNull(String s) => s.trim().isEmpty ? null : s.trim();

  Future<void> _save() async {
    final r = _r;
    if (r == null) return;
    FocusScope.of(context).unfocus();
    final errors = RestaurantValidator.validateAdmin(
      name: _name.text,
      owner: _owner.text,
      cityId: _city?.cityId ?? r.cityId,
      area: _area.text,
      address: _address.text,
      category: _category,
      phone: _phone.text,
      whatsapp: _whatsapp.text,
      opening: _opening,
      closing: _closing,
      description: _description.text,
      locationText: _location.text,
      delivery: _delivery,
      chargesText: _charges.text,
      minimumText: _minimum.text,
    );
    final byDistance = _delivery == 'yes' && _tiers.isNotEmpty;
    if (byDistance) errors.remove(RestaurantField.charges);
    final tiersError = _tiersProblem();
    setState(() {
      _errors = errors;
      _tiersError = tiersError;
    });
    if (errors.isNotEmpty || tiersError != null) {
      toast(context, tr(fixFieldsMessage));
      return;
    }
    setState(() => _busy = true);
    try {
      // New photos first (Firebase Storage, in this login's own folder).
      var logoUrl = _logoUrl, coverUrl = _coverUrl;
      try {
        if (_logo != null) logoUrl = await _repo.uploadRestaurantPhoto(_logo!.file, r.restaurantId, 'logo');
        if (_cover != null) coverUrl = await _repo.uploadRestaurantPhoto(_cover!.file, r.restaurantId, 'cover');
      } catch (e) {
        if (!mounted) return;
        setState(() => _busy = false);
        if (!await askSubmitWithoutPhotos(context) || !mounted) return;
        setState(() => _busy = true);
        logoUrl = _logo == null ? _logoUrl : r.logoUrl;
        coverUrl = _cover == null ? _coverUrl : r.coverImageUrl;
      }
      final hadMinimum = r.minOrderAmount != null, hadTiers = r.deliveryTiers.isNotEmpty;
      final coords = LocationParser.parse(_location.text);
      final delivers = _delivery == 'yes';
      final city = _city;
      r
        ..restaurantName = _name.text.trim()
        ..ownerName = _orNull(_owner.text)
        ..area = _area.text.trim()
        ..address = _address.text.trim()
        ..category = _category
        ..description = _orNull(_description.text)
        ..phoneNumber = _orNull(_phone.text)
        ..whatsappNumber = _orNull(_whatsapp.text)
        ..openingTime = _opening
        ..closingTime = _closing
        ..deliveryAvailable = _delivery == null ? null : delivers
        ..deliveryCharges =
            // By distance: older versions of the app then say "ask the restaurant".
            delivers && !byDistance
            ? RestaurantValidator.parseAmount(_charges.text, RestaurantValidator.maxDeliveryCharges)
            : null
        ..deliveryTiers = byDistance
            ? DeliveryFees.parse([for (final (km, fee) in _tiers) (km.text, fee.text)]) ?? const []
            : const []
        ..minOrderAmount = delivers ? RestaurantValidator.parseMinimum(_minimum.text) : null
        ..logoUrl = logoUrl
        ..coverImageUrl = coverUrl
        ..latitude = coords?[0] ?? r.latitude
        ..longitude = coords?[1] ?? r.longitude;
      if (city != null) {
        r
          ..cityId = city.cityId
          ..cityName = city.cityName;
      }
      await _repo.saveRestaurant(r, clearMinimum: hadMinimum, clearTiers: hadTiers);
      if (!mounted) return;
      toast(context, tr('Saved. Changes appear in the app right away.'));
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      await showSubmitError(context, e);
    }
  }

  Widget _photo(String label, PickedPhoto? picked, String? url, ValueChanged<PickedPhoto?> onPicked) {
    final has = picked != null || notBlank(url);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        Container(
          width: 64,
          height: 64,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(color: AppColors.surfaceVariant, borderRadius: BorderRadius.circular(10)),
          child: picked != null
              ? Image.memory(picked.bytes, fit: BoxFit.cover)
              : notBlank(url)
                  ? Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.image_outlined))
                  : const Icon(Icons.image_outlined),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600))),
        TextButton(
          onPressed: _busy
              ? null
              : () async {
                  final p = await pickPhoto(context, maxSide: 1280);
                  if (p != null && mounted) onPicked(p);
                },
          child: OneLineText(has ? tr('Change') : tr('Add')),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = _r;
    Widget body;
    if (_error != null && r == null) {
      body = StateMessage.error(_error!, () {
        setState(() => _error = null);
        _load();
      });
    } else if (r == null) {
      body = const Skeleton(SkeletonKind.form);
    } else {
      String? err(RestaurantField f, String text) => _errors.contains(f) ? text : null;
      final cities = CityRepository.instance.activeCities;
      final categories = [for (final c in CategoryRepository.instance.activeCategories) c.categoryName];
      if (_category != null && !categories.contains(_category)) categories.insert(0, _category!);
      body = ListView(padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 32), children: [
        Text(tr('Changes appear in the app as soon as you save.'), style: TextStyle(color: AppColors.textSecondary)),
        FormSection(tr('Your restaurant')),
        FormTextField(
            controller: _name,
            label: tr('Restaurant name'),
            capitalization: TextCapitalization.words,
            error: err(RestaurantField.name, tr('Enter the restaurant name'))),
        FormTextField(
            controller: _owner,
            label: tr('Owner name (optional)'),
            capitalization: TextCapitalization.words,
            error: err(RestaurantField.owner, tr('Enter at least 3 letters'))),
        FormDropdown(
          label: tr('City'),
          items: [for (final c in cities) c.cityName],
          value: _city?.cityName,
          onChanged: (v) => setState(() => _city = cities.where((c) => c.cityName == v).firstOrNull),
          error: err(RestaurantField.city, tr('Choose a city')),
        ),
        FormTextField(
            controller: _area,
            label: tr('Area'),
            capitalization: TextCapitalization.words,
            error: err(RestaurantField.area, tr('Enter the area'))),
        FormTextField(
            controller: _address,
            label: tr('Address'),
            capitalization: TextCapitalization.sentences,
            error: err(RestaurantField.address, tr('Enter the full address'))),
        FormTextField(
            controller: _location,
            label: tr('Map location (optional)'),
            helper: tr('Coordinates or a Google Maps link'),
            error: err(RestaurantField.location, tr('Paste coordinates or a Google Maps link'))),
        FormDropdown(
          label: tr('Category'),
          items: categories,
          value: _category,
          onChanged: (v) => setState(() => _category = v),
          error: err(RestaurantField.category, tr('Choose a category')),
        ),
        FormTextField(
            controller: _description,
            label: tr('Description (optional)'),
            maxLines: 4,
            capitalization: TextCapitalization.sentences,
            error: err(RestaurantField.description, tr('Write at least 10 characters'))),
        FormSection(tr('Contact')),
        FormTextField(
            controller: _phone,
            label: tr('Phone number'),
            keyboard: TextInputType.phone,
            error: err(RestaurantField.phone, tr(phoneError))),
        FormTextField(
            controller: _whatsapp,
            label: tr('WhatsApp number'),
            keyboard: TextInputType.phone,
            error: err(RestaurantField.whatsapp, tr(phoneError))),
        FormSection(tr('Hours and delivery')),
        Row(children: [
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                final t = await pickTime(context, title: tr('Opening time'), current: _opening, defaultHour: 11);
                if (t != null) setState(() => _opening = t);
              },
              child: OneLineText(trf('Opens: {time}', {'time': _opening ?? '–'})),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: OutlinedButton(
              onPressed: () async {
                final t = await pickTime(context, title: tr('Closing time'), current: _closing, defaultHour: 23);
                if (t != null) setState(() => _closing = t);
              },
              child: OneLineText(trf('Closes: {time}', {'time': _closing ?? '–'})),
            ),
          ),
        ]),
        if (_errors.contains(RestaurantField.opening) || _errors.contains(RestaurantField.closing))
          FieldError(tr('Choose both opening and closing times')),
        const SizedBox(height: 12),
        Wrap(spacing: 8, children: [
          for (final (value, label) in [('yes', tr('We deliver')), ('no', tr('No delivery'))])
            ChoiceChip(
              label: Text(label),
              selected: _delivery == value,
              onSelected: (on) => setState(() => _delivery = on ? value : null),
            ),
        ]),
        if (_delivery == 'yes') ...[
          const SizedBox(height: 12),
          _chargesForm(),
          FormTextField(
              controller: _minimum,
              label: tr('Minimum order for delivery (Rs., optional)'),
              helper: tr('Pick-up orders can be any amount'),
              keyboard: TextInputType.number,
              inputFormatters: digitsOnly,
              error: err(RestaurantField.minimum, tr('Enter an amount up to Rs. 20,000'))),
        ],
        FormSection(tr('Photos')),
        _photo(tr('Logo'), _logo, _logoUrl, (p) => setState(() => _logo = p)),
        _photo(tr('Cover photo'), _cover, _coverUrl, (p) => setState(() => _cover = p)),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: OneLineText(_busy ? tr('Saving…') : tr('Save changes')),
        ),
      ]);
    }
    return Scaffold(appBar: GradientAppBar(title: Text(tr('Edit info'))), body: body);
  }
}
