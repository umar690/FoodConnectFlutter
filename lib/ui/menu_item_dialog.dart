import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../utils/validators.dart';

/// Add or edit one dish. Returns a new [MenuItem] (the original is untouched), or null on Cancel.
/// [sections] are the menu sections already used, offered as suggestions.
Future<MenuItem?> showMenuItemDialog(BuildContext context, {MenuItem? existing, Iterable<String> sections = const []}) {
  return showDialog<MenuItem>(
    context: context,
    builder: (_) => _MenuItemDialog(existing: existing, sections: sections.toSet().toList()..sort()),
  );
}

class _MenuItemDialog extends StatefulWidget {
  const _MenuItemDialog({this.existing, required this.sections});
  final MenuItem? existing;
  final List<String> sections;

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
      MenuItem(
        itemId: old?.itemId ?? '',
        restaurantId: old?.restaurantId,
        imageUrl: old?.imageUrl,
        itemName: _name.text.trim(),
        category: _section.text.trim(),
        price: RestaurantValidator.parseAmount(_price.text, RestaurantValidator.maxItemPrice)!,
        description: description.isEmpty ? null : description,
        isAvailable: _available,
      ),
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
      title: Text(widget.existing == null ? 'Add dish' : 'Edit dish'),
      // The dialog moves above the keyboard; the fields scroll inside it.
      content: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: _name,
            autofocus: widget.existing == null,
            textCapitalization: TextCapitalization.words,
            decoration: _decoration('Dish name', error: _errors.contains(ItemField.name) ? 'Enter the dish name' : null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _section,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() {}),
            decoration: _decoration('Menu section',
                helper: 'e.g. Burgers, Pizza, BBQ, Drinks',
                error: _errors.contains(ItemField.section) ? 'Enter a menu section' : null),
          ),
          if (suggestions.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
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
            decoration: _decoration('Price (Rs.)',
                error: _errors.contains(ItemField.price) ? 'Enter a price in rupees' : null),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            minLines: 1,
            maxLines: 3,
            decoration: _decoration('Description (optional)'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Available'),
            value: _available,
            onChanged: (v) => setState(() => _available = v),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
