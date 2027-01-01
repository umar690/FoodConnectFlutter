// Data models. Field names match the Firestore documents written by the Android (Java) app,
// so both apps read and write the same data.

DateTime? _date(dynamic v) {
  if (v == null) return null;
  if (v is DateTime) return v;
  // Firestore Timestamp (cloud_firestore) without importing it here: it has toDate().
  try {
    return (v as dynamic).toDate() as DateTime;
  } catch (_) {
    return null;
  }
}

double _double(dynamic v, [double fallback = 0]) => v is num ? v.toDouble() : fallback;
double? _doubleOrNull(dynamic v) => v is num ? v.toDouble() : null;
String? _str(dynamic v) => v is String ? v : null;
bool _bool(dynamic v, [bool fallback = false]) => v is bool ? v : fallback;

class Restaurant {
  static const statusPending = 'pending';
  static const statusApproved = 'approved';
  static const statusRejected = 'rejected';

  String restaurantId;
  String? restaurantName;
  String? ownerName;
  String? cityId;
  String? cityName;
  String? area;
  String? address;
  String? category;
  String? description;
  String? phoneNumber;
  String? whatsappNumber;
  String? openingTime;
  String? closingTime;
  bool? deliveryAvailable;
  double? deliveryCharges;

  /// The least the dishes must cost for a delivery, or null when any order is fine.
  double? minOrderAmount;

  /// Delivery charges by distance, nearest first; empty for one charge everywhere ([deliveryCharges]).
  List<DeliveryTier> deliveryTiers;
  String? logoUrl;
  String? coverImageUrl;
  double latitude;
  double longitude;
  String approvalStatus;
  bool isFeatured;
  bool menuIsSample;
  String? ownerUid;

  /// Whether the restaurant has an owner login (read only: never written back by the app), so it
  /// can confirm orders in the app.
  bool hasOwnerLogin;

  /// False when the owner switched "Taking orders" off (missing = taking orders). Read only here:
  /// the owner screen saves it on its own.
  bool acceptingOrders;

  /// Holiday closing: closed from the first time until the second (the morning it opens again), or
  /// both null. Read only here: its own screen saves them.
  DateTime? closedFrom;
  DateTime? closedUntil;

  /// The reward card the owner offers (see RewardPlan): this many delivered orders give this much
  /// off one order. Read only here: its own screen saves it.
  int? rewardOrders;
  int? rewardPercent;
  double? rewardMax;
  DateTime? createdAt;

  /// Where the listing came from: null (registered/admin) or [MapPlacesParser.sourceOsm].
  String? source;

  Restaurant({
    this.restaurantId = '',
    this.restaurantName,
    this.ownerName,
    this.cityId,
    this.cityName,
    this.area,
    this.address,
    this.category,
    this.description,
    this.phoneNumber,
    this.whatsappNumber,
    this.openingTime,
    this.closingTime,
    this.deliveryAvailable,
    this.deliveryCharges,
    this.minOrderAmount,
    this.deliveryTiers = const [],
    this.logoUrl,
    this.coverImageUrl,
    this.latitude = 0,
    this.longitude = 0,
    this.approvalStatus = statusPending,
    this.isFeatured = false,
    this.menuIsSample = false,
    this.ownerUid,
    this.hasOwnerLogin = false,
    this.acceptingOrders = true,
    this.closedFrom,
    this.closedUntil,
    this.rewardOrders,
    this.rewardPercent,
    this.rewardMax,
    this.createdAt,
    this.source,
  });

  bool get hasLocation => latitude != 0 || longitude != 0;

  /// Closed for a holiday at [t].
  bool closedAt(DateTime t) {
    final from = closedFrom, until = closedUntil;
    return from != null && until != null && !t.isBefore(from) && t.isBefore(until);
  }

  /// Orders can be sent at [t]: the owner takes orders and it isn't a holiday.
  bool takesOrdersAt(DateTime t) => acceptingOrders && !closedAt(t);

  bool get hasWhatsapp => (whatsappNumber ?? '').trim().isNotEmpty;

  /// Only when the restaurant itself said it delivers (null means it hasn't said).
  bool get isDeliveryConfirmed => deliveryAvailable == true;

  /// How much more a delivery order of [subtotal] needs (0 = enough). Not asked of pick-ups.
  double missingForDelivery(double subtotal) {
    final least = isDeliveryConfirmed ? minOrderAmount ?? 0 : 0;
    return subtotal >= least ? 0 : least - subtotal;
  }

  factory Restaurant.fromMap(String id, Map<String, dynamic> m) => Restaurant(
    restaurantId: id,
    restaurantName: _str(m['restaurantName']),
    ownerName: _str(m['ownerName']),
    cityId: _str(m['cityId']),
    cityName: _str(m['cityName']),
    area: _str(m['area']),
    address: _str(m['address']),
    category: _str(m['category']),
    description: _str(m['description']),
    phoneNumber: _str(m['phoneNumber']),
    whatsappNumber: _str(m['whatsappNumber']),
    openingTime: _str(m['openingTime']),
    closingTime: _str(m['closingTime']),
    deliveryAvailable: m['deliveryAvailable'] is bool ? m['deliveryAvailable'] as bool : null,
    deliveryCharges: _doubleOrNull(m['deliveryCharges']),
    minOrderAmount: _doubleOrNull(m['minOrderAmount']),
    deliveryTiers: DeliveryTier.listFrom(m['deliveryTiers']),
    logoUrl: _str(m['logoUrl']),
    coverImageUrl: _str(m['coverImageUrl']),
    latitude: _double(m['latitude']),
    longitude: _double(m['longitude']),
    approvalStatus: _str(m['approvalStatus']) ?? statusPending,
    isFeatured: _bool(m['isFeatured']),
    menuIsSample: _bool(m['menuIsSample']),
    ownerUid: _str(m['ownerUid']),
    hasOwnerLogin: (_str(m['ownerEmail']) ?? '').trim().isNotEmpty,
    acceptingOrders: m['acceptingOrders'] != false,
    closedFrom: _date(m['closedFrom']),
    closedUntil: _date(m['closedUntil']),
    rewardOrders: _doubleOrNull(m['rewardOrders'])?.toInt(),
    rewardPercent: _doubleOrNull(m['rewardPercent'])?.toInt(),
    rewardMax: _doubleOrNull(m['rewardMax']),
    createdAt: _date(m['createdAt']),
    source: _str(m['source']),
  );

  Map<String, dynamic> toMap() => {
    'restaurantId': restaurantId,
    'restaurantName': restaurantName,
    'ownerName': ownerName,
    'cityId': cityId,
    'cityName': cityName,
    'area': area,
    'address': address,
    'category': category,
    'description': description,
    'phoneNumber': phoneNumber,
    'whatsappNumber': whatsappNumber,
    'openingTime': openingTime,
    'closingTime': closingTime,
    'deliveryAvailable': deliveryAvailable,
    'deliveryCharges': deliveryCharges,
    'minOrderAmount': minOrderAmount,
    'logoUrl': logoUrl,
    'coverImageUrl': coverImageUrl,
    'latitude': latitude,
    'longitude': longitude,
    'approvalStatus': approvalStatus,
    'isFeatured': isFeatured,
    'menuIsSample': menuIsSample,
    'ownerUid': ownerUid,
    'createdAt': createdAt,
    'source': source,
  };
}

/// Up to this many kilometres from the restaurant, a delivery costs [fee].
class DeliveryTier {
  const DeliveryTier(this.km, this.fee);

  static const max = 5;

  final double km;
  final double fee;

  /// The usable entries of a saved list, nearest first.
  static List<DeliveryTier> listFrom(Object? v) {
    final out = <DeliveryTier>[];
    for (final e in v is List ? v : const []) {
      final km = e is Map ? _double(e['km']) : 0.0;
      if (km > 0 && out.length < max) out.add(DeliveryTier(km, _double((e as Map)['fee'])));
    }
    return out..sort((a, b) => a.km.compareTo(b.km));
  }

  Map<String, dynamic> toMap() => {'km': km, 'fee': fee};

  @override
  bool operator ==(Object other) => other is DeliveryTier && other.km == km && other.fee == fee;

  @override
  int get hashCode => Object.hash(km, fee);
}

class City {
  String cityId;
  String cityName;
  String province;
  bool isActive;
  double latitude;
  double longitude;

  City(this.cityId, this.cityName, this.province, this.latitude, this.longitude, {this.isActive = true});

  factory City.fromMap(String id, Map<String, dynamic> m) => City(
    id,
    _str(m['cityName']) ?? id,
    _str(m['province']) ?? '',
    _double(m['latitude']),
    _double(m['longitude']),
    isActive: _bool(m['isActive'], true),
  );

  Map<String, dynamic> toMap() => {
    'cityId': cityId,
    'cityName': cityName,
    'province': province,
    'isActive': isActive,
    'latitude': latitude,
    'longitude': longitude,
  };

  City copy() => City(cityId, cityName, province, latitude, longitude, isActive: isActive);
}

class Category {
  String categoryId;
  String categoryName;
  String? categoryImage;
  bool isActive;

  Category(this.categoryId, this.categoryName, {this.categoryImage, this.isActive = true});

  factory Category.fromMap(String id, Map<String, dynamic> m) => Category(
    id,
    _str(m['categoryName']) ?? id,
    categoryImage: _str(m['categoryImage']),
    isActive: _bool(m['isActive'], true),
  );

  Map<String, dynamic> toMap() => {
    'categoryId': categoryId,
    'categoryName': categoryName,
    'categoryImage': categoryImage,
    'isActive': isActive,
  };

  Category copy() => Category(categoryId, categoryName, categoryImage: categoryImage, isActive: isActive);
}

/// A size of a dish ("Large", with its own price) or an extra ("Extra cheese", added to the price).
class DishOption {
  const DishOption(this.name, this.price);

  static const maxSizes = 6;
  static const maxExtras = 15;
  static const maxName = 30;

  final String name;
  final double price;

  /// The usable entries of a saved list, no more than [max].
  static List<DishOption> listFrom(Object? v, int max) {
    final out = <DishOption>[];
    for (final e in v is List ? v : const []) {
      final name = e is Map ? (_str(e['name']) ?? '').trim() : '';
      if (name.isNotEmpty && out.length < max) out.add(DishOption(name, _double((e as Map)['price'])));
    }
    return out;
  }

  Map<String, dynamic> toMap() => {'name': name, 'price': price};

  @override
  bool operator ==(Object other) => other is DishOption && other.name == name && other.price == price;

  @override
  int get hashCode => Object.hash(name, price);
}

/// A dish in a deal: "2 Zinger Burger".
class DealItem {
  const DealItem(this.name, this.quantity);

  static const max = 12;

  final String name;
  final int quantity;

  static List<DealItem> listFrom(Object? v) {
    final out = <DealItem>[];
    for (final e in v is List ? v : const []) {
      final name = e is Map ? (_str(e['name']) ?? '').trim() : '';
      final n = e is Map ? _double(e['quantity']).round() : 0;
      if (name.isNotEmpty && n > 0 && out.length < max) out.add(DealItem(name, n));
    }
    return out;
  }

  Map<String, dynamic> toMap() => {'name': name, 'quantity': quantity};

  @override
  String toString() => '$quantity $name';
}

class MenuItem {
  String itemId;
  String? restaurantId;
  String? itemName;
  String? description;
  String? category;
  double price;
  String? imageUrl;
  bool isAvailable;

  /// With sizes the customer picks one, and [price] is the lowest of them.
  List<DishOption> sizes;
  List<DishOption> extras;

  /// What it cost before, shown crossed out beside [price]; null without a deal.
  double? oldPrice;

  /// The dishes of a deal sold together at one price; empty for a normal dish.
  List<DealItem> dealItems;

  bool get isDeal => dealItems.isNotEmpty;

  /// "2 Zinger Burger, 1 Fries".
  String get dealText => dealItems.join(', ');

  /// How much less than before, or 0. Not with sizes: each has its own price.
  double get saving => sizes.isEmpty && price > 0 && (oldPrice ?? 0) > price ? oldPrice! - price : 0;

  /// In an order: a deal says what's in it, so the kitchen knows.
  String get orderName => isDeal ? '$itemName ($dealText)' : itemName ?? '';

  /// What the customer picked, "Large, Extra cheese" (only on a copy made by [chosen]; not saved).
  final String choice;

  /// The dish's own name, without the choice.
  final String? _dishName;
  String? get dishName => _dishName ?? itemName;

  bool get hasChoices => sizes.isNotEmpty || extras.isNotEmpty;

  MenuItem({
    this.itemId = '',
    this.restaurantId,
    this.itemName,
    this.description,
    this.category,
    this.price = 0,
    this.imageUrl,
    this.isAvailable = true,
    this.sizes = const [],
    this.extras = const [],
    this.oldPrice,
    this.dealItems = const [],
    this.choice = '',
    this._dishName,
  });

  /// This dish as the customer wants it: "Chicken Pizza (Large, Extra cheese)" at its full price.
  MenuItem chosen({DishOption? size, Iterable<DishOption> extras = const []}) {
    // In menu order, so the same choice is always the same line in the cart.
    final picked = this.extras.where(extras.contains).toList();
    final choice = [?size?.name, for (final e in picked) e.name].join(', ');
    return MenuItem(
      itemId: itemId,
      restaurantId: restaurantId,
      itemName: choice.isEmpty ? itemName : '$itemName ($choice)',
      description: description,
      category: category,
      price: (size?.price ?? price) + picked.fold(0.0, (t, e) => t + e.price),
      imageUrl: imageUrl,
      isAvailable: isAvailable,
      sizes: sizes,
      extras: this.extras,
      choice: choice,
      dishName: itemName,
    );
  }

  factory MenuItem.fromMap(String id, Map<String, dynamic> m) => MenuItem(
    itemId: id,
    restaurantId: _str(m['restaurantId']),
    itemName: _str(m['itemName']),
    description: _str(m['description']),
    category: _str(m['category']),
    price: _double(m['price']),
    imageUrl: _str(m['imageUrl']),
    isAvailable: _bool(m['isAvailable'], true),
    sizes: DishOption.listFrom(m['sizes'], DishOption.maxSizes),
    extras: DishOption.listFrom(m['extras'], DishOption.maxExtras),
    oldPrice: _doubleOrNull(m['oldPrice']),
    dealItems: DealItem.listFrom(m['dealItems']),
  );

  Map<String, dynamic> toMap() => {
    'itemId': itemId,
    'restaurantId': restaurantId,
    'itemName': itemName,
    'description': description,
    'category': category,
    'price': price,
    'imageUrl': imageUrl,
    'isAvailable': isAvailable,
    if (sizes.isNotEmpty) 'sizes': [for (final s in sizes) s.toMap()],
    if (extras.isNotEmpty) 'extras': [for (final e in extras) e.toMap()],
    'oldPrice': ?oldPrice,
    if (dealItems.isNotEmpty) 'dealItems': [for (final d in dealItems) d.toMap()],
  };
}

class DeliveryRider {
  static const vehicleMotorcycle = 'Motorcycle';
  static const vehicleBicycle = 'Bicycle';
  static const vehicleOther = 'Other';

  String riderId;
  String? riderName;
  String? cityId;
  String? cityName;
  List<String> serviceAreas;
  String? phoneNumber;
  String? whatsappNumber;
  String? vehicleType;
  String? workingHours;
  double? deliveryCharges;
  String? profileImage;
  bool isVerified;
  bool isAvailable;
  bool publicContactConsent;
  String? ownerUid;
  bool deactivatedByAdmin;
  DateTime? createdAt;

  /// When the rider tapped Go online (server time); null when offline. Online until midnight
  /// Pakistan time (see RiderOnline).
  DateTime? onlineSince;

  /// Number plate, e.g. "LEB-1234" (shown on the card so customers can check it's the right person).
  String? vehicleNumber;

  /// How many different customers reported this rider (3 hides them until an admin checks).
  int reportCount;

  /// When an administrator verified the rider ("Verified since").
  DateTime? verifiedAt;

  /// An administrator compared the CNIC photos and selfie with the rider ("ID checked").
  bool idChecked;

  DeliveryRider({
    this.riderId = '',
    this.riderName,
    this.cityId,
    this.cityName,
    List<String>? serviceAreas,
    this.phoneNumber,
    this.whatsappNumber,
    this.vehicleType,
    this.workingHours,
    this.deliveryCharges,
    this.profileImage,
    this.isVerified = false,
    this.isAvailable = true,
    this.publicContactConsent = false,
    this.ownerUid,
    this.deactivatedByAdmin = false,
    this.createdAt,
    this.onlineSince,
    this.vehicleNumber,
    this.reportCount = 0,
    this.verifiedAt,
    this.idChecked = false,
  }) : serviceAreas = serviceAreas ?? [];

  factory DeliveryRider.fromMap(String id, Map<String, dynamic> m) => DeliveryRider(
    riderId: id,
    riderName: _str(m['riderName']),
    cityId: _str(m['cityId']),
    cityName: _str(m['cityName']),
    serviceAreas: (m['serviceAreas'] is List) ? (m['serviceAreas'] as List).whereType<String>().toList() : <String>[],
    phoneNumber: _str(m['phoneNumber']),
    whatsappNumber: _str(m['whatsappNumber']),
    vehicleType: _str(m['vehicleType']),
    workingHours: _str(m['workingHours']),
    deliveryCharges: _doubleOrNull(m['deliveryCharges']),
    profileImage: _str(m['profileImage']),
    isVerified: _bool(m['isVerified']),
    isAvailable: _bool(m['isAvailable'], true),
    publicContactConsent: _bool(m['publicContactConsent']),
    ownerUid: _str(m['ownerUid']),
    deactivatedByAdmin: _bool(m['deactivatedByAdmin']),
    createdAt: _date(m['createdAt']),
    onlineSince: _date(m['onlineSince']),
    vehicleNumber: _str(m['vehicleNumber']),
    reportCount: m['reportCount'] is num ? (m['reportCount'] as num).toInt() : 0,
    verifiedAt: _date(m['verifiedAt']),
    idChecked: _bool(m['idChecked']),
  );

  Map<String, dynamic> toMap() => {
    'riderId': riderId,
    'riderName': riderName,
    'cityId': cityId,
    'cityName': cityName,
    'serviceAreas': serviceAreas,
    'phoneNumber': phoneNumber,
    'whatsappNumber': whatsappNumber,
    'vehicleType': vehicleType,
    'workingHours': workingHours,
    'deliveryCharges': deliveryCharges,
    'profileImage': profileImage,
    'isVerified': isVerified,
    'isAvailable': isAvailable,
    'publicContactConsent': publicContactConsent,
    'ownerUid': ownerUid,
    'deactivatedByAdmin': deactivatedByAdmin,
    'createdAt': createdAt,
    if (onlineSince != null) 'onlineSince': onlineSince,
    'vehicleNumber': vehicleNumber,
    'reportCount': reportCount,
    'verifiedAt': verifiedAt,
    'idChecked': idChecked,
  };
}

/// A dish offered by several restaurants (Popular Food Items).
class DishSummary {
  final String name;
  final String? section;
  final int restaurantCount;
  final double minPrice;
  final double maxPrice;
  final bool estimated;

  const DishSummary(this.name, this.section, this.restaurantCount, this.minPrice, this.maxPrice, this.estimated);
}
