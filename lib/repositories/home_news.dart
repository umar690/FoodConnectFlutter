import 'package:flutter/foundation.dart';

import '../models/news_post.dart';
import 'news_repository.dart';

/// The published news and deals shown on Home, for the city last asked for.
class HomeNews extends ChangeNotifier {
  HomeNews._();
  static final instance = HomeNews._();

  List<NewsPost> posts = const [];
  String? _city;
  bool _asked = false;

  /// Announcements (and administrator deals), for the sliding banner.
  List<NewsPost> get announcements => [
    for (final p in posts)
      if (!p.hasRestaurant) p,
  ];

  /// Deals from restaurants, for the tall cards.
  List<NewsPost> get deals => [
    for (final p in posts)
      if (p.hasRestaurant) p,
  ];

  /// Loads the posts of [cityId] once; again when the city changes or with [refresh].
  Future<void> want(String? cityId, {bool refresh = false}) async {
    if (_asked && _city == cityId && !refresh) return;
    if (_city != cityId) posts = const [];
    _asked = true;
    _city = cityId;
    List<NewsPost> found;
    try {
      found = await NewsRepository.instance.news(cityId);
    } catch (e) {
      debugPrint('Home news: $e'); // offline or not connected: Home shows its own banners
      return;
    }
    if (_city != cityId) return; // the city changed meanwhile
    posts = found;
    notifyListeners();
  }
}
