import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/rider_ratings.dart';
import '../utils/rider_safety.dart';
import 'backend.dart';
import 'rider_ratings_repository.dart';

/// Restaurant star ratings and short reviews. Only a customer whose order the restaurant marked
/// delivered can rate it (the Firestore rules check the order), once per login; rating again
/// replaces it. Stored in "RestaurantRatings" as `<restaurantId>_<uid>` (same as the Android app).
class RestaurantRatingsRepository {
  RestaurantRatingsRepository._();

  static final instance = RestaurantRatingsRepository._();

  static const collection = 'RestaurantRatings';

  /// Firestore "in" queries take at most 30 values.
  static const _inLimit = 30;

  static String docId(String restaurantId, String uid) => '${restaurantId}_$uid';

  CollectionReference<Map<String, dynamic>> get _ratings => Backend.db.collection(collection);

  static int? _stars(Map<String, dynamic> m) {
    final s = m['stars'];
    return s is num && RiderRatings.isValidStars(s.toInt()) ? s.toInt() : null;
  }

  /// Average and count per restaurant id (restaurants without ratings are left out).
  Future<Map<String, RatingSummary>> summaries(List<String> restaurantIds) async {
    final ids = restaurantIds.where((id) => id.isNotEmpty).toSet().toList();
    if (ids.isEmpty || !Backend.isConfigured) return {};
    final stars = <String, List<int>>{};
    for (var i = 0; i < ids.length; i += _inLimit) {
      final chunk = ids.sublist(i, i + _inLimit > ids.length ? ids.length : i + _inLimit);
      final snap = await _ratings.where('restaurantId', whereIn: chunk).get();
      for (final d in snap.docs) {
        final id = d.data()['restaurantId'];
        final s = _stars(d.data());
        if (id is! String || s == null) continue;
        stars.putIfAbsent(id, () => []).add(s);
      }
    }
    return {for (final e in stars.entries) e.key: RiderRatings.summarize(e.value)!};
  }

  /// The summary and the written reviews (newest first) of one restaurant.
  Future<({RatingSummary? summary, List<RiderReview> reviews})> details(String restaurantId) async {
    if (!Backend.isConfigured || restaurantId.isEmpty) return (summary: null, reviews: const <RiderReview>[]);
    final snap = await _ratings.where('restaurantId', isEqualTo: restaurantId).get();
    final all = [for (final d in snap.docs) RiderReview.fromMap(d.data(), id: d.id)];
    final reviews = all.where((r) => RiderRatings.isValidStars(r.stars) && r.comment.isNotEmpty).toList();
    int ms(RiderReview r) => r.updatedAt?.millisecondsSinceEpoch ?? 0;
    reviews.sort((a, b) => ms(b).compareTo(ms(a)));
    return (summary: RiderRatings.summarize(all.map((r) => r.stars)), reviews: reviews);
  }

  static const maxReply = 300;

  /// Every rating of the owner's restaurant, newest first, straight from the server.
  Future<List<RiderReview>> all(String restaurantId) async {
    final snap = await _ratings
        .where('restaurantId', isEqualTo: restaurantId)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 20));
    int ms(RiderReview r) => r.updatedAt?.millisecondsSinceEpoch ?? 0;
    return [
      for (final d in snap.docs) RiderReview.fromMap(d.data(), id: d.id),
    ].where((r) => RiderRatings.isValidStars(r.stars)).toList()
      ..sort((a, b) => ms(b).compareTo(ms(a)));
  }

  /// The restaurant's answer to a review; empty takes it away.
  Future<void> reply(String ratingId, String text) {
    var t = text.trim();
    if (t.length > maxReply) t = t.substring(0, maxReply);
    return _ratings.doc(ratingId).update({
      'reply': t.isEmpty ? FieldValue.delete() : t,
      'repliedAt': t.isEmpty ? FieldValue.delete() : FieldValue.serverTimestamp(),
    });
  }

  /// This login's rating of the restaurant (stars 0 = not rated yet).
  Future<RiderReview> myRating(String restaurantId) async {
    if (!Backend.isConfigured) return RiderReview.none;
    final user = await Backend.withUser();
    final doc = await _ratings.doc(docId(restaurantId, user.uid)).get();
    return RiderReview.fromMap(doc.data());
  }

  /// Saves (or replaces) this login's rating, for a delivered order of theirs from this restaurant.
  Future<void> rate(String restaurantId, String orderId, int stars, {String? comment}) async {
    if (!RiderRatings.isValidStars(stars)) throw ArgumentError('Stars must be 1 to 5');
    if (!Backend.isConfigured) throw NotConfiguredException();
    final user = await Backend.withUser();
    var text = (comment ?? '').trim();
    if (text.length > RiderSafety.maxComment) text = text.substring(0, RiderSafety.maxComment);
    await _ratings.doc(docId(restaurantId, user.uid)).set({
      'restaurantId': restaurantId,
      'uid': user.uid,
      'orderId': orderId,
      'stars': stars,
      if (text.isNotEmpty) 'comment': text,
      'updatedAt': Timestamp.now(),
    });
  }
}
