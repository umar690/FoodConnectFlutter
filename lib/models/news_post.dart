// News & deals ("News" in Firestore), same fields as the Android app's NewsPost.

import '../l10n/app_language.dart';

/// An announcement or deal shown in News. A post is for one city, or for every city when
/// [cityId] is null. A deal a restaurant owner sent waits hidden until the administrator
/// publishes it.
class NewsPost {
  static const maxTitle = 100;
  static const maxBody = 2000;
  static const minTitle = 3;

  String newsId;
  String title;
  String body;
  String? imageUrl;

  /// null = all cities.
  String? cityId;
  String? cityName;
  bool isPublished;
  DateTime? createdAt;
  String? restaurantId;
  String? restaurantName;
  bool fromOwner;

  NewsPost({
    this.newsId = '',
    String title = '',
    String body = '',
    this.imageUrl,
    this.cityId,
    this.cityName,
    this.isPublished = true,
    this.createdAt,
    this.restaurantId,
    this.restaurantName,
    this.fromOwner = false,
  })  : title = title.trim(),
        body = body.trim();

  /// A deal from a restaurant (shows a "View `restaurant`" button).
  bool get hasRestaurant => (restaurantId ?? '').isNotEmpty;

  factory NewsPost.fromMap(String id, Map<String, dynamic>? m) {
    if (m == null) return NewsPost(newsId: id);
    String? s(String k) => m[k] is String ? m[k] as String : null;
    return NewsPost(
      newsId: id,
      title: s('title') ?? '',
      body: s('body') ?? '',
      imageUrl: s('imageUrl'),
      cityId: s('cityId'),
      cityName: s('cityName'),
      // Missing counts as published (same as Android).
      isPublished: m['isPublished'] != false,
      restaurantId: s('restaurantId'),
      restaurantName: s('restaurantName'),
      fromOwner: m['fromOwner'] == true,
      createdAt: _date(m['createdAt']),
    );
  }

  /// The Firestore document written by the administrator (createdAt/updatedAt are added by
  /// the repository).
  Map<String, dynamic> toMap() => {
        'title': title,
        'body': body,
        'imageUrl': imageUrl,
        'cityId': cityId,
        'cityName': cityName,
        'isPublished': isPublished,
        if (restaurantId != null) ...{
          'restaurantId': restaurantId,
          'restaurantName': restaurantName ?? '',
        },
        if (fromOwner) 'fromOwner': true,
      };

  NewsPost copy() => NewsPost(
        newsId: newsId,
        title: title,
        body: body,
        imageUrl: imageUrl,
        cityId: cityId,
        cityName: cityName,
        isPublished: isPublished,
        createdAt: createdAt,
        restaurantId: restaurantId,
        restaurantName: restaurantName,
        fromOwner: fromOwner,
      );

  static DateTime? _date(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v;
    try {
      return (v as dynamic).toDate() as DateTime; // Firestore Timestamp
    } catch (_) {
      return null;
    }
  }
}

/// Which posts a customer sees: published, for their city or for every city, newest first.
class NewsFeed {
  NewsFeed._();

  /// Most posts News shows.
  static const maxPosts = 50;

  static List<NewsPost> forCity(List<NewsPost> posts, String? cityId) {
    final out = [
      for (final p in posts)
        if (p.isPublished && (p.cityId == null || cityId == null || p.cityId == cityId)) p,
    ];
    sortNewestFirst(out);
    return out.length > maxPosts ? out.sublist(0, maxPosts) : out;
  }

  /// A post being saved right now has no server time yet: it counts as the newest.
  static void sortNewestFirst(List<NewsPost> posts) {
    int t(NewsPost p) => p.createdAt?.millisecondsSinceEpoch ?? (1 << 62);
    posts.sort((a, b) => t(b).compareTo(t(a)));
  }

  /// "Just now", "5 min ago", "3 hours ago", "Yesterday", "4 days ago", or the date.
  static String when(DateTime? at, [DateTime? now]) {
    if (at == null) return tr('Just now');
    final d = (now ?? DateTime.now()).difference(at);
    if (d.inMinutes < 1) return tr('Just now');
    if (d.inHours < 1) return trf('{n} min ago', {'n': d.inMinutes});
    if (d.inDays < 1) return trn(d.inHours, '1 hour ago', '{n} hours ago');
    if (d.inDays == 1) return tr('Yesterday');
    if (d.inDays < 7) return trf('{n} days ago', {'n': d.inDays});
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${at.day} ${tr(months[at.month - 1])} ${at.year}';
  }

  /// "`when` · `city or All cities`".
  static String meta(NewsPost p, [DateTime? now]) =>
      '${when(p.createdAt, now)} · ${(p.cityName ?? '').isEmpty ? tr('All cities') : p.cityName}';
}
