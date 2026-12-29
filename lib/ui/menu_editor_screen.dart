import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/data_repository.dart';
import '../repositories/owner_repository.dart';
import '../utils/formatters.dart';
import 'cart_refresh.dart';
import 'admin_widgets.dart';
import 'deal_editor.dart';
import 'menu_item_dialog.dart';
import 'skeleton.dart';
import 'tap_guide.dart';
import 'theme.dart';
import 'widgets.dart';

/// Menu management for one restaurant, by the administrator or the restaurant's owner (the
/// Firestore rules let an owner add, edit and remove their own dishes): add, edit (price,
/// availability, photo…) and remove dishes, and mark the menu as confirmed by the restaurant.
/// Changes save immediately.
class MenuEditorScreen extends StatefulWidget {
  const MenuEditorScreen({
    super.key,
    required this.restaurantId,
    required this.restaurantName,
    this.owner = false,
    this.embedded = false,
  });

  final String restaurantId;
  final String restaurantName;

  /// Opened by the restaurant owner (wording only; the same writes are allowed).
  final bool owner;

  /// Shown as the owner app's Menu tab: no top bar of its own.
  final bool embedded;

  static Future<void> open(BuildContext context, String restaurantId, String name, {bool owner = false}) =>
      Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => MenuEditorScreen(restaurantId: restaurantId, restaurantName: name, owner: owner)));

  @override
  State<MenuEditorScreen> createState() => _MenuEditorScreenState();
}

class _MenuEditorScreenState extends State<MenuEditorScreen> {
  final _repo = AdminRepository.instance;
  List<MenuItem>? _items;
  bool _confirmed = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await _repo.restaurant(widget.restaurantId);
      final items = await _repo.menu(widget.restaurantId);
      if (!mounted) return;
      setState(() {
        _confirmed = r != null && !r.menuIsSample;
        _items = items..sort(MenuRepository.compareItems);
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _setConfirmed(bool confirmed) async {
    setState(() => _confirmed = confirmed);
    try {
      await _repo.setMenuIsSample(widget.restaurantId, !confirmed);
      if (mounted) toast(context, tr('Saved.'));
    } catch (e) {
      if (!mounted) return;
      setState(() => _confirmed = !confirmed);
      toast(context, trf('Couldn’t do that: {error}', {'error': e}));
    }
  }

  Future<void> _editDeal([MenuItem? existing]) async => _keep(
    await showDealEditor(context, menu: _items ?? const [], existing: existing),
  );

  Future<void> _edit([MenuItem? existing]) async => existing != null && existing.isDeal
      ? _editDeal(existing)
      : _keep(
          await showMenuItemEditor(
            context,
            existing: existing,
            sections: (_items ?? []).map((m) => m.category ?? '').where((s) => s.isNotEmpty),
            allowPhoto: true,
          ),
        );

  Future<void> _keep(MenuItemEdit? edit) async {
    if (edit == null || !mounted) return;
    final item = edit.item..restaurantId = widget.restaurantId;
    final photo = edit.photo;
    if (photo != null) {
      // Upload the new photo first (Firebase Storage); if that fails, offer to save without it.
      toast(context, tr('Uploading photo…'));
      try {
        item.imageUrl = await OwnerRepository.instance.uploadRestaurantPhoto(photo.file, widget.restaurantId, 'dish');
      } catch (e) {
        if (!mounted || !await _saveWithoutPhoto(e)) return;
      }
      if (!mounted) return;
    }
    await runAdminChange(context, () => _repo.saveMenuItem(item), done: tr('Saved'), then: _load);
  }

  Future<bool> _saveWithoutPhoto(Object error) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(tr('Photo couldn’t be uploaded')),
          content: Text(trf('{error}\n\nSave the dish without the new photo?', {'error': error})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: OneLineText(tr('Cancel'))),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: OneLineText(tr('Save without photo'))),
          ],
        ),
      ) ==
      true;

  Future<void> _delete(MenuItem item) async {
    if (!await confirmDelete(context, tr('Remove dish?'), trf('“{name}” will be removed from the menu.', {'name': item.itemName}))) return;
    if (mounted) await runAdminChange(context, () => _repo.deleteMenuItem(item.itemId), done: tr('Removed'), then: _load);
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    Widget body;
    if (_error != null) {
      body = StateMessage.error(_error!, () {
        setState(() => _error = null);
        _load();
      });
    } else if (items == null) {
      body = const Skeleton(SkeletonKind.menu);
    } else {
      final groups = MenuRepository.groupByCategory(items);
      body = CartRefresh(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 12, 96), children: [
          Text(widget.restaurantName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(widget.owner ? tr('These prices are up to date') : tr('Menu confirmed by the restaurant')),
            subtitle: Text(tr('Off = sample menu: prices are shown as estimates and availability is hidden.')),
            value: _confirmed,
            onChanged: _setConfirmed,
          ),
          if (items.isEmpty)
            Padding(
              padding: EdgeInsets.all(32),
              child: Text(tr('No dishes yet. Tap “Add dish”.'),
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            ),
          if (items.any((i) => !i.isDeal && i.price > 0))
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: OutlinedButton.icon(
                onPressed: () => _editDeal(),
                icon: const Icon(Icons.local_offer_outlined),
                label: OneLineText(tr('Add a deal (dishes together)')),
              ),
            ),
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(entry.key,
                  style: TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryDark, fontSize: 16)),
            ),
            for (final m in entry.value)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  leading: notBlank(m.imageUrl)
                      ? ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(m.imageUrl!,
                              width: 48,
                              height: 48,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => const SizedBox(width: 48, height: 48)),
                        )
                      : null,
                  title: Text(m.itemName ?? ''),
                  subtitle: Text([
                    Formatters.dishPrice(m),
                    if (m.saving > 0) trf('was {old}', {'old': Formatters.pkr(m.oldPrice!)}),
                    if (m.isDeal) m.dealText,
                    if (!m.isAvailable) tr('Not available'),
                    if ((m.description ?? '').isNotEmpty && m.description != m.dealText) m.description!,
                  ].join(' · ')),
                  onTap: () => _edit(m),
                  trailing: IconButton(
                    tooltip: trf('Remove {name}', {'name': m.itemName}),
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(m),
                  ),
                ),
              ),
          ],
        ]),
      );
    }
    return Scaffold(
      appBar: widget.embedded ? null : GradientAppBar(title: Text(tr('Edit menu'))),
      floatingActionButton: items == null
          ? null
          : GuideTarget('owner_add_dish', child: FloatingActionButton.extended(
              onPressed: () => _edit(), icon: const Icon(Icons.add), label: Text(tr('Add dish')))),
      body: body,
    );
  }
}
