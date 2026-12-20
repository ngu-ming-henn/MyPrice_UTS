import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/services/budget_planner_service.dart';
import 'package:smartshop/services/sample_data.dart';

Product item(
  String id,
  String category,
  int priceSen, {
  int stock = 10,
  int? saveFoodPriceSen,
  int soldCount = 0,
  String? ingredients,
  List<String> tags = const [],
}) => Product(
  barcode: id,
  name: id,
  category: category,
  priceSen: priceSen,
  stock: stock,
  lowStockThreshold: 5,
  saveFoodPriceSen: saveFoodPriceSen,
  soldCount: soldCount,
  ingredients: ingredients,
  tags: tags,
);

void main() {
  final planner = BudgetPlannerService();

  // Tests from the design document (section 8.1.5)
  test('stays within budget and skips out-of-stock items', () {
    final combos = planner.suggest(
      budgetSen: 1000,
      products: [
        item('nasi', 'Food', 400),
        item('milo', 'Drinks', 300),
        item('kuih', 'Snacks', 150),
        item('mee', 'Food', 500, stock: 0),
      ],
    );
    expect(combos, isNotEmpty);
    for (final c in combos) {
      expect(c.totalSen, lessThanOrEqualTo(1000));
      expect(c.items.map((p) => p.barcode), isNot(contains('mee')));
    }
    // Best suggestion is a full meal: food + drink + snack = RM8.50
    expect(combos.first.items.length, 3);
    expect(combos.first.totalSen, 850);
  });

  test('prefers a Save Food item', () {
    final combos = planner.suggest(
      budgetSen: 150,
      products: [
        item('bun', 'Food', 150),
        item('roti', 'Food', 300, saveFoodPriceSen: 150),
      ],
    );
    expect(combos.first.items.single.barcode, 'roti');
  });

  test("prefers the student's favourite", () {
    final combos = planner.suggest(
      budgetSen: 400,
      products: [item('nasi', 'Food', 400), item('mee', 'Food', 400)],
      myCounts: {'mee': 5},
    );
    expect(combos.first.items.single.barcode, 'mee');
  });

  test('returns nothing when the budget is too small', () {
    final combos = planner.suggest(
      budgetSen: 100,
      products: [item('nasi', 'Food', 400)],
    );
    expect(combos, isEmpty);
  });

  // Extra checks for the app
  test('popular items win for new users', () {
    final combos = planner.suggest(
      budgetSen: 400,
      products: [
        item('nasi', 'Food', 400),
        item('mee', 'Food', 400, soldCount: 300),
      ],
    );
    expect(combos.first.items.single.barcode, 'mee');
  });

  test('at most 3 combos, each starting with a different item', () {
    final combos = planner.suggest(
      budgetSen: 2000,
      products: [
        for (var i = 0; i < 5; i++) item('food$i', 'Food', 300),
        item('milo', 'Drinks', 300),
        item('kuih', 'Snacks', 150),
      ],
    );
    expect(combos.length, 3);
    expect(combos.map((c) => c.items.first.barcode).toSet().length, 3);
  });

  test('ignores Stationery and Others', () {
    final combos = planner.suggest(
      budgetSen: 1000,
      products: [item('pen', 'Stationery', 150), item('tissue', 'Others', 150)],
    );
    expect(combos, isEmpty);
  });

  test('works for any category, e.g. stationery for class', () {
    final combos = planner.suggest(
      budgetSen: 500,
      slots: ['Stationery', 'Others'],
      products: [
        item('pen', 'Stationery', 150),
        item('tissue', 'Others', 150),
        item('nasi', 'Food', 300),
      ],
    );
    expect(combos.first.items.map((p) => p.barcode), ['pen', 'tissue']);
  });

  test('what the student likes goes first', () {
    final combos = planner.suggest(
      budgetSen: 400,
      products: [
        item('Nasi Lemak', 'Food', 400, soldCount: 500),
        item('Maggi Curry Cup', 'Food', 280),
      ],
      wishes: Wishes.parse('I want noodles please'),
    );
    expect(combos.first.items.single.name, 'Maggi Curry Cup');
  });

  test('"no ..." leaves things out, in English or Malay', () {
    final products = [
      item('Curry Puff', 'Food', 150),
      item('Roti Kaya', 'Food', 180),
    ];
    for (final text in ['no spicy', 'tak nak pedas']) {
      final combos = planner.suggest(
        budgetSen: 1000,
        products: products,
        wishes: Wishes.parse(text),
      );
      for (final c in combos) {
        expect(c.items.map((p) => p.name), isNot(contains('Curry Puff')));
      }
    }
  });

  test('"no ..." also checks the ingredients', () {
    final products = [
      item(
        'Instant Noodle Snack',
        'Snacks',
        150,
        ingredients: 'Wheat flour, palm oil, chilli powder, salt.',
      ),
      item('Potato Chips', 'Snacks', 150, ingredients: 'Potatoes, salt.'),
    ];
    for (final text in ['no spicy', 'tak nak pedas']) {
      final combos = planner.suggest(
        budgetSen: 1000,
        products: products,
        wishes: Wishes.parse(text),
        slots: ['Snacks'],
      );
      expect(combos.map((c) => c.items.single.name), ['Potato Chips']);
    }
  });

  test('ingredients: whole words, and coconut milk is not dairy', () {
    final kuih = item(
      'Kuih Lapis',
      'Food',
      150,
      ingredients: 'Rice flour, coconut milk, sugar, pandan.',
    );
    final crackers = item(
      'Cream Crackers',
      'Snacks',
      150,
      ingredients: 'Wheat flour, palm oil, salt.',
    );
    final biscuits = item(
      'Biscuits',
      'Snacks',
      150,
      ingredients: 'Wheat flour, peanut butter (peanuts, salt).',
    );
    final cocoMilk = Wishes.parse('no milk');
    expect(cocoMilk.avoids(kuih), isFalse);
    expect(cocoMilk.avoids(crackers), isFalse);
    expect(cocoMilk.avoids(biscuits), isFalse); // peanut butter
    expect(Wishes.parse('no coconut').avoids(kuih), isTrue);
    expect(Wishes.parse('tanpa kacang').avoids(biscuits), isTrue);
    expect(Wishes.parse('no nuts').avoids(kuih), isFalse); // "coconut"
    expect(Wishes.parse('no wheat').avoids(crackers), isTrue);
  });

  test('likes look at the name, not the ingredients', () {
    final muffin = item(
      'Muffin',
      'Snacks',
      300,
      ingredients: 'Wheat flour, sugar, chocolate chips.',
    );
    expect(Wishes.parse('chocolate').likes(muffin), isFalse);
  });

  test('sample snacks: "no spicy" leaves out the noodle snack', () {
    final samples = buildSampleProducts(DateTime(2026, 11, 12));
    for (final p in samples) {
      if (['Food', 'Drinks', 'Snacks'].contains(p.category)) {
        expect(p.ingredients, isNotNull, reason: p.name);
      }
    }
    final noodleSnack = samples.firstWhere(
      (p) => p.name == 'Instant Noodle Snack',
    );
    expect(Wishes.parse('no spicy').avoids(noodleSnack), isTrue);
    final chocolate = samples.firstWhere((p) => p.name == 'Chocolate Bar');
    expect(Wishes.parse('no peanuts').avoids(chocolate), isTrue);
  });

  test('"kurang manis", "less sweet", "not too sweet" leave sweet out', () {
    final milo = item('Milo Ais', 'Drinks', 300);
    for (final text in [
      'kurang manis',
      'less sweet',
      'not too sweet',
      'tak nak terlalu manis',
    ]) {
      final w = Wishes.parse(text);
      expect(w.avoids(milo), isTrue, reason: text);
      expect(w.likes(milo), isFalse, reason: text);
    }
  });

  test('"sugar free" and "allergic to peanuts" are "no ..." too', () {
    expect(Wishes.parse('sugar free').avoid, ['sugar']);
    expect(Wishes.parse('allergic to peanuts').avoid, ['peanuts']);
    expect(Wishes.parse('bebas gula').avoid, ['gula']);
  });

  test('reads a price limit per item', () {
    for (final (text, sen) in [
      ('milo under RM3', 300),
      ('bawah rm 2.50', 250),
      ('RM4 and below', 400),
      ('max 5', 500),
      ('kurang dari RM3', 300),
    ]) {
      final w = Wishes.parse(text);
      expect(w.maxItemPriceSen, sen, reason: text);
    }
    final w = Wishes.parse('milo under RM3');
    expect(w.prefer, ['milo']); // the price is not a word to look for
    expect(w.avoid, isEmpty);
  });

  test('price limit and "murah" change the combos', () {
    final drinks = [
      item('Milo Can', 'Drinks', 1850, soldCount: 400),
      item('Teh Ais', 'Drinks', 250),
      item('Mineral Water', 'Drinks', 150),
    ];
    final underRm3 = planner.suggest(
      budgetSen: 2000,
      products: drinks,
      slots: ['Drinks'],
      wishes: Wishes.parse('under RM3'),
    );
    for (final c in underRm3) {
      expect(c.items.single.effectivePriceSen, lessThanOrEqualTo(300));
    }
    final cheap = planner.suggest(
      budgetSen: 2000,
      products: drinks,
      slots: ['Drinks'],
      wishes: Wishes.parse('murah'),
    );
    expect(cheap.first.items.single.name, 'Mineral Water');
  });

  test('reads small typos as the closest known word', () {
    final products = [
      item('Chocolate Muffin', 'Snacks', 300),
      item('Curry Puff', 'Food', 150),
    ];
    final w = Wishes.parse('choclate, no spicyy').withTyposFixed(products);
    expect(w.prefer, ['chocolate']);
    expect(w.avoid, ['spicy']);
    expect(w.fixed, {'choclate': 'chocolate', 'spicyy': 'spicy'});
    // Too far from any word: left as typed.
    expect(Wishes.parse('keto').withTyposFixed(products).prefer, ['keto']);
    // A category word is not a typo ("daily" is not "dairy").
    expect(Wishes.parse('daily').withTyposFixed(products).prefer, ['daily']);
  });

  test('a shopping list: a slot per thing, never the same item twice', () {
    final products = [
      item('Shampoo', 'Others', 990, tags: ['hostel']),
      item('Toothbrush', 'Others', 350, tags: ['hostel']),
      item('Hangers', 'Others', 590, tags: ['hostel']),
      item('Blue Pen', 'Stationery', 150),
      item('Milo Ais', 'Drinks', 300),
    ];
    final combos = planner.suggest(
      budgetSen: 2500,
      products: products,
      things: const [WantedThing('pen'), WantedThing('hostel', upTo: 3)],
      wishes: const Wishes(prefer: ['pen', 'hostel']),
    );
    expect(
      combos.first.items.map((p) => p.name),
      unorderedEquals(['Blue Pen', 'Shampoo', 'Toothbrush', 'Hangers']),
    );
    for (final c in combos) {
      expect(c.items.toSet(), hasLength(c.items.length));
      expect(c.items.map((p) => p.name), isNot(contains('Milo Ais')));
      expect(c.totalSen, lessThanOrEqualTo(2500));
    }
    // "stationery" picks the whole category.
    expect(const Wishes(prefer: ['stationery']).likes(products[3]), isTrue);
  });

  test('staff tags teach new words, in English or Malay', () {
    final latte = item(
      'Nescafe Latte',
      'Drinks',
      300,
      tags: ['energy', 'exam'],
    );
    final chips = item('Kerepek', 'Snacks', 200, tags: ['pedas']);
    expect(Wishes.parse('something for energy').likes(latte), isTrue);
    expect(Wishes.parse('for exam').likes(latte), isTrue);
    // "spicy" and the tag "pedas" mean the same.
    expect(Wishes.parse('no spicy').avoids(chips), isTrue);
    expect(Wishes.parse('nak pedas').likes(chips), isTrue);
  });

  test('a liked word only in the ingredients lifts a little', () {
    final noodleSnack = item(
      'Noodle Snack',
      'Snacks',
      150,
      ingredients: 'Wheat flour, chilli powder.',
    );
    final w = Wishes.parse('nak pedas');
    expect(w.likes(noodleSnack), isFalse);
    expect(w.likesIngredients(noodleSnack), isTrue);
    final combos = planner.suggest(
      budgetSen: 300,
      products: [
        item('Potato Chips', 'Snacks', 150, soldCount: 20),
        noodleSnack,
      ],
      slots: ['Snacks'],
      wishes: w,
    );
    expect(combos.first.items.single.name, 'Noodle Snack');
  });

  test('words no product matched are collected for staff', () {
    final products = [
      item('Milo Ais', 'Drinks', 300),
      item('Curry Puff', 'Food', 150),
    ];
    final w = Wishes.parse('milo, keto, no seafood, no msg');
    // "seafood" is known (nothing to leave out), "keto" and "msg" are not.
    expect(w.unmatched(products), ['keto', 'msg']);
  });

  test('reads likes and dislikes from free text', () {
    final w = Wishes.parse('Tak nak pedas, nak coklat dan milo');
    expect(w.avoid, ['pedas']);
    expect(w.prefer, ['coklat', 'milo']);
    expect(Wishes.parse('').isEmpty, isTrue);
  });

  test('meal type picks the categories (Snack = drink + snack, no food)', () {
    final combos = planner.suggest(
      budgetSen: 1000,
      slots: MealType.snack.slots,
      products: [
        item('nasi', 'Food', 400),
        item('milo', 'Drinks', 300),
        item('kuih', 'Snacks', 150),
      ],
    );
    expect(combos.first.items.map((p) => p.barcode), ['milo', 'kuih']);
    for (final c in combos) {
      expect(c.items.map((p) => p.category), isNot(contains('Food')));
    }
  });
}
