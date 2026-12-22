import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/validators.dart';
import 'form_widgets.dart' show PickedPhoto, pickPhoto;
import 'theme.dart' show OneLineText;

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

class _MenuItemDialogState extends State<_MenuItemDialog> {
  late final _name = TextEditingController(text: widget.existing?.itemName);
  late final _section = TextEditingController(text: widget.existing?.category);
  late final _price = TextEditingController(text: _plain(widget.existing?.price));
  late final _description = TextEditingController(text: widget.existing?.description);
  late bool _available = widget.existing?.isAvailable ?? true;
  Set<ItemField> _errors = {};

  static String _plain(double? v) {
    if (v == null || v == 0) return '';
    return v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
  }

  @override
  void dispose() {
    for (final c in [_name, _section, _price, _description]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final errors = RestaurantValidator.validateItem(_name.text, _section.text, _price.text);
    if (errors.isNotEmpty) {
      setState(() => _errors = errors);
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
          price: RestaurantValidator.parseAmount(_price.text, RestaurantValidator.maxItemPrice)!,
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

  InputDecoration _decoration(String label, {String? error, String? helper}) =>
      InputDecoration(labelText: label, errorText: error, helperText: helper, border: const OutlineInputBorder());

  @override
  Widget build(BuildContext context) {
    final suggestions = widget.sections
        .where((s) => s.toLowerCase().contains(_section.text.trim().toLowerCase()) && s != _section.text.trim())
        .take(6)
        .toList();
    return AlertDialog(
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
          const SizedBox(height: 12),
          TextField(
            controller: _price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
            decoration: _decoration(tr('Price (Rs.)'),
                error: _errors.contains(ItemField.price) ? tr('Enter a price in rupees') : null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            minLines: 1,
            maxLines: 3,
            decoration: _decoration(tr('Description (optional)')),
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
