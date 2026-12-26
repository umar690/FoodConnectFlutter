import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/order_requests.dart';
import '../repositories/saved_addresses.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

IconData addressIcon(AddressKind kind) => switch (kind) {
  AddressKind.home => Icons.home_outlined,
  AddressKind.work => Icons.work_outline,
  AddressKind.other => Icons.place_outlined,
};

/// The customer's saved addresses: add one, change it or delete it.
class SavedAddressesScreen extends StatefulWidget {
  const SavedAddressesScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push<void>(context, MaterialPageRoute(builder: (_) => const SavedAddressesScreen()));

  @override
  State<SavedAddressesScreen> createState() => _SavedAddressesScreenState();
}

class _SavedAddressesScreenState extends State<SavedAddressesScreen> {
  List<SavedAddress>? _list;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final list = await SavedAddresses.load();
    if (mounted) setState(() => _list = list);
  }

  Future<void> _edit([SavedAddress? a]) async {
    await showAddressForm(context, saved: _list ?? const [], old: a);
    await _load();
  }

  Future<void> _delete(SavedAddress a) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(trf('Delete {name}?', {'name': a.label})),
        content: Text(tr('It is removed from this phone. Orders already sent don’t change.')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Delete'))),
        ],
      ),
    );
    if (yes != true) return;
    final list = await SavedAddresses.delete(a);
    if (mounted) setState(() => _list = list);
  }

  Widget _card(SavedAddress a) => Card(
    margin: const EdgeInsets.only(bottom: 12),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 6, 4, 6),
      leading: GradientIconCircle(addressIcon(a.kind)),
      title: Text(a.label, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text([
        if (a.address.isNotEmpty) a.address,
        if (a.pin != null) tr('📌 With the exact location'),
      ].join('\n')),
      onTap: () => _edit(a),
      trailing: IconButton(
        tooltip: tr('Delete'),
        onPressed: () => _delete(a),
        icon: Icon(Icons.delete_outline, color: AppColors.textSecondary),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final list = _list;
    return Scaffold(
      appBar: GradientAppBar(title: Text(tr('Saved addresses'))),
      floatingActionButton: list == null || list.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _edit,
              icon: const Icon(Icons.add),
              label: OneLineText(tr('New address')),
            ),
      body: list == null
          ? const Skeleton(SkeletonKind.rows)
          : list.isEmpty
          ? StateMessage(
              icon: Icons.place_outlined,
              title: tr('No saved addresses yet'),
              body: tr('Save your home, work or any other place, then pick it with one tap when you order.'),
              action: tr('New address'),
              onAction: _edit,
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Text(
                  tr('Kept on this phone only. Tap an address to change it.'),
                  style: TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                for (final a in list) _card(a),
              ],
            ),
    );
  }
}

/// Saves a new address (filled in with what was typed in the cart) or changes [old]. Null when
/// nothing was saved.
Future<SavedAddress?> showAddressForm(
  BuildContext context, {
  required List<SavedAddress> saved,
  SavedAddress? old,
  String address = '',
  (double, double)? pin,
}) async {
  if (old == null && saved.length >= SavedAddresses.max) {
    toast(context, trf('You can save up to {n} addresses. Delete an old one first.', {'n': SavedAddresses.max}));
    return null;
  }
  return showDialog<SavedAddress>(
    context: context,
    builder: (_) => _AddressForm(saved: saved, old: old, address: old?.address ?? address, pin: old?.pin ?? pin),
  );
}

class _AddressForm extends StatefulWidget {
  const _AddressForm({required this.saved, required this.old, required this.address, required this.pin});

  final List<SavedAddress> saved;
  final SavedAddress? old;
  final String address;
  final (double, double)? pin;

  @override
  State<_AddressForm> createState() => _AddressFormState();
}

class _AddressFormState extends State<_AddressForm> {
  late final _address = TextEditingController(text: widget.address);
  late final _name = TextEditingController(text: widget.old?.name);

  /// The first of home and work that isn't saved yet.
  late AddressKind _kind =
      widget.old?.kind ??
      AddressKind.values.firstWhere((k) => k == AddressKind.other || widget.saved.every((a) => a.kind != k));
  late bool _keepPin = widget.pin != null;
  bool _checked = false;

  @override
  void dispose() {
    _address.dispose();
    _name.dispose();
    super.dispose();
  }

  SavedAddress get _result => SavedAddress(
    kind: _kind,
    name: _kind == AddressKind.other ? _name.text.trim() : '',
    address: _address.text.trim(),
    pin: _keepPin ? widget.pin : null,
  );

  Future<void> _save() async {
    final a = _result;
    if (!a.isValid) {
      setState(() => _checked = true);
      return;
    }
    await SavedAddresses.save(a, old: widget.old);
    if (mounted) Navigator.pop(context, a);
  }

  @override
  Widget build(BuildContext context) {
    final a = _result;
    final replaces = a.id != widget.old?.id && widget.saved.any((x) => x.id == a.id);
    return AlertDialog(
      title: Text(widget.old == null ? tr('Save address') : tr('Change address')),
      scrollable: true,
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final k in AddressKind.values)
                ChoiceChip(
                  label: Text(k == AddressKind.other ? tr('Other') : SavedAddress(kind: k).label),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (_kind == AddressKind.other) ...[
            TextField(
              controller: _name,
              maxLength: SavedAddress.maxName,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('Name, for example Shop'),
                counterText: '',
                errorText: _checked && _name.text.trim().isEmpty ? tr('Give this address a name') : null,
              ),
            ),
            const SizedBox(height: 10),
          ],
          TextField(
            controller: _address,
            maxLength: OrderRequests.maxAddress,
            minLines: 1,
            maxLines: 3,
            keyboardType: TextInputType.streetAddress,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: tr('Address'),
              helperText: tr('House, street, area, nearby landmark'),
              helperMaxLines: 2,
              counterText: '',
              errorText: _checked && a.address.isEmpty && a.pin == null ? tr('Type the address') : null,
            ),
          ),
          if (widget.pin != null)
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(tr('📌 With the exact location')),
              value: _keepPin,
              onChanged: (on) => setState(() => _keepPin = on),
            ),
          if (replaces)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                trf('This replaces the address you saved as {name}.', {'name': a.label}),
                style: TextStyle(fontSize: 13, color: AppColors.primaryDark),
              ),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: OneLineText(tr('Cancel'))),
        FilledButton(onPressed: _save, child: OneLineText(tr('Save'))),
      ],
    );
  }
}
