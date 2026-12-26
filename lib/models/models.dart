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
    this.createdAt,
    this.source,
  });

  bool get hasLocation => latitude != 0 || longitude != 0;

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

class MenuItem {
  String itemId;
  String? restaurantId;
  String? itemName;
  String? description;
  String? category;
  double price;
  String? imageUrl;
  bool isAvailable;

  MenuItem({
    this.itemId = '',
    this.restaurantId,
    this.itemName,
    this.description,
    this.category,
    this.price = 0,
    this.imageUrl,
    this.isAvailable = true,
  });

  factory MenuItem.fromMap(String id, Map<String, dynamic> m) => MenuItem(
    itemId: id,
    restaurantId: _str(m['restaurantId']),
    itemName: _str(m['itemName']),
    description: _str(m['description']),
    category: _str(m['category']),
    price: _double(m['price']),
    imageUrl: _str(m['imageUrl']),
    isAvailable: _bool(m['isAvailable'], true),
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
