import 'package:material_ui/material_ui.dart';

import '../repositories/app_data.dart';
import '../repositories/places_repository.dart';
import '../repositories/selected_city.dart';
import '../utils/formatters.dart';
import 'menu_screen.dart';
import 'restaurant_details_screen.dart';
import 'restaurant_list_screen.dart';
import 'shell.dart';
import 'theme.dart';
import 'widgets.dart';

enum _Kind { city, category, restaurant, area, food }

class _Result {
  const _Result(this.kind, this.title, this.subtitle, this.onTap);

  final _Kind kind;
  final String title;
  final String? subtitle;
  final void Function(BuildContext) onTap;
}

/// One search box for cities, categories, restaurants, areas and dishes.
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

  List<_Result> _search(String query) {
    final q = query.toLowerCase();
    bool has(String? text) => text != null && text.toLowerCase().contains(q);
    final data = AppData.instance;
    final results = <_Result>[
      for (final c in CityRepository.instance.search(query))
        _Result(_Kind.city, c.cityName, c.province, (ctx) {
          SelectedCity.instance.select(c);
          toast(ctx, 'Showing restaurants in ${c.cityName}');
          Shell.goTo(ctx, ShellTab.home);
        }),
      for (final c in CategoryRepository.instance.activeCategories)
        if (has(c.categoryName))
          _Result(_Kind.category, c.categoryName, null,
              (ctx) => RestaurantListScreen.open(ctx,
                  cityId: SelectedCity.instance.city?.cityId, category: c.categoryName)),
    ];
    final areas = <_Result>[];
    final seenAreas = <String>{};
    for (final r in data.restaurants) {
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
    final byId = DishStats.index(data.restaurants);
    for (final item in DishStats.searchItems(data.restaurants, data.menuItems, query, _maxFood)) {
      final r = byId[item.restaurantId];
      final price = '${Formatters.pkr(item.price)}${r?.menuIsSample == true ? ' (est.)' : ''}';
      results.add(_Result(_Kind.food, item.itemName ?? '', r == null ? price : '${r.restaurantName} · $price',
          (ctx) => MenuScreen.open(ctx, item.restaurantId!, itemId: item.itemId)));
    }
    return results;
  }

  static (IconData, String) _look(_Kind k) => switch (k) {
        _Kind.city => (Icons.location_city, 'City'),
        _Kind.category => (Icons.category_outlined, 'Category'),
        _Kind.restaurant => (Icons.restaurant, 'Restaurant'),
        _Kind.area => (Icons.place_outlined, 'Area'),
        _Kind.food => (Icons.lunch_dining_outlined, 'Food'),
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
            decoration: InputDecoration(
              hintText: 'Search restaurants, food or cities…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: widget.query.text.isEmpty
                  ? null
                  : IconButton(tooltip: 'Clear', icon: const Icon(Icons.clear), onPressed: widget.query.clear),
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
            if (query.isEmpty) {
              return const _Message('Type a restaurant, dish, city, area or category.');
            }
            final results = _search(query);
            if (results.isEmpty) {
              return _Message(AppData.instance.loaded
                  ? 'No results for “$query”.'
                  : 'No results for “$query”.\n\nRestaurant, food and area results will appear here once restaurants are loaded.');
            }
            return ListView.separated(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              itemCount: results.length,
              separatorBuilder: (_, _) => const Divider(height: 1, indent: 72),
              itemBuilder: (context, i) {
                final r = results[i];
                final (icon, type) = _look(r.kind);
                return ListTile(
                  leading: CircleAvatar(
                      backgroundColor: AppColors.primaryContainer, child: Icon(icon, color: AppColors.primary)),
                  title: Text(r.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: r.subtitle == null ? null : Text(r.subtitle!),
                  trailing: Text(type, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  onTap: () {
                    FocusScope.of(context).unfocus();
                    r.onTap(context);
                  },
                );
              },
            );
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
        child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
      );
}
