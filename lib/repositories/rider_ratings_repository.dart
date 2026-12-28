import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/models.dart';
import '../utils/rider_ratings.dart';
import '../utils/rider_safety.dart';
import 'backend.dart';
import 'registration_repository.dart';

/// Rider star ratings: read the averages, read this user's own rating, and rate a rider.
class RiderRatingsRepository {
  RiderRatingsRepository._();

  static final instance = RiderRatingsRepository._();

  /// Firestore "in" queries take at most 30 values.
  static const _inLimit = 30;

  CollectionReference<Map<String, dynamic>> get _ratings => Backend.db.collection(RiderRatings.collection);

  /// Average and count per rider id (riders without ratings are left out).
  Future<Map<String, RatingSummary>> summaries(List<String> riderIds) async {
    final ids = riderIds.where((id) => id.isNotEmpty).toList();
    if (ids.isEmpty || !Backend.isConfigured) return {};
    final stars = <String, List<int>>{};
    for (var i = 0; i < ids.length; i += _inLimit) {
      final chunk = ids.sublist(i, i + _inLimit > ids.length ? ids.length : i + _inLimit);
      final snap = await _ratings.where('riderId', whereIn: chunk).get();
      for (final d in snap.docs) {
        final riderId = d.data()['riderId'];
        final s = d.data()['stars'];
        if (riderId is! String || s is! num || !RiderRatings.isValidStars(s.toInt())) continue;
        stars.putIfAbsent(riderId, () => []).add(s.toInt());
      }
    }
    return {for (final e in stars.entries) e.key: RiderRatings.summarize(e.value)!};
  }

  /// This user's rating of the rider (stars 0 = not rated yet).
  Future<RiderReview> myRating(String riderId) async {
    if (!Backend.isConfigured) return RiderReview.none;
    final user = await Backend.withUser();
    final doc = await _ratings.doc(RiderRatings.docId(riderId, user.uid)).get();
    return RiderReview.fromMap(doc.data());
  }

  /// Ratings of a rider that have a written review, newest first.
  Future<List<RiderReview>> reviews(String riderId) async {
    if (!Backend.isConfigured) return const [];
    final snap = await _ratings.where('riderId', isEqualTo: riderId).get();
    final out = [
      for (final d in snap.docs) RiderReview.fromMap(d.data()),
    ].where((r) => r.stars > 0 && r.comment.isNotEmpty).toList();
    int ms(RiderReview r) => r.updatedAt?.millisecondsSinceEpoch ?? 0;
    out.sort((a, b) => ms(b).compareTo(ms(a)));
    return out;
  }

  /// Saves (or replaces) this user's rating of the rider, with an optional short review. The
  /// rules accept only these fields, an int from 1 to 5, and refuse a rider rating their own profile.
  Future<void> rate(String riderId, int stars, {String? comment}) async {
    if (!RiderRatings.isValidStars(stars)) throw ArgumentError('Stars must be 1 to 5');
    if (!Backend.isConfigured) throw NotConfiguredException();
    final user = await Backend.withUser();
    var text = (comment ?? '').trim();
    if (text.length > RiderSafety.maxComment) text = text.substring(0, RiderSafety.maxComment);
    await _ratings.doc(RiderRatings.docId(riderId, user.uid)).set({
      'riderId': riderId,
      'uid': user.uid,
      'stars': stars,
      if (text.isNotEmpty) 'comment': text,
      'updatedAt': Timestamp.now(),
    });
  }
}

/// One rating: stars and an optional short review.
class RiderReview {
  const RiderReview(this.stars, this.comment, this.updatedAt, {this.id = '', this.reply = ''});

  static const none = RiderReview(0, '', null);

  factory RiderReview.fromMap(Map<String, dynamic>? m, {String id = ''}) {
    if (m == null) return none;
    final s = m['stars'];
    final c = m['comment'];
    final at = m['updatedAt'];
    return RiderReview(s is num ? s.toInt() : 0, c is String ? c.trim() : '',
        at is Timestamp ? at.toDate() : (at is DateTime ? at : null),
        id: id, reply: m['reply'] is String ? (m['reply'] as String).trim() : '');
  }

  final int stars;
  final String comment;
  final DateTime? updatedAt;

  /// The document, for the restaurant's answer.
  final String id;

  /// What the restaurant answered, or empty.
  final String reply;
}

/// Remembers the rider the customer last called or WhatsApped, to ask for a rating later.
/// (Same keys as the Android app.)
class RiderContactMemory {
  RiderContactMemory._();

  static const _idKey = 'rate_contact_rider_id';
  static const _nameKey = 'rate_contact_rider_name';
  static const _atKey = 'rate_contact_at';

  /// The customer just called or WhatsApped this rider (not their own profile).
  static Future<void> setLastContacted(DeliveryRider rider) async {
    if (rider.riderId.isEmpty || rider.riderId == MyRegistrations.instance.riderId) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_idKey, rider.riderId);
    await prefs.setString(_nameKey, rider.riderName ?? '');
    await prefs.setInt(_atKey, DateTime.now().millisecondsSinceEpoch);
  }

  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_idKey);
    await prefs.remove(_nameKey);
    await prefs.remove(_atKey);
  }

  /// The rider to ask a rating for, once (cleared when returned); null when there's nothing to ask yet.
  static Future<DeliveryRider?> takeReminder(DateTime now) async {
    final prefs = await SharedPreferences.getInstance();
    final id = prefs.getString(_idKey);
    final at = prefs.getInt(_atKey);
    if (id == null || at == null) return null;
    if (!RiderRatingReminder.shouldRemind(DateTime.fromMillisecondsSinceEpoch(at), now)) return null;
    final rider = DeliveryRider(riderId: id, riderName: prefs.getString(_nameKey) ?? '');
    await clear();
    return rider;
  }
}
