import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/validators.dart';
import 'form_widgets.dart' show PickedPhoto, pickPhoto;
import 'theme.dart' show AppColors, OneLineText;

/// Add or edit one dish. Returns a new [MenuItem] (the original is untouched), or null on Cancel.
/// [sections] are the menu sections already used, offered as suggestions.
Future<MenuItem?> showMenuItemDialog(BuildContext context,
    {MenuItem? existing, Iterable<String> sections = const []}) async {
  final edit = await showMenuItemEditor(context, existing: existing, sections: sections);
  return edit?.item;
}

/// What the dish editor returns: the dish and, when [allowPhoto], a newly picked photo to upload
/// (a removed photo is already cleared from [item]).
class MenuItemEdit {
  MenuItemEdit(this.item, this.photo);
  final MenuItem item;
  final PickedPhoto? photo;
}

/// The dish editor; with [allowPhoto] it also offers a dish photo (menu editor).
Future<MenuItemEdit?> showMenuItemEditor(BuildContext context,
    {MenuItem? existing, Iterable<String> sections = const [], bool allowPhoto = false}) {
  return showDialog<MenuItemEdit>(
    context: context,
    builder: (_) =>
        _MenuItemDialog(existing: existing, sections: sections.toSet().toList()..sort(), allowPhoto: allowPhoto),
  );
}

class _MenuItemDialog extends StatefulWidget {
  const _MenuItemDialog({this.existing, required this.sections, this.allowPhoto = false});
  final MenuItem? existing;
  final List<String> sections;
  final bool allowPhoto;

  @override
  State<_MenuItemDialog> createState() => _MenuItemDialogState();
}

/// One size or extra being typed.
class _OptionRow {
  _OptionRow([DishOption? o])
    : name = TextEditingController(text: o?.name),
      price = TextEditingController(text: o == null ? '' : _MenuItemDialogState._plain(o.price));

  final TextEditingController name;
  final TextEditingController price;

  void dispose() {
    name.dispose();
    price.dispose();
  }
}

class _MenuItemDialogState extends State<_MenuItemDialog> {
  late final _name = TextEditingController(text: widget.existing?.itemName);
  late final _section = TextEditingController(text: widget.existing?.category);
  late final _price = TextEditingController(text: _plain(widget.existing?.price));
  late final _oldPrice = TextEditingController(text: _plain(widget.existing?.oldPrice));
  bool _oldPriceWrong = false;
  late final _description = TextEditingController(text: widget.existing?.description);
  late bool _available = widget.existing?.isAvailable ?? true;
  late final _sizes = [for (final s in widget.existing?.sizes ?? const <DishOption>[]) _OptionRow(s)];
  late final _extras = [for (final e in widget.existing?.extras ?? const <DishOption>[]) _OptionRow(e)];
  OptionProblem? _sizesProblem, _extrasProblem;
  Set<ItemField> _errors = {};

  static String _plain(double? v) {
    if (v == null || v == 0) return '';
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  }

  @override
  void dispose() {
    for (final c in [_name, _section, _price, _oldPrice, _description]) {
      c.dispose();
    }
    for (final o in [..._sizes, ..._extras]) {
      o.dispose();
    }
    super.dispose();
  }

  void _save() {
    final (sizes, sizesProblem) = RestaurantValidator.options([
      for (final s in _sizes) (s.name.text, s.price.text),
    ], sizes: true);
    final (extras, extrasProblem) = RestaurantValidator.options([
      for (final e in _extras) (e.name.text, e.price.text),
    ], sizes: false);
    // With sizes, the dish's own price is the lowest of them.
    final price = sizes.isEmpty
        ? _price.text
        : _plain(sizes.map((s) => s.price).reduce((a, b) => a < b ? a : b));
    final errors = RestaurantValidator.validateItem(_name.text, _section.text, price);
    if (sizesProblem != null) errors.remove(ItemField.price);
    // Only a higher price before makes it a deal. Sizes have their own prices.
    final now = RestaurantValidator.parseAmount(price, RestaurantValidator.maxItemPrice);
    final before = RestaurantValidator.parseAmount(_oldPrice.text, RestaurantValidator.maxItemPrice);
    final oldWrong =
        sizes.isEmpty && _oldPrice.text.trim().isNotEmpty && (before == null || (now != null && before <= now));
    if (errors.isNotEmpty || sizesProblem != null || extrasProblem != null || oldWrong) {
      setState(() {
        _errors = errors;
        _sizesProblem = sizesProblem;
        _extrasProblem = extrasProblem;
        _oldPriceWrong = oldWrong;
      });

      return;
    }
    final old = widget.existing;
    final description = _description.text.trim();
    Navigator.pop(
      context,
      MenuItemEdit(
        MenuItem(
          itemId: old?.itemId ?? '',
          restaurantId: old?.restaurantId,
          imageUrl: _imageUrl,
          itemName: _name.text.trim(),
          category: _section.text.trim(),
          price: RestaurantValidator.parseAmount(price, RestaurantValidator.maxItemPrice)!,
          sizes: sizes,
          extras: extras,
          oldPrice: sizes.isEmpty ? before : null,
          description: description.isEmpty ? null : description,
          isAvailable: _available,
        ),
        _photo,
      ),
    );
  }

  late String? _imageUrl = widget.existing?.imageUrl;
  PickedPhoto? _photo;

  Future<void> _pickPhoto() async {
    final p = await pickPhoto(context, maxSide: 800);
    if (p != null && mounted) setState(() => _photo = p);
  }

  Widget _photoRow() {
    final has = _photo != null || (_imageUrl ?? '').isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(children: [
        if (has)
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 56,
              height: 56,
              child: _photo != null
                  ? Image.memory(_photo!.bytes, fit: BoxFit.cover)
                  : Image.network(_imageUrl!,
                      fit: BoxFit.cover, errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined)),
            ),
          ),
        TextButton.icon(
          onPressed: _pickPhoto,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: OneLineText(has ? tr('Change photo') : tr('Add photo')),
        ),
        if (has)
          TextButton(
            onPressed: () => setState(() {
              _photo = null;
              _imageUrl = null;
            }),
            child: OneLineText(tr('Remove')),
          ),
      ]),
    );
  }

  /// Sizes or extras: a name and a price per line, with a button for one more.
  Widget _options(
    List<_OptionRow> rows, {
    required String title,
    required String help,
    required String add,
    required String example,
    required int max,
    required OptionProblem? problem,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SizedBox(height: 16),
      Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      Text(help, style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
      for (final row in rows)
        Padding(
          key: ObjectKey(row),
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: row.name,
                  maxLength: DishOption.maxName,
                  textCapitalization: TextCapitalization.sentences,
                  // A comma separates the choices in an order.
                  inputFormatters: [FilteringTextInputFormatter.deny(RegExp('[,\n]'))],
                  decoration: InputDecoration(
                    labelText: tr('Name'),
                    hintText: example,
                    counterText: '',
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 84,
                child: TextField(
                  controller: row.price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                  decoration: const InputDecoration(labelText: 'Rs.', isDense: true, border: OutlineInputBorder()),
                ),
              ),
              IconButton(
                tooltip: tr('Remove'),
                visualDensity: VisualDensity.compact,
                onPressed: () {
                  setState(() => rows.remove(row));
                  WidgetsBinding.instance.addPostFrameCallback((_) => row.dispose());
                },
                icon: const Icon(Icons.close, size: 20),
              ),
            ],
          ),
        ),
      if (problem != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            problem == OptionProblem.repeated
                ? tr('Two lines have the same name')
                : tr('Type a name and a price on every line'),
            style: TextStyle(fontSize: 12.5, color: Theme.of(context).colorScheme.error),
          ),
        ),
      if (rows.length < max)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() => rows.add(_OptionRow())),
            icon: const Icon(Icons.add, size: 20),
            label: OneLineText(add),
          ),
        ),
    ],
  );

  InputDecoration _decoration(String label, {String? error, String? helper}) =>
      InputDecoration(labelText: label, errorText: error, helperText: helper, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) {
    final suggestions = widget.sections
        .where((s) => s.toLowerCase().contains(_section.text.trim().toLowerCase()) && s != _section.text.trim())
        .take(6)
        .toList();
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: Text(widget.existing == null ? tr('Add dish') : tr('Edit dish')),
      // The dialog moves above the keyboard; the fields scroll inside it.
      content: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _name,
            autofocus: widget.existing == null,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration(tr('Dish name'), error: _errors.contains(ItemField.name) ? tr('Enter the dish name') : null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _section,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: _decoration(tr('Menu section'),
                helper: tr('e.g. Burgers, Pizza, BBQ, Drinks'),
                error: _errors.contains(ItemField.section) ? tr('Enter a menu section') : null),
          ),
          if (suggestions.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Wrap(spacing: 6, children: [
                for (final s in suggestions)
                  ActionChip(
                    label: Text(s),
                    onPressed: () => setState(() => _section.text = s),
                  ),
              ]),
            ),
          if (_sizes.isEmpty) const SizedBox(height: 12),
          if (_sizes.isEmpty) TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: _decoration(tr('Price (Rs.)'),
                error: _errors.contains(ItemField.price) ? tr('Enter a price in rupees') : null),
          ),
          if (_sizes.isEmpty) const SizedBox(height: 12),
          if (_sizes.isEmpty) TextField(
            controller: _oldPrice,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: _decoration(tr('Price before (Rs., optional)'),
                helper: tr('On offer? The higher old price shows crossed out.'),
                error: _oldPriceWrong ? tr('This must be more than the price now') : null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            minLines: 1,
            maxLines: 3,
            decoration: _decoration(tr('Description (optional)')),
          ),
          _options(
            _sizes,
            title: tr('Sizes (optional)'),
            help: tr('The customer picks one. Each size has its own price.'),
            add: tr('Add a size'),
            example: tr('e.g. Large'),
            max: DishOption.maxSizes,
            problem: _sizesProblem,
          ),
          _options(
            _extras,
            title: tr('Extras (optional)'),
            help: tr('The customer can add any of these. The price is added to the dish.'),
            add: tr('Add an extra'),
            example: tr('e.g. Extra cheese'),
            max: DishOption.maxExtras,
            problem: _extrasProblem,
          ),
          if (widget.allowPhoto) _photoRow(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Available')),
            value: _available,
            onChanged: (v) => setState(() => _available = v),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: OneLineText(tr('Cancel'))),
        FilledButton(onPressed: _save, child: OneLineText(tr('Save'))),
      ],
    );
  }
}
