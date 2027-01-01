import 'package:material_ui/material_ui.dart';

import '../l10n/app_language.dart';
import '../models/user_profile.dart';
import '../repositories/account_repository.dart';
import 'account_widgets.dart';

/// The heart on a restaurant page or rider card: saves to / removes from the account's
/// favourites (Users/{uid}/Favorites). Guests are asked to log in first.
///
/// [type] is [Favorite.typeRestaurant], [Favorite.typeRider] or [Favorite.typeDish]; [subtitle] is a short line shown
/// in "My favourites" (e.g. the area and city).
class FavoriteButton extends StatefulWidget {
  const FavoriteButton({
    super.key,
    required this.type,
    required this.itemId,
    required this.name,
    this.subtitle,
    this.restaurantId,
    this.color,
  });

  final String type;
  final String itemId;
  final String? name;
  final String? subtitle;

  /// The restaurant of a dish.
  final String? restaurantId;

  /// Icon color (e.g. white on a photo); the theme's when null.
  final Color? color;

  @override
  State<FavoriteButton> createState() => _FavoriteButtonState();
}

class _FavoriteButtonState extends State<FavoriteButton> {
  final _repo = AccountRepository.instance;
  bool _saved = false;
  bool _busy = false;
  String? _checkedFor;

  @override
  void initState() {
    super.initState();
    _repo.addListener(_check);
    _check();
  }

  @override
  void didUpdateWidget(FavoriteButton old) {
    super.didUpdateWidget(old);
    if (old.itemId != widget.itemId || old.type != widget.type) _check();
  }

  @override
  void dispose() {
    _repo.removeListener(_check);
    super.dispose();
  }

  /// Reads whether the item is saved (again after logging in or out, or a change elsewhere).
  Future<void> _check() async {
    final uid = _repo.account?.uid;
    final key = '$uid/${widget.type}/${widget.itemId}';
    if (uid == null) {
      if (_saved && mounted) setState(() => _saved = false);
      _checkedFor = key;
      return;
    }
    if (_busy) return;
    _checkedFor = key;
    try {
      final saved = await _repo.isFavorite(widget.type, widget.itemId);
      if (mounted && _checkedFor == key && saved != _saved) setState(() => _saved = saved);
    } catch (_) {
      // offline: keep the outline heart
    }
  }

  Future<void> _toggle() async {
    if (!_repo.isLoggedIn) {
      await askToLogIn(context, tr('Log in or sign up to save favourites, so they’re kept even if you change phones.'));
      return;
    }
    final save = !_saved;
    setState(() {
      _busy = true;
      _saved = save;
    });
    try {
      await _repo.setFavorite(
        widget.type,
        widget.itemId,
        widget.name,
        widget.subtitle,
        save,
        restaurantId: widget.restaurantId,
      );
      if (mounted) showAccountSnack(context, save ? tr('Saved to favourites') : tr('Removed from favourites'));
    } catch (e) {
      if (mounted) {
        setState(() => _saved = !save);
        showAccountSnack(context, trf('Couldn’t save: {error}', {'error': e}));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: _saved ? tr('Remove from favourites') : tr('Save to favourites'),
        onPressed: _busy ? null : _toggle,
        icon: Icon(_saved ? Icons.favorite : Icons.favorite_border,
            color: _saved ? const Color(0xFFE53950) : widget.color),
      );
}
