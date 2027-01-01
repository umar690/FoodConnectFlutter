import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;

import 'models.dart';

/// A customer's account details ("Users/{uid}" in Firestore): who they are and where to deliver.
/// Used to fill in WhatsApp orders. Only the customer can read or change it.
class UserProfile {
  static const maxName = 80;
  static const maxPhone = 20;
  static const maxArea = 80;
  static const maxAddress = 300;
  static const maxBio = 150;
  static const maxInterests = 8;
  static const maxInterest = 30;

  /// Base64 JPEG of the profile photo; same limit as firestore.rules.
  static const maxPhoto = 150000;

  String _name = '';
  String _phone = '';
  String? cityId;
  String? cityName;
  String _area = '';
  String _address = '';
  String _bio = '';
  final List<String> _interests = [];
  String _photo = '';

  /// Bio, interests and photo were read or set, so saving writes them (otherwise they are left
  /// as they are).
  bool _lookLoaded = false;

  String get name => _name;
  set name(String? v) => _name = _clean(v, maxName);

  String get phone => _phone;
  set phone(String? v) => _phone = _clean(v, maxPhone);

  String get area => _area;
  set area(String? v) => _area = _clean(v, maxArea);

  String get address => _address;
  set address(String? v) => _address = _clean(v, maxAddress);

  String get bio => _bio;
  set bio(String? v) {
    _bio = _clean(v, maxBio);
    _lookLoaded = true;
  }

  /// Food interests, e.g. "BBQ", "Bakery" (at most [maxInterests], no repeats).
  List<String> get interests => List.unmodifiable(_interests);
  set interests(List<String>? list) {
    _interests.clear();
    _lookLoaded = true;
    for (final s in list ?? const <String>[]) {
      final t = _clean(s, maxInterest);
      if (t.isNotEmpty && !_interests.contains(t) && _interests.length < maxInterests) _interests.add(t);
    }
  }

  /// Base64 JPEG, or "" for none.
  String get photo => _photo;
  set photo(String? base64) {
    _photo = base64 == null || base64.length > maxPhoto ? '' : base64;
    _lookLoaded = true;
  }

  /// Nothing filled in yet.
  bool get isEmpty => _name.isEmpty && _phone.isEmpty && _area.isEmpty && _address.isEmpty;

  /// "House 12, Street 4, Model Town" + area + city, for the order's delivery line ("" when unknown).
  String deliveryLine() {
    final sb = StringBuffer(_address);
    if (_area.isNotEmpty && !_address.toLowerCase().contains(_area.toLowerCase())) {
      if (sb.isNotEmpty) sb.write(', ');
      sb.write(_area);
    }
    final city = cityName;
    if (city != null && city.isNotEmpty && sb.isNotEmpty && !sb.toString().toLowerCase().contains(city.toLowerCase())) {
      sb.write(', $city');
    }
    return sb.toString();
  }

  /// The Firestore document (same fields as the Users rule in firestore.rules). Bio, interests
  /// and photo are left out unless they were loaded or set, so a save never wipes them by accident.
  Map<String, dynamic> toMap() => {
        'name': _name,
        'phone': _phone,
        'cityId': cityId,
        'cityName': cityName,
        'area': _area,
        'address': _address,
        if (_lookLoaded) ...{
          'bio': _bio,
          'interests': List<String>.of(_interests),
          'photo': _photo,
        },
      };

  static UserProfile fromMap(Map<String, dynamic>? m) {
    final p = UserProfile();
    if (m == null) return p;
    p.name = _str(m['name']);
    p.phone = _str(m['phone']);
    p.cityId = m['cityId'] is String ? m['cityId'] as String : null;
    p.cityName = m['cityName'] is String ? m['cityName'] as String : null;
    p.area = _str(m['area']);
    p.address = _str(m['address']);
    p.bio = _str(m['bio']);
    final list = m['interests'];
    p.interests = list is List ? [for (final o in list) if (o is String) o] : const [];
    p.photo = _str(m['photo']);
    return p;
  }

  static String _str(Object? o) => o is String ? o : '';

  static String _clean(String? s, int max) {
    if (s == null) return '';
    final t = s.trim();
    return t.length > max ? t.substring(0, max) : t;
  }

  /// Up to two capital letters from the name ("Ali Raza" → "AR"), "" when none.
  static String initials(String? name) {
    if (name == null) return '';
    final sb = StringBuffer();
    for (final part in name.trim().split(RegExp(r'\s+'))) {
      if (part.isEmpty || sb.length >= 2) continue;
      final first = part[0];
      if (first.toUpperCase() != first.toLowerCase()) sb.write(first.toUpperCase());
    }
    return sb.toString();
  }
}

/// A saved restaurant or rider ("Users/{uid}/Favorites/{type}_{itemId}").
class Favorite {
  const Favorite({required this.type, required this.itemId, this.name = '', this.subtitle = '', this.restaurantId});

  static const typeRestaurant = 'restaurant';
  static const typeRider = 'rider';
  static const typeDish = 'dish';

  final String type;
  final String itemId;
  final String name;
  final String subtitle;

  /// The restaurant of a saved dish; null for a restaurant or rider.
  final String? restaurantId;

  bool get isRider => type == typeRider;
  bool get isDish => type == typeDish;

  /// The document id the rules require: type + "_" + itemId.
  static String docId(String type, String itemId) => '${type}_$itemId';

  /// The Firestore document (savedAt is added by the repository). Names are cut to the rules' 200.
  static Map<String, dynamic> toMap(
    String type,
    String itemId,
    String? name,
    String? subtitle, {
    String? restaurantId,
  }) => {
        'type': type,
        'itemId': itemId,
        'name': _cut(name, 200),
        'subtitle': _cut(subtitle, 200),
        if (type == typeDish) 'restaurantId': ?restaurantId,
      };

  static Favorite? fromMap(Map<String, dynamic>? m) {
    if (m == null) return null;
    final type = m['type'];
    final itemId = m['itemId'];
    if (type is! String || itemId is! String) return null;
    return Favorite(
      type: type,
      itemId: itemId,
      name: m['name'] is String ? m['name'] as String : '',
      subtitle: m['subtitle'] is String ? m['subtitle'] as String : '',
      restaurantId: m['restaurantId'] is String ? m['restaurantId'] as String : null,
    );
  }

  static String _cut(String? s, int max) {
    final t = (s ?? '').trim();
    return t.length > max ? t.substring(0, max) : t;
  }
}

/// One order the customer sent on WhatsApp ("Users/{uid}/Orders"). The app never knows whether
/// the restaurant accepted it: this is just what was sent, so they can see it again.
class PastOrder {
  PastOrder({
    required this.orderId,
    this.restaurantId,
    this.restaurantName = '',
    List<String>? lines,
    this.total = 0,
    this.sentAt,
  }) : lines = lines ?? [];

  /// Most dishes kept per order (same limit as firestore.rules).
  static const maxLines = 60;

  final String orderId;
  final String? restaurantId;
  final String restaurantName;
  final List<String> lines;
  final double total;
  final DateTime? sentAt;

  /// "Chicken Biryani x 2, Raita x 1".
  String get summary => lines.join(', ');

  /// The Firestore document for a cart that was just sent (sentAt is added by the repository).
  static Map<String, dynamic> toMap({
    required String restaurantId,
    String? restaurantName,
    required List<({String name, int quantity})> cartLines,
    required double total,
  }) =>
      {
        'restaurantId': restaurantId,
        'restaurantName': restaurantName ?? '',
        'lines': [for (final l in cartLines.take(maxLines)) '${l.name} x ${l.quantity}'],
        'total': total,
      };

  static PastOrder fromMap(String id, Map<String, dynamic>? m) {
    if (m == null) return PastOrder(orderId: id);
    final t = m['sentAt'];
    final lines = m['lines'];
    return PastOrder(
      orderId: id,
      restaurantId: m['restaurantId'] is String ? m['restaurantId'] as String : null,
      restaurantName: m['restaurantName'] is String ? m['restaurantName'] as String : '',
      lines: lines is List ? [for (final l in lines) if (l is String) l] : [],
      total: m['total'] is num ? (m['total'] as num).toDouble() : 0,
      sentAt: t is Timestamp ? t.toDate() : (t is DateTime ? t : null),
    );
  }

  /// Newest first; one still being saved (no time yet) on top.
  static void sort(List<PastOrder> orders) {
    int ms(PastOrder o) => o.sentAt?.millisecondsSinceEpoch ?? (1 << 53);
    orders.sort((a, b) => ms(b).compareTo(ms(a)));
  }
}

/// Splits the customer's favourites into the Profile tab's grids: restaurants, bakeries and riders.
class ProfileGrid {
  ProfileGrid._();

  static const tabRestaurants = 0;
  static const tabBakeries = 1;
  static const tabRiders = 2;

  /// Category words that put a place under "Bakeries" (bakeries, sweets, desserts, cafés).
  static const _bakeryWords = ['bakery', 'bakers', 'cake', 'dessert', 'sweet', 'ice cream', 'cafe', 'café', 'coffee'];

  static bool isBakery(String? category) {
    if (category == null) return false;
    final c = category.toLowerCase();
    return _bakeryWords.any(c.contains);
  }

  /// The tiles for one tab, in the favourites' order.
  static List<ProfileTile> tiles(List<Favorite> favorites, Map<String, Restaurant> restaurantsById, int tab) {
    final out = <ProfileTile>[];
    for (final f in favorites) {
      if (f.type == Favorite.typeRider) {
        if (tab == tabRiders) out.add(ProfileTile(f, null));
        continue;
      }
      if (f.type != Favorite.typeRestaurant) continue;
      final r = restaurantsById[f.itemId];
      final bakery = r != null && isBakery(r.category);
      if ((tab == tabBakeries && bakery) || (tab == tabRestaurants && !bakery)) out.add(ProfileTile(f, r));
    }
    return out;
  }
}

/// One grid tile: the saved item and, for restaurants still listed, its full details.
class ProfileTile {
  const ProfileTile(this.favorite, this.restaurant);

  final Favorite favorite;
  final Restaurant? restaurant;

  String get name => restaurant?.restaurantName ?? favorite.name;

  String get subtitle {
    final c = restaurant?.category;
    return c != null && c.isNotEmpty ? c : favorite.subtitle;
  }
}
