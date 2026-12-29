import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../utils/formatters.dart';
import '../utils/validators.dart';
import 'form_widgets.dart';
import 'menu_item_dialog.dart';
import 'theme.dart';
import 'widgets.dart';

/// Add or edit a deal: a few dishes of the menu sold together at one lower price. What they cost
/// separately is counted from the menu and shown to customers crossed out. Null on Close.
Future<MenuItemEdit?> showDealEditor(BuildContext context, {required List<MenuItem> menu, MenuItem? existing}) =>
    Navigator.push<MenuItemEdit>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => DealEditor(menu: menu, existing: existing),
      ),
    );

class DealEditor extends StatefulWidget {
  const DealEditor({super.key, required this.menu, this.existing});

  final List<MenuItem> menu;
  final MenuItem? existing;

  /// Every deal is in this section, at the top of the menu.
  static const section = 'Deals';
  static const maxEach = 20;

  @override
  State<DealEditor> createState() => _DealEditorState();
}

class _DealEditorState extends State<DealEditor> {
  late final _name = TextEditingController(text: widget.existing?.itemName);
  late final _price = TextEditingController(
    text: (widget.existing?.price ?? 0) > 0 ? widget.existing!.price.toStringAsFixed(0) : '',
  );
  late final _description = TextEditingController(
    text: widget.existing?.description == widget.existing?.dealText ? '' : widget.existing?.description,
  );
  final _search = TextEditingController();
  late bool _available = widget.existing?.isAvailable ?? true;
  late String? _imageUrl = widget.existing?.imageUrl;
  PickedPhoto? _photo;
  bool _checked = false;

  /// What can go in, with its price now; null when it isn't on the menu any more.
  final _prices = <String, double?>{};
  final _picked = <String, int>{};

  @override
  void initState() {
    super.initState();
    for (final m in widget.menu) {
      final name = (m.itemName ?? '').trim();
      if (m.isDeal || name.isEmpty) continue;
      if (m.sizes.isEmpty) {
        if (m.price > 0) _prices[name] = m.price;
      } else {
        for (final s in m.sizes) {
          _prices['$name (${s.name})'] = s.price;
        }
      }
    }
    for (final d in widget.existing?.dealItems ?? const <DealItem>[]) {
      _prices.putIfAbsent(d.name, () => null);
      _picked[d.name] = d.quantity;
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _price, _description, _search]) {
      c.dispose();
    }
    super.dispose();
  }

  int get _pieces => _picked.values.fold(0, (n, q) => n + q);

  /// What the dishes cost one by one; null when one isn't on the menu any more.
  double? get _separately {
    var t = 0.0;
    for (final e in _picked.entries) {
      final p = _prices[e.key];
      if (p == null) return null;
      t += p * e.value;
    }
    return t;
  }

  double? get _dealPrice => RestaurantValidator.parseAmount(_price.text, RestaurantValidator.maxItemPrice);

  String? get _dishesError => _pieces < 2 ? tr('Pick at least 2 dishes') : null;

  String? get _priceError {
    final p = _dealPrice, all = _separately;
    if (p == null || p <= 0) return tr('Enter a price in rupees');
    if (all != null && all > 0 && p >= all) {
      return trf('Must be less than {amount}, what they cost separately', {'amount': Formatters.pkr(all)});
    }
    return null;
  }

  void _change(String name, int delta) => setState(() {
    final n = ((_picked[name] ?? 0) + delta).clamp(0, DealEditor.maxEach);
    if (n == 0) {
      _picked.remove(name);
    } else if (_picked.containsKey(name) || _picked.length < DealItem.max) {
      _picked[name] = n;
    } else {
      toast(context, trf('A deal can have up to {n} different dishes.', {'n': DealItem.max}));
    }
  });

  void _save() {
    if (_name.text.trim().length < 2 || _dishesError != null || _priceError != null) {
      setState(() => _checked = true);
      toast(context, tr(fixFieldsMessage));
      return;
    }
    final old = widget.existing;
    final items = [for (final e in _picked.entries) DealItem(e.key, e.value)];
    final all = _separately;
    final text = _description.text.trim();
    Navigator.pop(
      context,
      MenuItemEdit(
        MenuItem(
          itemId: old?.itemId ?? '',
          restaurantId: old?.restaurantId,
          itemName: _name.text.trim(),
          category: DealEditor.section,
          price: _dealPrice!,
          oldPrice: all ?? old?.oldPrice,
          dealItems: items,
          // Older versions of the app show only the description.
          description: text.isEmpty ? items.join(', ') : text,
          imageUrl: _imageUrl,
          isAvailable: _available,
        ),
        _photo,
      ),
    );
  }

  Widget _dish(String name) {
    final n = _picked[name] ?? 0;
    final price = _prices[name];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name, style: TextStyle(fontWeight: n > 0 ? FontWeight.bold : FontWeight.normal)),
                Text(
                  price == null ? tr('Not on the menu any more') : Formatters.pkr(price),
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
                ),
              ],
            ),
          ),
          if (n > 0) ...[
            IconButton(
              tooltip: tr('Remove one'),
              onPressed: () => _change(name, -1),
              icon: Icon(Icons.remove, color: AppColors.primary),
            ),
            Text('$n', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
          IconButton(
            tooltip: tr('Add one more'),
            onPressed: n >= DealEditor.maxEach ? null : () => _change(name, 1),
            icon: Icon(Icons.add, color: AppColors.primary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final want = _search.text.trim().toLowerCase();
    // Picked ones stay on top, so what is in the deal is always in view.
    final names = [
      ..._picked.keys,
      for (final n in _prices.keys)
        if (!_picked.containsKey(n) && _prices[n] != null && n.toLowerCase().contains(want)) n,
    ];
    final all = _separately, p = _dealPrice;
    final saving = all == null || p == null ? 0.0 : all - p;
    final hasPhoto = _photo != null || notBlank(_imageUrl);
    return Scaffold(
      appBar: GradientAppBar(title: Text(widget.existing == null ? tr('Add a deal') : tr('Edit deal'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          FormTextField(
            controller: _name,
            label: tr('Deal name, like “Family Deal”'),
            capitalization: TextCapitalization.words,
            error: _checked && _name.text.trim().length < 2 ? tr('Enter a name for the deal') : null,
          ),
          Text(tr('What’s in it?'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          if (_checked && _dishesError != null) FieldError(_dishesError!),
          if (_prices.length > 8)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: tr('Search menu'),
                  prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
                  isDense: true,
                ),
              ),
            ),
          const SizedBox(height: 6),
          for (final n in names) _dish(n),
          const SizedBox(height: 16),
          if (all != null && all > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                trf('Separately they cost {amount}.', {'amount': Formatters.pkr(all)}),
                style: TextStyle(color: AppColors.textSecondary),
              ),
            ),
          FormTextField(
            controller: _price,
            label: tr('Deal price (Rs.)'),
            keyboard: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            error: _checked ? _priceError : null,
          ),
          if (saving > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                trf('Customers save {amount}.', {'amount': Formatters.pkr(saving)}),
                style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark),
              ),
            ),
          FormTextField(
            controller: _description,
            label: tr('Description (optional)'),
            maxLines: 3,
            capitalization: TextCapitalization.sentences,
          ),
          Row(
            children: [
              if (hasPhoto)
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: _photo != null
                        ? Image.memory(_photo!.bytes, fit: BoxFit.cover)
                        : Image.network(
                            _imageUrl!,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
                          ),
                  ),
                ),
              TextButton.icon(
                onPressed: () async {
                  final p = await pickPhoto(context, maxSide: 800);
                  if (p != null && mounted) setState(() => _photo = p);
                },
                icon: const Icon(Icons.add_photo_alternate_outlined),
                label: OneLineText(hasPhoto ? tr('Change photo') : tr('Add photo')),
              ),
              if (hasPhoto)
                TextButton(
                  onPressed: () => setState(() {
                    _photo = null;
                    _imageUrl = null;
                  }),
                  child: OneLineText(tr('Remove')),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(tr('Available')),
            value: _available,
            onChanged: (v) => setState(() => _available = v),
          ),
          const SizedBox(height: 8),
          FilledButton(onPressed: _save, child: OneLineText(tr('Save deal'))),
        ],
      ),
    );
  }
}
