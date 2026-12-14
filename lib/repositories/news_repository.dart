import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import '../models/news_post.dart';
import 'backend.dart';
import 'owner_repository.dart' show PhotoStorage;

/// News posts ("News" in Firestore): public read of published posts, administrator write, and
/// restaurant owners' deals (created hidden, see isOwnerDeal in firestore.rules).
class NewsRepository {
  NewsRepository._();

  static final instance = NewsRepository._();

  static const collection = 'News';

  CollectionReference<Map<String, dynamic>> get _news => Backend.db.collection(collection);

  /// Published posts for the city (and for all cities), newest first.
  Future<List<NewsPost>> news(String? cityId) async {
    if (!Backend.isConfigured) throw NotConfiguredException();
    // Filtered and sorted here, so Firestore needs no extra index.
    final snap = await _news.where('isPublished', isEqualTo: true).get();
    return NewsFeed.forCity(_posts(snap), cityId);
  }

  /// Administrator: every post, including hidden ones, newest first.
  Future<List<NewsPost>> all() async {
    final posts = _posts(await _news.get());
    NewsFeed.sortNewestFirst(posts);
    return posts;
  }

  /// Administrator: creates (empty newsId) or updates a post. A new photo is uploaded first
  /// (Storage path news/...). Returns the post id.
  Future<String> save(NewsPost post, {XFile? newPhoto}) async {
    final isNew = post.newsId.isEmpty;
    final doc = isNew ? _news.doc() : _news.doc(post.newsId);
    if (newPhoto != null) {
      post.imageUrl =
          await PhotoStorage.upload(newPhoto, 'news/${doc.id}-${DateTime.now().millisecondsSinceEpoch}.jpg');
    }
    final m = post.toMap();
    if (isNew) m['createdAt'] = FieldValue.serverTimestamp();
    m['updatedAt'] = FieldValue.serverTimestamp();
    if (isNew) {
      await doc.set(m);
    } else {
      await doc.update(m);
    }
    return doc.id;
  }

  /// Administrator: shows or hides a post.
  Future<void> setPublished(String newsId, bool published) =>
      _news.doc(newsId).update({'isPublished': published, 'updatedAt': FieldValue.serverTimestamp()});

  Future<void> delete(String newsId) => _news.doc(newsId).delete();

  /// The document a restaurant owner's deal is saved as: exactly the fields isOwnerDeal allows,
  /// with the restaurant's own city and name. createdAt is the server time.
  static Map<String, dynamic> ownerDealMap(Restaurant r, String title, String body) => {
        'title': title.trim(),
        'body': body.trim(),
        'cityId': r.cityId,
        'cityName': r.cityName,
        'isPublished': false,
        'restaurantId': r.restaurantId,
        'restaurantName': r.restaurantName,
        'fromOwner': true,
        'createdAt': FieldValue.serverTimestamp(),
      };

  /// Restaurant owner: sends a deal for their approved restaurant. It is saved hidden for the
  /// administrator to check and publish.
  Future<String> submitOwnerDeal(Restaurant r, String title, String body) async {
    final doc = _news.doc();
    await doc.set(ownerDealMap(r, title, body));
    return doc.id;
  }

  static List<NewsPost> _posts(QuerySnapshot<Map<String, dynamic>> snap) =>
      [for (final d in snap.docs) NewsPost.fromMap(d.id, d.data())];
}
