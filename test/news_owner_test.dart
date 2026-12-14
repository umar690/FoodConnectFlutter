import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodconnect_pakistan/models/models.dart';
import 'package:foodconnect_pakistan/models/news_post.dart';
import 'package:foodconnect_pakistan/repositories/news_repository.dart';
import 'package:foodconnect_pakistan/repositories/owner_repository.dart';
import 'package:foodconnect_pakistan/ui/admin_news_screen.dart';
import 'package:foodconnect_pakistan/ui/news_screen.dart';
import 'package:foodconnect_pakistan/ui/owner_screen.dart';
import 'package:foodconnect_pakistan/ui/theme.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('NewsPost', () {
    test('reads the Android document; missing isPublished counts as published', () {
      final p = NewsPost.fromMap('n1', {
        'title': ' Eid deal ',
        'body': 'Half price',
        'cityId': 'hasilpur',
        'cityName': 'Hasilpur',
        'createdAt': DateTime(2026, 1, 2),
        'restaurantId': 'r1',
        'restaurantName': 'Al Madina',
        'fromOwner': true,
      });
      expect(p.title, 'Eid deal');
      expect(p.isPublished, isTrue);
      expect(p.fromOwner, isTrue);
      expect(p.hasRestaurant, isTrue);
      expect(NewsPost.fromMap('x', {'isPublished': false}).isPublished, isFalse);
    });

    test('admin document keeps the owner tag', () {
      final m = NewsPost(title: 'T', body: 'B', restaurantId: 'r1', fromOwner: true).toMap();
      expect(m['restaurantName'], '');
      expect(m['fromOwner'], isTrue);
      expect(NewsPost(title: 'T', body: 'B').toMap().containsKey('fromOwner'), isFalse);
    });
  });

  group('NewsFeed', () {
    final posts = [
      NewsPost(newsId: 'old', cityId: 'hasilpur', createdAt: DateTime(2026, 1, 1)),
      NewsPost(newsId: 'all', createdAt: DateTime(2026, 1, 3)),
      NewsPost(newsId: 'lahore', cityId: 'lahore', createdAt: DateTime(2026, 1, 4)),
      NewsPost(newsId: 'hidden', isPublished: false, createdAt: DateTime(2026, 1, 5)),
      NewsPost(newsId: 'saving'),
    ];

    test('published posts for the city and all cities, newest first', () {
      expect(NewsFeed.forCity(posts, 'hasilpur').map((p) => p.newsId), ['saving', 'all', 'old']);
      expect(NewsFeed.forCity(posts, null).map((p) => p.newsId), ['saving', 'lahore', 'all', 'old']);
    });

    test('relative times', () {
      final now = DateTime(2026, 1, 10, 12);
      expect(NewsFeed.when(null, now), 'Just now');
      expect(NewsFeed.when(now.subtract(const Duration(minutes: 5)), now), '5 min ago');
      expect(NewsFeed.when(now.subtract(const Duration(hours: 3)), now), '3 hours ago');
      expect(NewsFeed.when(now.subtract(const Duration(days: 1)), now), 'Yesterday');
      expect(NewsFeed.when(DateTime(2025, 12, 1), now), '1 Dec 2025');
      expect(NewsFeed.meta(NewsPost(), now), 'Just now · All cities');
    });

    test('admin subtitle tags owner deals waiting for approval', () {
      final p = NewsPost(restaurantName: 'Al Madina', fromOwner: true, isPublished: false, cityName: 'Hasilpur');
      expect(adminNewsSubtitle(p), 'Just now · Hasilpur · 🏷️ From Al Madina · waiting for approval');
      p.isPublished = true;
      expect(adminNewsSubtitle(p), 'Just now · Hasilpur · 🏷️ From Al Madina');
    });
  });

  group('Owner deal', () {
    test('has exactly the fields isOwnerDeal allows, with the restaurant’s city and name', () {
      final r = Restaurant(restaurantId: 'r1', restaurantName: 'Al Madina', cityId: 'hasilpur', cityName: 'Hasilpur');
      final m = NewsRepository.ownerDealMap(r, ' 20% off ', ' Friday only ');
      expect(m.keys.toSet(), {
        'title', 'body', 'cityId', 'cityName', 'isPublished', 'restaurantId', 'restaurantName', 'fromOwner', 'createdAt',
      });
      expect(m['title'], '20% off');
      expect(m['body'], 'Friday only');
      expect(m['isPublished'], isFalse);
      expect(m['fromOwner'], isTrue);
      expect(m['cityName'], 'Hasilpur');
      expect(m['restaurantName'], 'Al Madina');
      expect(m['createdAt'], isA<FieldValue>());
    });
  });

  group('OwnerAccess', () {
    test('emails', () {
      expect(OwnerAccess.normalizeEmail('  Ali@Example.COM '), 'ali@example.com');
      expect(OwnerAccess.isValidEmail('ali@example.com'), isTrue);
      expect(OwnerAccess.isValidEmail('ali@example'), isFalse);
      expect(OwnerAccess.isOwner('ali@example.com', ' ALI@example.com'), isTrue);
      expect(OwnerAccess.isOwner(null, 'ali@example.com'), isFalse);
      expect(OwnerAccess.isValidPassword('12345'), isFalse);
    });

    test('the update only touches fields the rules allow an owner to change', () {
      final keys = OwnerAccess.ownerUpdate(Restaurant(restaurantId: 'r1')).keys;
      expect(keys.every(OwnerAccess.ownerFields.contains), isTrue);
      expect(keys, isNot(contains('approvalStatus')));
      expect(keys, isNot(contains('isFeatured')));
    });

    test('status text', () {
      expect(ownerStatusText(Restaurant(cityName: 'Hasilpur', approvalStatus: 'approved')), 'Hasilpur · Live in the app');
      expect(ownerStatusText(Restaurant()), 'Waiting for approval');
    });
  });

  testWidgets('news card: photo-less post with a View restaurant button', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: Scaffold(
        body: NewsCard(
            post: NewsPost(title: 'Eid deal', body: 'Half price', restaurantId: 'r1', restaurantName: 'Al Madina')),
      ),
    ));
    expect(find.text('Eid deal'), findsOneWidget);
    expect(find.text('View Al Madina'), findsOneWidget);
    expect(find.text('Read more'), findsNothing);
  });

  testWidgets('owner screen without Firebase explains it isn’t available', (tester) async {
    await tester.pumpWidget(MaterialApp(theme: buildTheme(), home: const OwnerScreen()));
    expect(find.text('Owner login isn’t available'), findsOneWidget);
  });
}
