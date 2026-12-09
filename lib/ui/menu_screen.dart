import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../repositories/data_repository.dart';
import '../utils/contact.dart';
import 'theme.dart';
import 'widgets.dart';

/// A restaurant's full menu, grouped by section, with jump chips and contact buttons.
class MenuScreen extends StatefulWidget {
  const MenuScreen({super.key, required this.restaurantId, this.highlightItemId});

  final String restaurantId;

  /// Opened from a dish in search: scroll to it and highlight it.
  final String? highlightItemId;

  static Future<void> open(BuildContext context, String restaurantId, {String? itemId}) => Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MenuScreen(restaurantId: restaurantId, highlightItemId: itemId)));

  @override
  State<MenuScreen> createState() => _MenuScreenState();
}

class _MenuScreenState extends State<MenuScreen> {
  late Future<(Restaurant?, List<MenuItem>)> _data;
  final _keys = <String, GlobalKey>{};
  bool _scrolledToItem = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _data = () async {
      final r = await RestaurantRepository.instance.restaurant(widget.restaurantId);
      if (r == null) return (null, const <MenuItem>[]);
      return (r, await MenuRepository.instance.menu(widget.restaurantId));
    }();
  }

  GlobalKey _key(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  void _scrollTo(String id) {
    final ctx = _keys[id]?.currentContext;
    if (ctx != null) Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 300), alignment: 0.15);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<(Restaurant?, List<MenuItem>)>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(appBar: GradientAppBar(), body: StateMessage.error(snap.error!, () => setState(_load)));
        }
        if (snap.connectionState != ConnectionState.done) {
          return Scaffold(appBar: GradientAppBar(), body: const Center(child: CircularProgressIndicator()));
        }
        final (r, items) = snap.data!;
        if (r == null) {
          return Scaffold(
            appBar: GradientAppBar(),
            body: StateMessage(
              icon: Icons.restaurant,
              title: 'Restaurant not available',
              body: 'This restaurant may have been removed or is awaiting approval.',
              action: 'Back',
              onAction: () => Navigator.pop(context),
            ),
          );
        }
        return _menu(r, items);
      },
    );
  }

  Widget _menu(Restaurant r, List<MenuItem> items) {
    final count = '${items.length} item${items.length == 1 ? '' : 's'}';
    final sections = MenuRepository.groupByCategory(items);
    final canCall = notBlank(r.phoneNumber);
    final canChat = r.hasWhatsapp;
    if (!_scrolledToItem && widget.highlightItemId != null) {
      _scrolledToItem = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollTo('item:${widget.highlightItemId}'));
    }
    return Scaffold(
      appBar: GradientAppBar(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(r.restaurantName ?? 'Food Menu'),
          Text(items.isEmpty ? 'Food Menu' : '${r.menuIsSample ? 'Sample menu · estimated prices' : 'Food Menu'} · $count',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.normal)),
        ]),
      ),
      body: items.isEmpty
          ? const StateMessage(
              icon: Icons.menu_book_outlined,
              title: 'Food Menu',
              body: 'This restaurant hasn’t added its menu yet. Call or WhatsApp them to ask what’s available.')
          : Column(children: [
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                child: Row(children: [
                  for (final s in sections.keys)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(label: Text(s), onPressed: () => _scrollTo('section:$s')),
                    ),
                ]),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.only(bottom: 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (r.menuIsSample)
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        padding: const EdgeInsets.all(14),
                        decoration:
                            BoxDecoration(color: AppColors.primaryContainer, borderRadius: BorderRadius.circular(14)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('Sample menu',
                              style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
                          const SizedBox(height: 4),
                          Text('These are typical items with estimated prices. ${r.restaurantName} hasn’t confirmed '
                              'this menu yet, so please confirm items, prices and availability when you contact them.'),
                        ]),
                      ),
                    for (final entry in sections.entries) ...[
                      Padding(
                        key: _key('section:${entry.key}'),
                        padding: const EdgeInsets.fromLTRB(16, 18, 16, 4),
                        child: Text(entry.key,
                            style: TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
                      ),
                      for (final item in entry.value)
                        MenuItemTile(
                          item,
                          key: _key('item:${item.itemId}'),
                          showAvailability: !r.menuIsSample,
                          highlighted: item.itemId == widget.highlightItemId,
                          onAsk: canChat
                              ? () => Contact.whatsApp(context, r.whatsappNumber, Contact.itemMessage(item.itemName))
                              : null,
                        ),
                    ],
                  ]),
                ),
              ),
            ]),
      bottomNavigationBar: (canCall || canChat)
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(children: [
                  if (canCall)
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () => Contact.dial(context, r.phoneNumber),
                        icon: const Icon(Icons.call),
                        label: const Text('Call'),
                      ),
                    ),
                  if (canCall && canChat) const SizedBox(width: 8),
                  if (canChat)
                    Expanded(
                      child: FilledButton.icon(
                        style: gradientButtonStyle(AppGradients.rider),
                        onPressed: () => Contact.whatsApp(context, r.whatsappNumber, Contact.restaurantMessage),
                        icon: const Icon(Icons.chat),
                        label: const Text('Order Through WhatsApp'),
                      ),
                    ),
                ]),
              ),
            )
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Text('Contact number not available yet.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              ),
            ),
    );
  }
}
