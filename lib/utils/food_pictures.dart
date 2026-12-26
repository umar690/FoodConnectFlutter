/// Which 3D food picture (in assets/food) stands in for a dish, food type or restaurant
/// that has no photo of its own. The Android app's FoodPictures uses the same words and pictures.
class FoodPictures {
  FoodPictures._();

  static const plate = 'plate';

  /// `picture: word, word` per line. The first line with a word found in the text wins, so special
  /// names ("spring roll", "garlic sauce") stand before general ones ("roll", "sauce").
  static const table = '''
hamburger: pizza burger
pizza: pizza
spring_rolls: spring roll
croissant: cream roll
stuffed_flatbread: shawarma, gyro
burrito: roll, wrap
hot_dog: hot dog, hotdog
taco: taco, nacho
sandwich: sandwich, panini
baguette_bread: garlic bread
garlic_sauce: garlic sauce, garlic mayo, mayo
hamburger: burger, slider
french_fries: fries, chips, wedges
poultry_leg: broast, fried chicken, wing, nugget, drumstick, crispy chicken
finger_fish: fish
shrimp: shrimp, prawn, seafood
seekh_kabab: kabab, kebab, kofta, shami
cooked_rice: with rice
tikka_boti: tikka, boti, bbq, b.b.q, bar b q, shashlik, sajji
karahi: karahi, handi, korma, qorma, manchurian, chilli dry, chili dry, black pepper, jalfrezi, gravy, curry
biryani: biryani, pulao, pulav
chowmein: chowmein, chow mein, noodle
cooked_rice: rice
spaghetti: pasta, spaghetti, macaroni, lasagna, italian
soup: soup, shorba, yakhni
nihari: nihari, paye, haleem
daal: daal, channa, chana, lobia
saag: saag, palak
green_salad: salad, sabzi, coleslaw, vegetable
raita: raita, yogurt, yoghurt, dahi
mint_chutney: chutney
red_sauce: ketchup, sauce, dip
samosa: samosa, pakora, snack
croissant: patty, patties, croissant, bakery, puff
cookie: khatai, biscuit, cookie
roti: puri, paratha, roti, chapati
naan: naan, kulcha
baguette_bread: baguette
bread: rusk, bread, toast
brownie: brownie
shortcake: cake, pastry
doughnut: donut, doughnut
gulab_jamun: gulab, jamun, rasgulla
mithai: mithai, barfi, ladoo, sweets
kheer: kheer, firni, custard, pudding, rabri
ice_cream: ice cream, icecream, kulfi, sundae, falooda
shortcake: dessert
lassi: lassi
bubble_tea: shake, cold coffee, iced
cut_of_meat: steak, continental
teacup_without_handle: green tea, kahwa
hot_beverage: tea, chai, coffee, cappuccino, latte, espresso, cafe, café
soda_bottle: 1.5 l, 1 l, 2.25 l, bottle
tropical_drink: margarita, mojito, juice, lemonade
cup_with_straw: drink, cola, pepsi, coke, sprite, 7up
glass_of_milk: milk, water
cooking: breakfast, omelette, egg
takeout_box: chinese
nihari: traditional
karahi: desi, pakistani
french_fries: side, fast food
spring_rolls: starter
''';

  static final List<(String, List<String>)> _rules = [
    for (final line in table.trim().split('\n'))
      (
        line.substring(0, line.indexOf(':')),
        line.substring(line.indexOf(':') + 1).split(',').map((w) => w.trim()).toList(),
      ),
  ];

  /// Every picture that can be shown, for checking that its file is there.
  static Set<String> get all => {plate, for (final r in _rules) r.$1};

  static String? _find(String? text) {
    if (text == null) return null;
    final t = text.toLowerCase();
    for (final (picture, words) in _rules) {
      if (words.any((w) => _has(t, w))) return picture;
    }
    return null;
  }

  /// Short words must start a word, so "steak" is not tea and "Karahi (Full)" is not a 1 l bottle.
  static bool _has(String text, String word) {
    for (var at = text.indexOf(word); at >= 0; at = text.indexOf(word, at + 1)) {
      if (word.length > 4 || at == 0 || !_letter.hasMatch(text[at - 1])) return true;
    }
    return false;
  }

  static final _letter = RegExp('[a-z0-9.]');

  /// By the dish's name first, then its menu section.
  static String forDish(String? name, String? section) => _find(name) ?? _find(section) ?? plate;

  static String forCategory(String? name) => _find(name) ?? plate;

  /// Uses the first food type: "Pizza / Fast Food" → pizza.
  static String forRestaurant(String? categories) => forCategory(categories?.split(RegExp('[/,]')).first);
}
