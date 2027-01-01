import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/user_profile.dart';
import '../repositories/account_repository.dart';
import 'account_widgets.dart';
import 'menu_screen.dart';
import 'restaurant_details_screen.dart';
import 'skeleton.dart';
import 'theme.dart';
import 'widgets.dart';

/// "My favourites": the restaurants, dishes and riders the logged-in customer saved.
class AccountFavoritesScreen extends StatefulWidget {
  const AccountFavoritesScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => const AccountFavoritesScreen()));

  @override
  State<AccountFavoritesScreen> createState() => _AccountFavoritesScreenState();
}

class _AccountFavoritesScreenState extends State<AccountFavoritesScreen> {
  late Future<List<Favorite>> _favorites;

  @override
  void initState() {
    super.initState();
    _favorites = AccountRepository.instance.getFavorites();
  }

  void _reload() => setState(() => _favorites = AccountRepository.instance.getFavorites());

  Future<void> _open(Favorite f) async {
    if (f.isRider) {
      await showRiderContact(context, f.itemId);
    } else if (f.isDish) {
      if (f.restaurantId == null) return;
      await MenuScreen.open(context, f.restaurantId!, itemId: f.itemId, openDish: true);
      if (mounted) _reload();
    } else {
      await RestaurantDetailsScreen.open(context, f.itemId);
      if (mounted) _reload(); // the heart may have changed
    }
  }

  Future<void> _remove(Favorite f) async {
    try {
      await AccountRepository.instance.setFavorite(f.type, f.itemId, f.name, f.subtitle, false);
      _reload();
    } catch (e) {
      if (mounted) showAccountSnack(context, trf('Couldn’t save: {error}', {'error': e}));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GradientAppBar(title: Text(tr('My favourites'))),
        body: FutureBuilder<List<Favorite>>(
          future: _favorites,
          builder: (context, snap) {
            if (snap.hasError) {
              return StateMessage(
                icon: Icons.cloud_off,
                title: tr('Couldn’t load your favourites'),
                body: tr('Please check your internet connection and try again.'),
                action: tr('Try again'),
                onAction: _reload,
              );
            }
            if (snap.connectionState != ConnectionState.done) {
              return const Skeleton(SkeletonKind.rows);
            }
            final list = snap.data!;
            if (list.isEmpty) {
              return StateMessage(
                icon: Icons.favorite_border,
                title: tr('No favourites yet'),
                body: tr('Tap the heart on a restaurant, a dish or a rider to save it here.'),
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.symmetric(vertical: 8),
              itemCount: list.length,
              itemBuilder: (context, i) {
                final f = list[i];
                final kind = f.isRider ? tr('Rider') : f.isDish ? tr('Dish') : tr('Restaurant');
                return Card(
                  margin: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primaryContainer,
                      child: Text(f.name.isEmpty ? '?' : f.name[0].toUpperCase(),
                          style: TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.bold)),
                    ),
                    title: Text(f.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(f.subtitle.isEmpty ? kind : '$kind · ${f.subtitle}'),
                    trailing: IconButton(
                      tooltip: tr('Remove from favourites'),
                      icon: const Icon(Icons.favorite, color: Color(0xFFE53950)),
                      onPressed: () => _remove(f),
                    ),
                    onTap: () => _open(f),
                  ),
                );
              },
            );
          },
        ),
      );
}
