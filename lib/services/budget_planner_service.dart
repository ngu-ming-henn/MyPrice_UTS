import 'dart:math';

// cloud_firestore has its own `Order` (index definitions); ours is the model.
import 'package:cloud_firestore/cloud_firestore.dart' hide Order;

import '../core/constants.dart';
import '../models/budget_plan.dart';
import '../models/order.dart';
import '../models/product.dart';

export '../models/budget_plan.dart';

/// ✨ AI Budget Planner (design doc 8.1): a recommender (scores each product
/// from the student's history, popularity, Save Food deals and what they
/// typed) plus an optimization search for the best combos within the
/// budget. Runs on the phone, no paid AI service.
class BudgetPlannerService {
  /// [db] is not used by [suggest], so it can be unit tested without
  /// Firebase.
  BudgetPlannerService({this.db});

  final FirebaseFirestore? db;

  FirebaseFirestore get _db => db ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> get _wishWords =>
      _db.collection('wish_words');

  static final _safeWord = RegExp(r'^[a-z0-9]{3,20}$');

  /// Food + drink + snack, the guide's default meal.
  static const defaultSlots = ['Food', 'Drinks', 'Snacks'];

  /// The student may pick any category (at most 1 item from each).
  static const allSlots = productCategories;
  static const candidatesPerSlot = 8;

  /// How many of each product this student has collected before.
  Future<Map<String, int>> myPurchaseCounts(String uid) async {
    final snap = await _db
        .collection('orders')
        .where('userId', isEqualTo: uid)
        .where('status', isEqualTo: OrderStatus.collected)
        .get();
    final counts = <String, int>{};
    for (final doc in snap.docs) {
      for (final item in Order.fromDoc(doc).items) {
        counts[item.productId] = (counts[item.productId] ?? 0) + item.qty;
      }
    }
    return counts;
  }

  /// Adds 1 to each word no product matched, so staff can teach the AI
  /// ("Teach the AI"). Only the word is saved, never who typed it.
  Future<void> recordUnmatchedWords(List<String> words) async {
    final safe = words.where(_safeWord.hasMatch).take(5).toList();
    if (safe.isEmpty) return;
    final batch = _db.batch();
    for (final w in safe) {
      batch.set(_wishWords.doc(w), {
        'count': FieldValue.increment(1),
        'lastAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    }
    await batch.commit();
  }

  /// The most asked-for words first.
  Stream<List<WishWord>> watchUnmatchedWords() => _wishWords
      .orderBy('count', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(WishWord.fromDoc).toList());

  /// Staff taught the AI the word (or it was noise): remove it.
  Future<void> dismissWord(String word) => _wishWords.doc(word).delete();

  /// [products]: active products loaded from Firestore.
  /// [myCounts]: result of [myPurchaseCounts] (empty for new users).
  /// [slots]: the categories to use, e.g. [MealType.slots].
  /// [things]: a shopping list instead ("pen, shampoo"): a slot for each
  /// item it may have.
  /// [wishes]: what the student typed (liked items score higher, avoided
  /// and too expensive items are left out, "cheap" lifts cheaper items).
  List<Combo> suggest({
    required int budgetSen,
    required List<Product> products,
    Map<String, int> myCounts = const {},
    List<String> slots = defaultSlots,
    List<WantedThing> things = const [],
    Wishes wishes = Wishes.none,
    int howMany = 3,
  }) {
    // "cheap" / "murah": the cheapest item of a category gets +8 (more
    // than popularity, less than a liked word), the dearest +0.
    final priceRange = <String, (int, int)>{};
    if (wishes.cheap) {
      for (final p in products.where((p) => p.stock > 0)) {
        final price = p.effectivePriceSen;
        final (low, high) = priceRange[p.category] ?? (price, price);
        priceRange[p.category] = (min(low, price), max(high, price));
      }
    }
    double cheapness(Product p) {
      final (low, high) = priceRange[p.category] ?? (0, 0);
      return high == low ? 0 : 8 * (high - p.effectivePriceSen) / (high - low);
    }

    double scoreOf(Product p) =>
        1 +
        3 * log(1 + (myCounts[p.barcode] ?? 0)) +
        log(1 + p.soldCount) +
        (p.isOnSaveFood ? 2 : 0) +
        // What the student typed outweighs popularity and history; the
        // name or a tag counts more than the ingredients.
        (wishes.likes(p)
            ? 10
            : wishes.likesIngredients(p)
            ? 4
            : 0) +
        (wishes.cheap ? cheapness(p) : 0);

    // 1. Best affordable, in-stock candidates for each slot (null = skip
    //    slot). Fewer per slot when many are picked.
    final slotFits = things.isEmpty
        ? [for (final slot in slots) (Product p) => p.category == slot]
        : [
            for (final thing in things)
              for (var i = 0; i < thing.upTo; i++) thing.fits,
          ];
    final perSlot = slotFits.length > 3 ? 6 : candidatesPerSlot;
    final bySlot = <List<Product?>>[
      for (final fits in slotFits)
        [
          null,
          ...(products
                  .where(
                    (p) =>
                        fits(p) &&
                        p.stock > 0 &&
                        p.effectivePriceSen <= budgetSen &&
                        wishes.allowsPrice(p) &&
                        !wishes.avoids(p),
                  )
                  .toList()
                ..sort((a, b) => scoreOf(b).compareTo(scoreOf(a))))
              .take(perSlot),
        ],
    ];

    // 2. Try every combination (at most 1 item per slot, never the same
    //    item twice), dropping partial combos as soon as they go over
    //    budget.
    var partial = <(List<Product>, int)>[(const [], 0)];
    for (final options in bySlot) {
      partial = [
        for (final (items, total) in partial)
          for (final p in options)
            if (p == null)
              (items, total)
            else if (!items.contains(p) &&
                total + p.effectivePriceSen <= budgetSen)
              ([...items, p], total + p.effectivePriceSen),
      ];
    }
    // The same items in another order are the same combo.
    final seen = <String>{};
    final combos = [
      for (final (items, _) in partial)
        if (items.isNotEmpty &&
            seen.add((items.map((p) => p.barcode).toList()..sort()).join(',')))
          Combo(items, items.map(scoreOf).reduce((a, b) => a + b)),
    ];

    // 3. Highest score first; if equal, cheaper first
    combos.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      return byScore != 0 ? byScore : a.totalSen.compareTo(b.totalSen);
    });

    // 4. Top combos, each starting with a different item (variety)
    final result = <Combo>[];
    final usedFirstItems = <String>{};
    for (final combo in combos) {
      if (result.length == howMany) break;
      if (usedFirstItems.add(combo.items.first.barcode)) result.add(combo);
    }
    return result;
  }
}
