import 'dart:math';

import '../l10n/app_language.dart';
import '../models/models.dart';
import 'formatters.dart';
import 'opening_hours.dart';
import 'restaurant_search.dart';

/// Where a button under the robot's answer leads.
enum BotAction { restaurants, deals, orders, riders, map, registerRestaurant, registerRider, contact }

/// What the robot says, with the dishes and restaurants it found and where to go next.
class BotReply {
  const BotReply(this.text, {this.dishes = const [], this.places = const [], this.actions = const []});

  final String text;
  final List<MenuItem> dishes;
  final List<Restaurant> places;
  final List<BotAction> actions;
}

/// Cart Bot: answers in English, Urdu and Roman Urdu from the menus and restaurants already in the
/// app. It works on the phone (nothing is sent anywhere) and only says what the app knows. The
/// Android app's HelperBot follows the same rules.
class HelperBot {
  HelperBot._();

  static const maxDishes = 8, maxPlaces = 6;

  static BotReply greeting() =>
      BotReply(tr('Hi! I’m Cart Bot. Ask me for a dish, a price, open restaurants, deals or your order.'));

  /// Questions to tap instead of typing.
  static List<String> suggestions() => [
    tr('What should I eat?'),
    tr('Burgers under 500'),
    tr('What’s open now?'),
    tr('Any deals?'),
    tr('Where is my order?'),
    tr('How do I order?'),
  ];

  // Whole words, or word starts for longer ones (see _any).
  static const _track = [
    'track',
    'where',
    'status',
    'kahan',
    'kidhar',
    'kab',
    'my',
    'mera',
    'meri',
    'کہاں',
    'میرا',
    'کب',
  ];
  static const _order = ['order', 'orders', 'آرڈر', 'آرڈرز'];
  static const _how = ['how', 'kaise', 'kese', 'kaisay', 'tareeqa', 'کیسے', 'طریقہ'];
  static const _cancel = ['cancel', 'mansookh', 'کینسل', 'منسوخ'];
  static const _pay = ['pay', 'payment', 'cash', 'easypaisa', 'jazzcash', 'card', 'paisay', 'ادائیگی', 'پیسے', 'کیش'];
  static const _deals = [
    'deal',
    'deals',
    'offer',
    'offers',
    'discount',
    'sale',
    'promo',
    'ڈیل',
    'ڈیلز',
    'آفر',
    'رعایت',
  ];
  static const _rider = ['rider', 'riders', 'رائیڈر', 'رائیڈرز'];
  static const _join = [
    'register',
    'join',
    'become',
    'add',
    'list',
    'banna',
    'banna',
    'shamil',
    'رجسٹر',
    'بننا',
    'شامل',
  ];
  static const _restaurant = ['restaurant', 'restaurants', 'hotel', 'ریسٹورنٹ', 'ریسٹورنٹس', 'ہوٹل'];
  static const _contact = [
    'contact',
    'support',
    'complaint',
    'email',
    'problem',
    'madad',
    'shikayat',
    'رابطہ',
    'شکایت',
    'مدد',
  ];
  static const _open = ['open', 'khula', 'khule', 'khulay', 'کھلا', 'کھلے', 'کھلی'];
  static const _delivery = ['delivery', 'deliver', 'delivers', 'ڈیلیوری'];
  static const _map = ['map', 'nearby', 'near', 'qareeb', 'نقشہ', 'قریب'];
  static const _cheap = ['cheap', 'cheapest', 'lowest', 'budget', 'sasta', 'saste', 'sasti', 'سستا', 'سستے', 'سستی'];
  static const _suggest = [
    'suggest',
    'suggestion',
    'recommend',
    'hungry',
    'surprise',
    'best',
    'popular',
    'eat',
    'khaun',
    'khaon',
    'khana',
    'bhook', //
    'کھاؤں', 'کھانا', 'بھوک', 'مشورہ',
  ];
  static const _hello = ['hi', 'hello', 'hey', 'salam', 'assalam', 'aoa', 'help', 'سلام', 'ہیلو'];
  static const _thanks = ['thanks', 'thank', 'shukriya', 'ok', 'okay', 'bye', 'شکریہ'];

  /// Words that say nothing about the dish itself.
  static const _filler = {
    'a',
    'an',
    'the',
    'i',
    'me',
    'we',
    'you',
    'is',
    'are',
    'am',
    'do',
    'does',
    'can',
    'want',
    'need',
    'show',
    'find',
    'get', //
    'give',
    'tell',
    'please',
    'plz',
    'any',
    'some',
    'for',
    'of',
    'in',
    'on',
    'at',
    'to',
    'and',
    'or',
    'with',
    'what',
    'whats', //
    'which',
    'who',
    'there',
    'have',
    'has',
    'price',
    'prices',
    'rate',
    'rates',
    'cost',
    'much',
    'many',
    'how',
    'under',
    'below', //
    'less',
    'than',
    'within',
    'upto',
    'up',
    'max',
    'rs',
    'pkr',
    'rupees',
    'rupee',
    'now',
    'today',
    'good',
    'nice',
    'tasty', //
    'food',
    'dish',
    'dishes',
    'item',
    'items',
    'menu',
    'near',
    'like',
    'should',
    'would',
    'most',
    'my',
    'it',
    'that',
    'this', //
    'mujhe',
    'mujhay',
    'chahiye',
    'chahie',
    'chaiye',
    'hai',
    'hain',
    'ka',
    'ki',
    'ke',
    'ko',
    'se',
    'kam',
    'tak',
    'kya',
    'koi', //
    'kitne',
    'kitna',
    'kitni',
    'dikhao',
    'batao',
    'wala',
    'wali',
    'wale',
    'mein',
    'main',
    'aur',
    'kahan',
    'milega',
    'milta', //
    'مجھے',
    'چاہیے',
    'ہے',
    'ہیں',
    'کا',
    'کی',
    'کے',
    'کو',
    'سے',
    'کم',
    'تک',
    'کیا',
    'کوئی',
    'میں',
    'اور',
    'کتنے',
    'کتنا', //
    'کتنی', 'دکھاؤ', 'بتاؤ', 'قیمت', 'روپے', 'والا', 'والی', 'کون',
  };

  /// Dishes as people type them → the word on the menus.
  static const _sameAs = {
    'برگر': 'burger', 'برگرز': 'burger', 'پیزا': 'pizza', 'پزا': 'pizza', 'بریانی': 'biryani', 'پلاؤ': 'pulao', //
    'کڑاہی': 'karahi', 'کباب': 'kabab', 'تکہ': 'tikka', 'بوٹی': 'boti', 'شوارما': 'shawarma', 'رول': 'roll', //
    'سینڈوچ': 'sandwich', 'فرائز': 'fries', 'زنگر': 'zinger', 'بروسٹ': 'broast', 'چکن': 'chicken', 'بیف': 'beef', //
    'مٹن': 'mutton',
    'مچھلی': 'fish',
    'چائے': 'chai',
    'کافی': 'coffee',
    'لسی': 'lassi',
    'بوتل': 'drink',
    'روٹی': 'roti', //
    'نان': 'naan',
    'دال': 'daal',
    'نہاری': 'nihari',
    'پائے': 'paye',
    'ساگ': 'saag',
    'سموسہ': 'samosa',
    'سموسے': 'samosa', //
    'کیک': 'cake',
    'کھیر': 'kheer',
    'سوپ': 'soup',
    'پاستا': 'pasta',
    'سلاد': 'salad',
    'رائتہ': 'raita',
    'مٹھائی': 'mithai', //
    'burgers': 'burger', 'pizzas': 'pizza', 'rolls': 'roll', 'wraps': 'roll', 'wrap': 'roll', 'kababs': 'kabab', //
    'kebab': 'kabab',
    'kebabs': 'kabab',
    'karhai': 'karahi',
    'kadai': 'karahi',
    'biryaani': 'biryani',
    'briyani': 'biryani', //
    'shwarma': 'shawarma',
    'shawerma': 'shawarma',
    'sandwiches': 'sandwich',
    'wings': 'wing',
    'cakes': 'cake',
    'dal': 'daal', //
    'drinks': 'drink', 'coke': 'drink', 'pepsi': 'drink', 'machli': 'fish', 'samosas': 'samosa', 'samosay': 'samosa', //
    'samose': 'samosa', 'nan': 'naan', 'fry': 'fries', 'noodles': 'chowmein', 'soups': 'soup', 'chaye': 'chai',
  };

  static final _apart = RegExp(r'[^\p{L}\p{M}\p{N}]+', unicode: true);

  static List<String> _words(String text) => [
    for (final w in _latinDigits(text.toLowerCase().replaceAll(RegExp('[’\']'), '')).split(_apart))
      if (w.isNotEmpty) w,
  ];

  /// ۵۰۰ → 500.
  static String _latinDigits(String s) => String.fromCharCodes([
    for (final c in s.runes)
      if (c >= 0x6F0 && c <= 0x6F9) c - 0x6F0 + 0x30 else if (c >= 0x660 && c <= 0x669) c - 0x660 + 0x30 else c,
  ]);

  static bool _any(List<String> words, List<String> wanted) => words.any(wanted.contains);

  /// "under 500", "500 tak": the most the person wants to pay, or null.
  static int? _budget(List<String> words) {
    for (final w in words) {
      final n = int.tryParse(w.replaceFirst(RegExp(r'^(rs|pkr)'), ''));
      if (n != null && n >= 50 && n <= 50000) return n;
    }
    return null;
  }

  /// Answers [question] from [restaurants] (the user's city) and all [dishes]. [seed] varies "What
  /// should I eat?" from one time to the next.
  static BotReply answer(
    String question, {
    required List<Restaurant> restaurants,
    required List<MenuItem> dishes,
    required DateTime now,
    int seed = 0,
  }) {
    final words = _words(question);
    if (words.isEmpty) return greeting();
    bool has(List<String> wanted) => _any(words, wanted);

    // ---- How the app works ----
    if (has(_cancel)) {
      return BotReply(
        tr('To cancel, call or WhatsApp the restaurant as soon as you can. Your order has their number.'),
        actions: const [BotAction.orders],
      );
    }
    if (has(_order) && has(_how) && !words.contains('track')) {
      return BotReply(
        tr(
          'Open a restaurant, tap + on the dishes you want, then open your cart and send the order. '
          'The restaurant confirms it with you.',
        ),
        actions: const [BotAction.restaurants],
      );
    }
    if (has(_order) && has(_track)) {
      return BotReply(
        tr('Your orders are here, with what the restaurant said last.'),
        actions: const [BotAction.orders],
      );
    }
    if (has(_pay)) {
      return BotReply(
        tr('You pay the restaurant directly; the app takes no payment. Ask them which ways to pay they accept.'),
      );
    }
    if (has(_join) && has(_rider)) {
      return BotReply(tr('You can register as a delivery rider here.'), actions: const [BotAction.registerRider]);
    }
    if (has(_join) && has(_restaurant)) {
      return BotReply(tr('You can list your restaurant for free here.'), actions: const [BotAction.registerRestaurant]);
    }
    if (has(_rider)) {
      return BotReply(
        tr('These are the riders in your city. You call or WhatsApp them yourself.'),
        actions: const [BotAction.riders],
      );
    }
    if (has(_deals)) {
      return BotReply(tr('See the latest deals from restaurants here.'), actions: const [BotAction.deals]);
    }
    if (has(_contact)) {
      return BotReply(
        tr('For help with the app, write to cityfoodcart@gmail.com. For an order, call the restaurant.'),
        actions: const [BotAction.contact, BotAction.orders],
      );
    }

    // ---- Food ----
    final budget = _budget(words);
    final cheap = has(_cheap);
    final byId = {for (final r in restaurants) r.restaurantId: r};
    final menu = [
      for (final d in dishes)
        if (d.isAvailable && d.price > 0 && (d.itemName ?? '').trim().isNotEmpty && byId.containsKey(d.restaurantId)) d,
    ];
    bool affordable(MenuItem d) => budget == null || d.price <= budget;
    final control = {
      ..._open,
      ..._delivery,
      ..._map,
      ..._cheap,
      ..._suggest,
      ..._hello,
      ..._thanks,
      ..._restaurant,
      ..._order,
    };
    final wanted = [
      for (final w in words)
        if (!_filler.contains(w) &&
            !control.contains(w) &&
            int.tryParse(w) == null &&
            !RegExp(r'^(rs|pkr)\d+$').hasMatch(w))
          _sameAs[w] ?? w,
    ];

    if (wanted.isNotEmpty) {
      final named = _byName(restaurants, wanted);
      if (named.isNotEmpty) {
        return BotReply(
          named.length == 1
              ? _about(named.first, now)
              : trf('I found {n} restaurants with that name.', {'n': named.length}),
          places: named.take(maxPlaces).toList(),
        );
      }
      int hits(MenuItem d) {
        final name = d.itemName!.toLowerCase(), section = (d.category ?? '').toLowerCase();
        return wanted.where((w) => name.contains(w) || (w.length > 3 && section.contains(w))).length;
      }

      final found = [
        for (final d in menu)
          if (hits(d) == wanted.length) d,
      ];
      // Nothing has every word: the dishes that have most of them.
      if (found.isEmpty) {
        final most = menu.fold(0, (m, d) => max(m, hits(d)));
        if (most > 0) found.addAll(menu.where((d) => hits(d) == most));
      }
      if (found.isNotEmpty) {
        found.sort(_cheapestFirst);
        final fits = found.where(affordable).toList();
        if (fits.isEmpty) {
          return BotReply(
            trf('Nothing like that under {price}. The cheapest is {dish} for {least}.', {
              'price': Formatters.pkr(budget!.toDouble()),
              'dish': found.first.itemName,
              'least': Formatters.pkr(found.first.price),
            }),
            dishes: found.take(3).toList(),
          );
        }
        return BotReply(
          budget != null
              ? trf('Here’s what I found under {price}, cheapest first.', {'price': Formatters.pkr(budget.toDouble())})
              : tr('Here’s what I found, cheapest first.'),
          dishes: _spread(fits),
        );
      }
      final places = RestaurantSearch.find(restaurants, const [], wanted.join(' '));
      if (places.isNotEmpty) {
        return BotReply(tr('These restaurants match.'), places: places.take(maxPlaces).toList());
      }
      if (!has(_open) && !has(_delivery) && !has(_map) && !has(_suggest) && !cheap && budget == null && !has(_hello)) {
        return BotReply(
          tr('I couldn’t find that on the menus in your city. Try a dish like “burger”, or one of these:'),
          actions: const [BotAction.restaurants],
        );
      }
    }

    // ---- Restaurants ----
    if (has(_open)) {
      final open = [
        for (final r in restaurants)
          if (r.acceptingOrders && OpeningHours.isOpenAt(r.openingTime, r.closingTime, now) == true) r,
      ];
      return open.isEmpty
          ? BotReply(tr('No restaurant shows as open right now.'), actions: const [BotAction.restaurants])
          : BotReply(
              trn(open.length, '1 restaurant is open right now.', '{n} restaurants are open right now.'),
              places: open.take(maxPlaces).toList(),
              actions: open.length > maxPlaces ? const [BotAction.restaurants] : const [],
            );
    }
    if (has(_delivery)) {
      final deliver = [
        for (final r in restaurants)
          if (r.isDeliveryConfirmed) r,
      ]..sort((a, b) => (a.deliveryCharges ?? 1e9).compareTo(b.deliveryCharges ?? 1e9));
      return deliver.isEmpty
          ? BotReply(
              tr('No restaurant has confirmed delivery yet. Ask them, or pick a rider.'),
              actions: const [BotAction.riders],
            )
          : BotReply(tr('These restaurants say they deliver.'), places: deliver.take(maxPlaces).toList());
    }
    if (has(_map)) return BotReply(tr('See the restaurants around you on the map.'), actions: const [BotAction.map]);

    // ---- "What should I eat?", "something cheap", "under 300" ----
    if (cheap || budget != null || has(_suggest)) {
      final mains = [
        for (final d in menu)
          if (affordable(d) && !_isExtra(d)) d,
      ];
      if (mains.isEmpty) {
        return BotReply(
          budget != null
              ? trf('I found no meal under {price}.', {'price': Formatters.pkr(budget.toDouble())})
              : tr('The menus haven’t loaded yet. Check your internet and ask me again.'),
          actions: const [BotAction.restaurants],
        );
      }
      if (cheap) {
        mains.sort(_cheapestFirst);
        return BotReply(tr('The lowest prices in your city right now:'), dishes: _spread(mains));
      }
      mains.shuffle(Random(seed));
      return BotReply(tr('How about one of these?'), dishes: _spread(mains).take(5).toList());
    }
    if (has(_restaurant)) {
      return BotReply(
        tr('Here are the restaurants in your city.'),
        actions: const [BotAction.restaurants, BotAction.map],
      );
    }
    if (has(_order)) {
      return BotReply(
        tr('Your orders are here, with what the restaurant said last.'),
        actions: const [BotAction.orders],
      );
    }
    if (has(_hello)) return greeting();
    if (has(_thanks)) return BotReply(tr('You’re welcome! Enjoy your food.'));
    return BotReply(
      tr('I’m not sure what you mean. Ask me for a dish, a price, open restaurants, deals or your order.'),
    );
  }

  static int _cheapestFirst(MenuItem a, MenuItem b) {
    final c = a.price.compareTo(b.price);
    return c != 0 ? c : a.itemName!.compareTo(b.itemName!);
  }

  static bool _isExtra(MenuItem d) {
    final s = (d.category ?? '').toLowerCase();
    return const ['drink', 'bread', 'side', 'sauce', 'tea', 'biscuit'].any(s.contains);
  }

  /// At most two dishes per restaurant while others have some too, in the same order.
  static List<MenuItem> _spread(List<MenuItem> sorted) {
    final count = <String?, int>{}, first = <MenuItem>[], rest = <MenuItem>[];
    for (final d in sorted) {
      final n = count[d.restaurantId] = (count[d.restaurantId] ?? 0) + 1;
      (n <= 2 ? first : rest).add(d);
    }
    final picked = {...first.take(maxDishes)};
    for (final d in rest) {
      if (picked.length >= maxDishes) break;
      picked.add(d);
    }
    return sorted.where(picked.contains).toList();
  }

  /// Restaurants whose name has every wanted word as a word of its own ("hfc", "steam cafe").
  static List<Restaurant> _byName(List<Restaurant> restaurants, List<String> wanted) {
    const foods = {
      'pizza',
      'burger',
      'broast',
      'biryani',
      'tikka',
      'bbq',
      'chicken',
      'cake',
      'chai',
      'tea',
      'coffee',
      'karahi',
      'fish',
    };
    if (wanted.every(foods.contains)) return const []; // "pizza" means the dish, not "Pizza Garden"
    return [
      for (final r in restaurants)
        if (wanted.every(_words(r.restaurantName ?? '').contains)) r,
    ];
  }

  /// "HFC · Open now · Main Bazaar".
  static String _about(Restaurant r, DateTime now) {
    final status = OpeningHours.statusAt(r.openingTime, r.closingTime, now);
    return [r.restaurantName!.trim(), ?status?.text, if ((r.area ?? '').trim().isNotEmpty) r.area!.trim()].join(' · ');
  }
}
