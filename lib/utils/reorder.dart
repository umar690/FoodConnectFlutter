import '../models/models.dart';

/// "Order again": finds the dishes of an earlier order ("Chicken Pizza (Large, Extra cheese) × 2")
/// in today's menu, so they can go back in the cart at today's prices.
class Reorder {
  const Reorder(this.found, this.missing);

  /// The dishes that can be ordered now, with their size and extras, and how many.
  final List<(MenuItem, int)> found;

  /// The names of those that can't: gone, not available now, or their sizes or extras changed.
  final List<String> missing;

  static final _line = RegExp(r'^(.+) [×x] (\d+)$');

  /// [anyDish]: sample menus don't say what is available, so every dish counts.
  static Reorder match(List<String> lines, List<MenuItem> menu, {bool anyDish = false}) {
    final can = [
      for (final m in menu)
        if ((anyDish || m.isAvailable) && (m.itemName ?? '').trim().isNotEmpty) m,
    ];
    final found = <(MenuItem, int)>[];
    final missing = <String>[];
    for (final line in lines) {
      final m = _line.firstMatch(line.trim());
      final name = (m?.group(1) ?? line).trim();
      if (name.isEmpty) continue;
      final item = find(name, can);
      if (item == null) {
        missing.add(name);
      } else {
        found.add((item, int.tryParse(m?.group(2) ?? '') ?? 1));
      }
    }
    return Reorder(found, missing);
  }

  /// The dish with this name as it was ordered: "Naan", or "Pizza (Large, Olives)".
  static MenuItem? find(String ordered, List<MenuItem> menu) {
    final want = ordered.toLowerCase();
    for (final d in menu) {
      // A dish that has sizes now can't be ordered without one.
      if (d.itemName!.trim().toLowerCase() == want && d.sizes.isEmpty) return d;
      // A deal, with the same dishes in it.
      if (d.isDeal && d.orderName.toLowerCase() == want) return d;
    }
    for (final d in menu) {
      final start = '${d.itemName!.trim().toLowerCase()} (';
      if (!d.hasChoices || !want.startsWith(start) || !want.endsWith(')')) continue;
      final chosen = _choose(d, want.substring(start.length, want.length - 1).split(', '));
      if (chosen != null) return chosen;
    }
    return null;
  }

  static MenuItem? _choose(MenuItem d, List<String> names) {
    DishOption? size;
    var rest = names;
    if (d.sizes.isNotEmpty) {
      size = d.sizes.where((s) => s.name.toLowerCase() == names.first).firstOrNull;
      if (size == null) return null;
      rest = names.sublist(1);
    }
    final extras = <DishOption>[];
    for (final n in rest) {
      final e = d.extras.where((e) => e.name.toLowerCase() == n).firstOrNull;
      if (e == null) return null;
      extras.add(e);
    }
    return d.chosen(size: size, extras: extras);
  }
}
