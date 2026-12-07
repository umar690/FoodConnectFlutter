import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/admin_repository.dart';
import '../repositories/data_repository.dart';
import '../utils/formatters.dart';
import 'admin_widgets.dart';
import 'menu_item_dialog.dart';
import 'theme.dart';
import 'widgets.dart';

/// Administrator menu management for one restaurant: add, edit (price, availability…) and
/// remove dishes, and mark the menu as confirmed by the restaurant. Changes save immediately.
class MenuEditorScreen extends StatefulWidget {
  const MenuEditorScreen({super.key, required this.restaurantId, required this.restaurantName});

  final String restaurantId;
  final String restaurantName;

  static Future<void> open(BuildContext context, String restaurantId, String name) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => MenuEditorScreen(restaurantId: restaurantId, restaurantName: name)));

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
      if (mounted) toast(context, 'Saved.');
    } catch (e) {
      if (!mounted) return;
      setState(() => _confirmed = !confirmed);
      toast(context, 'Couldn’t do that: $e');
    }
  }

  Future<void> _edit([MenuItem? existing]) async {
    final item = await showMenuItemDialog(context,
        existing: existing, sections: (_items ?? []).map((m) => m.category ?? '').where((s) => s.isNotEmpty));
    if (item == null || !mounted) return;
    item.restaurantId = widget.restaurantId;
    await runAdminChange(context, () => _repo.saveMenuItem(item), done: 'Saved', then: _load);
  }

  Future<void> _delete(MenuItem item) async {
    if (!await confirmDelete(context, 'Remove dish?', '“${item.itemName}” will be removed from the menu.')) return;
    if (mounted) await runAdminChange(context, () => _repo.deleteMenuItem(item.itemId), done: 'Removed', then: _load);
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
      body = const Center(child: CircularProgressIndicator());
    } else {
      final groups = MenuRepository.groupByCategory(items);
      body = RefreshIndicator(
        onRefresh: _load,
        child: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 96), children: [
          Text(widget.restaurantName, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Menu confirmed by the restaurant'),
            subtitle: const Text('Off = sample menu: prices are shown as estimates and availability is hidden.'),
            value: _confirmed,
            onChanged: _setConfirmed,
          ),
          if (items.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text('No dishes yet. Tap “Add dish”.',
                  textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
            ),
          for (final entry in groups.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 4),
              child: Text(entry.key,
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primaryDark, fontSize: 16)),
            ),
            for (final m in entry.value)
              Card(
                margin: const EdgeInsets.symmetric(vertical: 4),
                child: ListTile(
                  title: Text(m.itemName ?? ''),
                  subtitle: Text([
                    Formatters.pkr(m.price),
                    if (!m.isAvailable) 'Not available',
                    if ((m.description ?? '').isNotEmpty) m.description!,
                  ].join(' · ')),
                  onTap: () => _edit(m),
                  trailing: IconButton(
                    tooltip: 'Remove ${m.itemName}',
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
      appBar: GradientAppBar(title: const Text('Edit menu')),
      floatingActionButton: items == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(), icon: const Icon(Icons.add), label: const Text('Add dish')),
      body: body,
    );
  }
}
