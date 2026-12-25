import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../repositories/app_data.dart';
import '../repositories/places_repository.dart';
import '../repositories/recent_searches.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import 'cart_refresh.dart';
import 'menu_screen.dart';
import 'restaurant_details_screen.dart';
import 'restaurant_list_screen.dart';
import 'skeleton.dart';
import 'theme.dart';

enum _Kind { category, restaurant, area, food }

class _Result {
  const _Result(this.kind, this.title, this.subtitle, this.onTap);

  final _Kind kind;
  final String title;
  final String? subtitle;
  final void Function(BuildContext) onTap;
}

/// One search box for categories, restaurants, areas and dishes in the user's city.
class SearchTab extends StatefulWidget {
  const SearchTab({super.key, required this.query, required this.focus});

  /// Shared with the shell, so other screens can open Search with a query.
  final TextEditingController query;
  final FocusNode focus;

  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  static const _maxFood = 40;

  final _recent = RecentSearches.instance;

  @override
  void initState() {
    super.initState();
    _recent.load();
  }

  /// Keeps what is in the box as a recent search.
  void _remember() => _recent.add(widget.query.text);

  /// Searches a recent query again.
  void _apply(String q) {
    widget.query.value = TextEditingValue(text: q, selection: TextSelection.collapsed(offset: q.length));
    widget.focus.unfocus();
  }

  /// [child] (a list) can be pulled down to reload the restaurants and menus.
  Widget _pullable(Widget child) => CartRefresh(onRefresh: AppData.instance.reload, child: child);

  /// The start message, with recent searches as chips (tap one to search it again).
  Widget _start() => ListenableBuilder(
        listenable: _recent,
        builder: (context, _) {
          final recent = _recent.items;
          return _pullable(ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (recent.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 8, 0),
                  child: Row(children: [
                    Expanded(
                        child: Text(tr('Recent searches'),
                            style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.textPrimary))),
                    TextButton(onPressed: _recent.clear, child: OneLineText(tr('Clear'))),
                  ]),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Wrap(spacing: 8, runSpacing: 4, children: [
                    for (final q in recent)
                      ActionChip(
                        avatar: Icon(Icons.history, size: 18, color: AppColors.textSecondary),
                        label: Text(q),
                        onPressed: () => _apply(q),
                      ),
                  ]),
                ),
              ],
              _Message(tr('Type a restaurant, dish, area or category.')),
            ],
          ));
        },
      );

  List<_Result> _search(String query) {
    final q = query.toLowerCase();
    bool has(String? text) => text != null && text.toLowerCase().contains(q);
    final data = AppData.instance;
    final cityId = SelectedCity.instance.city?.cityId;
    final restaurants = data.inCity(cityId);
    final results = <_Result>[
      for (final c in CategoryRepository.instance.activeCategories)
        if (has(c.categoryName))
          _Result(_Kind.category, c.categoryName, null,
              (ctx) => RestaurantListScreen.open(ctx, cityId: cityId, category: c.categoryName)),
    ];
    final areas = <_Result>[];
    final seenAreas = <String>{};
    for (final r in restaurants) {
      if (has(r.restaurantName) || has(r.category) || has(r.area) || has(r.cityName)) {
        final where = Formatters.locationLine(r);
        results.add(_Result(_Kind.restaurant, r.restaurantName ?? '',
            r.category == null ? where : '${r.category} · $where',
            (ctx) => RestaurantDetailsScreen.open(ctx, r.restaurantId)));
      }
      if (has(r.area)) {
        final area = r.area!.trim();
        if (seenAreas.add('${r.cityId}|$area'.toLowerCase())) {
          areas.add(_Result(_Kind.area, area, r.cityName,
              (ctx) => RestaurantListScreen.open(ctx, cityId: r.cityId, area: area)));
        }
      }
    }
    results.addAll(areas);
    final byId = DishStats.index(restaurants);
    for (final item in DishStats.searchItems(restaurants, data.menuItems, query, _maxFood)) {
      final r = byId[item.restaurantId];
      final price = '${Formatters.pkr(item.price)}${r?.menuIsSample == true ? ' ${tr('(est.)')}' : ''}';
      results.add(_Result(_Kind.food, item.itemName ?? '', r == null ? price : '${r.restaurantName} · $price',
          (ctx) => MenuScreen.open(ctx, item.restaurantId!, itemId: item.itemId)));
    }
    return results;
  }

  static (IconData, String) _look(_Kind k) => switch (k) {
        _Kind.category => (Icons.category_outlined, tr('Category')),
        _Kind.restaurant => (Icons.restaurant, tr('Restaurant')),
        _Kind.area => (Icons.place_outlined, tr('Area')),
        _Kind.food => (Icons.lunch_dining_outlined, tr('Food')),
      };

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: ListenableBuilder(
          listenable: widget.query,
          builder: (context, _) => TextField(
            controller: widget.query,
            focusNode: widget.focus,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _remember(),
            decoration: InputDecoration(
              hintText: tr('Search restaurants or food…'),
              prefixIcon: const Icon(Icons.search),
              suffixIcon: widget.query.text.isEmpty
                  ? null
                  : IconButton(tooltip: tr('Clear'), icon: const Icon(Icons.clear), onPressed: widget.query.clear),
              filled: true,
              fillColor: AppColors.surfaceVariant,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
        ),
      ),
      Expanded(
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.query, AppData.instance]),
          builder: (context, _) {
            final query = widget.query.text.trim();
            if (query.isEmpty) return _start();
            final results = _search(query);
            if (results.isEmpty && AppData.instance.loading) return const Skeleton(SkeletonKind.rows);
            if (results.isEmpty) {
              return _pullable(ListView(physics: const AlwaysScrollableScrollPhysics(), children: [
                _Message(AppData.instance.loaded
                    ? trf('No results for “{query}”.', {'query': query})
                    : trf('No results for “{query}”.\n\nRestaurant, food and area results will appear here once restaurants are loaded.',
                        {'query': query})),
              ]));
            }
            return _pullable(ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: results.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
              itemBuilder: (context, i) {
                final r = results[i];
                final (icon, type) = _look(r.kind);
                return ListTile(
                  leading: GradientIconCircle(icon),
                  title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: r.subtitle == null ? null : Text(r.subtitle!),
                  trailing: Text(type, style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    _remember();
                    r.onTap(context);
                  },
                );
              },
            ));
          },
        ),
      ),
    ]);
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(24),
        child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
      );
}
