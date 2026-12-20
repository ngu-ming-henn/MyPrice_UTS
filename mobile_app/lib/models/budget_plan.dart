import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/utils/firestore_helpers.dart';
import 'product.dart';

// The AI Budget Planner's data: a suggested combo, the meal quick picks,
// the wishes a student types ("chocolate, no spicy") and the words no
// product matched (staff use them to teach the AI).

/// A suggested set of items within the budget.
class Combo {
  final List<Product> items;
  final double score;
  const Combo(this.items, this.score);

  int get totalSen => items.fold(0, (total, p) => total + p.effectivePriceSen);
}

/// One thing on a shopping list the student said: "pen" (1 item), or a
/// theme staff tagged like "hostel" or a category like "stationery" (up
/// to 3 different items).
class WantedThing {
  const WantedThing(this.word, {this.upTo = 1});

  final String word;
  final int upTo;

  bool fits(Product p) => Wishes(prefer: [word]).likes(p);
}

/// Quick picks that choose the categories for a meal.
enum MealType {
  breakfast('Breakfast', ['Food', 'Drinks']),
  lunch('Lunch', ['Food', 'Drinks', 'Snacks']),
  snack('Snack', ['Drinks', 'Snacks']);

  const MealType(this.label, this.slots);
  final String label;
  final List<String> slots;
}

/// What the student typed to personalise the plan, e.g.
/// "chocolate, milo, no spicy", "tak nak pedas, nak coklat" or
/// "kurang manis, bawah RM3".
/// Liked words lift matching items; "no / without / tak / tanpa / kurang"
/// words remove them, also when the word is only in the ingredients. A tag
/// staff gave a product counts like its name.
class Wishes {
  const Wishes({
    this.prefer = const [],
    this.avoid = const [],
    this.maxItemPriceSen,
    this.cheap = false,
    this.fixed = const {},
  });

  final List<String> prefer;
  final List<String> avoid;

  /// "under RM3", "bawah RM3": no item may cost more than this.
  final int? maxItemPriceSen;

  /// "cheap", "murah": cheaper items in each category go first.
  final bool cheap;

  /// Typos read as a word the AI knows, e.g. {'spicyy': 'spicy'}.
  final Map<String, String> fixed;

  static const none = Wishes();

  bool get isEmpty =>
      prefer.isEmpty && avoid.isEmpty && maxItemPriceSen == null && !cheap;

  static const _negators = {
    'no', 'not', 'without', 'avoid', 'dont', 'tanpa', 'tak', 'tidak',
    'bukan', 'jangan', 'x', 'less', 'kurang', 'bebas', 'dislike', 'hate',
    'allergic', 'alergik', 'alahan', //
  };
  static const _fillers = {
    'i', 'a', 'an', 'the', 'and', 'or', 'with', 'some', 'something', 'want',
    'need', 'like', 'feel', 'please', 'for', 'to', 'me', 'any', 'eat',
    'drink', 'nak', 'mahu', 'mau', 'saya', 'yang', 'dan', 'atau', 'perlu',
    'makan', 'minum', 'sikit', 'ada', 'too', 'very', 'much', 'really',
    'sangat', 'terlalu', 'but', 'tapi', 'also', 'juga', 'keep', 'get',
    'have', 'can', 'boleh', 'today', 'hari', 'ini', 'lah', 'food',
    'makanan', 'minuman', 'drinks', 'anything', 'apa', 'lagi', 'ringgit',
    'sen', 'order', 'orders', 'buy', 'beli', 'pesan', 'tempah', 'give',
    'bagi', 'show', 'find', 'cari', 'tunjuk', 'recommend', 'suggest',
    'cadang', 'budget', 'bajet', 'only', 'jer', 'saja', 'tolong', 'could',
    'barang', 'stuff', 'things', 'thing', 'item', 'items', 'alat', 'untuk',
    'utk', //
  };
  static const _cheapWords = {
    'cheap', 'cheaper', 'cheapest', 'murah', 'termurah', 'jimat',
    'affordable', //
  };

  /// "under RM3", "bawah RM 2.50", "max 3", "< RM3".
  static final _priceBefore = RegExp(
    r'(?:\b(?:under|below|bawah|max(?:imum)?|maks|within|less than|'
    r'kurang (?:dari|daripada)|not more than|(?:tak|tidak) lebih(?: dari)?)'
    r'|<)\s*(?:rm\s*)?(\d+(?:\.\d{1,2})?)',
  );

  /// "RM3 and below", "rm3 ke bawah", "3 max".
  static final _priceAfter = RegExp(
    r'(?:rm\s*)?(\d+(?:\.\d{1,2})?)\s*'
    r'(?:and below|or less|and under|ke ?bawah|max(?:imum)?)\b',
  );

  static final _nonWord = RegExp(r'[^a-z0-9]+');
  static final _amount = RegExp(r'^(rm)?\d+$');

  /// Words that stand for several products (English and Malay).
  static const _synonyms = <String, List<String>>{
    'sweet': ['chocolate', 'muffin', 'kaya', 'oreo', 'milo', 'biscuit'],
    'manis': ['chocolate', 'muffin', 'kaya', 'oreo', 'milo', 'biscuit'],
    'spicy': ['curry', 'kari', 'sambal', 'nasi lemak', 'maggi', 'mi goreng'],
    'pedas': ['curry', 'kari', 'sambal', 'nasi lemak', 'maggi', 'mi goreng'],
    'coffee': ['coffee', 'nescafe', 'kopi'],
    'kopi': ['coffee', 'nescafe', 'kopi'],
    'tea': ['teh', 'tea'],
    'teh': ['teh', 'tea'],
    'noodle': ['noodle', 'mee', 'mi goreng', 'maggi', 'indomie'],
    'noodles': ['noodle', 'mee', 'mi goreng', 'maggi', 'indomie'],
    'mee': ['noodle', 'mee', 'mi goreng', 'maggi', 'indomie'],
    'bread': ['bread', 'roti', 'bun'],
    'roti': ['bread', 'roti', 'bun'],
    'rice': ['nasi'],
    'nasi': ['nasi'],
    'water': ['water'],
    'air': ['water'],
    'milk': ['milk'],
    'susu': ['milk'],
    'chocolate': ['chocolate', 'milo', 'oreo'],
    'coklat': ['chocolate', 'milo', 'oreo'],
    'cold': ['ais', 'cola', '100plus', 'water', 'can'],
    'sejuk': ['ais', 'cola', '100plus', 'water', 'can'],
    'healthy': ['water', 'yogurt', 'milk', 'sandwich'],
    'sihat': ['water', 'yogurt', 'milk', 'sandwich'],
  };

  /// Categories said as a word ("alat tulis" = stationery): every product
  /// in it matches.
  static const _categoryWords = {
    'stationery': 'Stationery',
    'stationary': 'Stationery',
    'tulis': 'Stationery',
    'daily': 'Others',
    'harian': 'Others',
  };

  /// What to look for in the ingredients, as whole words in English and
  /// Malay. Other words are looked up as typed, so "no tuna" finds "tuna".
  static const _chilli = [
    'chilli', 'chili', 'cili', 'cabai', 'sambal', 'curry', 'kari', //
  ];
  static const _nuts = [
    'peanut', 'groundnut', 'kacang', 'almond', 'cashew', 'hazelnut',
    'walnut', 'nut', //
  ];
  static const _dairy = [
    'milk', 'susu', 'cheese', 'keju', 'cream', 'krim', 'butter', 'mentega',
    'whey', 'lactose', 'laktosa', 'yogurt', 'yoghurt', 'dairy', 'tenusu', //
  ];
  static const _egg = ['egg', 'telur'];
  static const _fish = [
    'fish', 'ikan', 'anchovy', 'anchovies', 'bilis', 'tuna', 'sardine', //
  ];
  static const _seafood = [
    ..._fish, 'prawn', 'udang', 'shrimp', 'squid', 'sotong', //
  ];
  static const _gluten = ['wheat', 'gandum', 'gluten', 'barley'];
  static const _meat = [
    'chicken', 'ayam', 'beef', 'daging', 'mutton', 'kambing', 'lamb', //
  ];
  static const _caffeine = [
    'coffee', 'kopi', 'tea', 'teh', 'caffeine', 'kafein', //
  ];
  static const _coconut = ['coconut', 'kelapa'];
  static const _ingredientWords = <String, List<String>>{
    'spicy': _chilli, 'pedas': _chilli, //
    'nut': _nuts, 'nuts': _nuts, 'peanut': _nuts, 'peanuts': _nuts,
    'kacang': _nuts, //
    'milk': _dairy, 'susu': _dairy, 'dairy': _dairy, 'lactose': _dairy,
    'tenusu': _dairy, //
    'egg': _egg, 'eggs': _egg, 'telur': _egg, //
    'fish': _fish, 'ikan': _fish, 'seafood': _seafood, //
    'gluten': _gluten, 'wheat': _gluten, 'gandum': _gluten, //
    'meat': _meat, 'daging': _meat, //
    'caffeine': _caffeine, 'kafein': _caffeine, //
    'coffee': ['coffee', 'kopi'], 'kopi': ['coffee', 'kopi'], //
    'sugar': ['sugar', 'gula'], 'gula': ['sugar', 'gula'], //
    'coconut': _coconut, 'kelapa': _coconut,
  };

  /// Names that sound like dairy or nuts but are not: "coconut milk" is
  /// read as "coconut", "peanut butter" as "peanut".
  static final _notWhatTheySay = {
    RegExp(r'\b(coconut (milk|cream)|susu kelapa|santan)\b'): 'coconut',
    RegExp(r'\b(peanut butter|mentega kacang)\b'): 'peanut',
    RegExp(r'\bcocoa butter\b'): 'cocoa',
  };

  factory Wishes.parse(String text) {
    var lower = text.toLowerCase().replaceAll("'", '');
    int? maxItemPriceSen;
    for (final price in [_priceBefore, _priceAfter]) {
      final m = price.firstMatch(lower);
      if (m == null) continue;
      maxItemPriceSen ??= (double.parse(m[1]!) * 100).round();
      lower = lower.replaceAll(price, ' ');
    }
    final prefer = <String>[];
    final avoid = <String>[];
    var negate = false;
    var cheap = false;
    for (final w in lower.split(_nonWord)) {
      if (w.isEmpty || _amount.hasMatch(w)) continue;
      if (_negators.contains(w)) {
        negate = true;
      } else if (_cheapWords.contains(w)) {
        cheap = true;
        negate = false;
      } else if (w == 'free') {
        // "sugar free", "gluten free"
        if (prefer.isNotEmpty) avoid.add(prefer.removeLast());
      } else if (_fillers.contains(w) || w.length < 3) {
        continue;
      } else {
        (negate ? avoid : prefer).add(w);
        negate = false;
      }
    }
    return Wishes(
      prefer: prefer,
      avoid: avoid,
      maxItemPriceSen: maxItemPriceSen,
      cheap: cheap,
    );
  }

  /// The name or a staff tag says it: a full lift.
  bool likes(Product p) => prefer.any((w) => _inNameOrTags(p, w));

  /// The product's name says [w] ("pen" in "Blue Ballpoint Pen").
  static bool _nameSays(Product p, String w) =>
      [w, ...?_synonyms[w]].any(p.name.toLowerCase().contains);

  /// "stationery", "alat tulis": a whole category.
  static bool isCategoryWord(String w) => _categoryWords.containsKey(w);

  /// Only the ingredients say it ("nak pedas", and the snack has chilli):
  /// a smaller lift.
  bool likesIngredients(Product p) => prefer.any((w) => _inIngredients(p, w));

  /// Left out when the name, a tag or the ingredients say it: "no spicy"
  /// also leaves out a snack with chilli in it.
  bool avoids(Product p) =>
      avoid.any((w) => _inNameOrTags(p, w) || _inIngredients(p, w));

  bool allowsPrice(Product p) =>
      maxItemPriceSen == null || p.effectivePriceSen <= maxItemPriceSen!;

  /// Reads small typos as the closest word the AI knows ("spicyy" ->
  /// "spicy", "choclate" -> "chocolate"): from its word lists and from the
  /// products' names, tags and ingredients.
  Wishes withTyposFixed(List<Product> products) {
    late final vocabulary = _vocabulary(products);
    final fixed = {...this.fixed};
    String fix(String w) {
      if (_known(w) || _matchesAny(w, products)) return w;
      final best = _closest(w, vocabulary);
      if (best == null || best == w) return w;
      fixed[w] = best;
      return best;
    }

    return Wishes(
      prefer: [for (final w in prefer) fix(w)],
      avoid: [for (final w in avoid) fix(w)],
      maxItemPriceSen: maxItemPriceSen,
      cheap: cheap,
      fixed: fixed,
    );
  }

  /// Words that matched no product: shown to the student and collected
  /// for staff ("Teach the AI"). A "no ..." word the AI knows is fine even
  /// when nothing has it ("no seafood").
  List<String> unmatched(List<Product> products) => [
    for (final w in prefer)
      if (!_matchesAny(w, products)) w,
    for (final w in avoid)
      if (!_known(w) && !_matchesAny(w, products)) w,
  ];

  static bool _inNameOrTags(Product p, String w) {
    if (_categoryWords[w] == p.category || _nameSays(p, w)) return true;
    if (p.tags.isEmpty) return false;
    final meanings = _meanings(w);
    return p.tags.any(
      (t) => _sameWord(t, w) || _meanings(t).any(meanings.contains),
    );
  }

  /// Whole words only (plural allowed), so "nut" finds "nuts" but not
  /// "coconut", and "tea" does not find "steamed".
  static bool _inIngredients(Product p, String w) {
    if (p.ingredients == null) return false;
    var lower = p.ingredients!.toLowerCase();
    _notWhatTheySay.forEach((name, means) {
      lower = lower.replaceAll(name, means);
    });
    return (_ingredientWords[w] ?? [w]).any(
      (term) => RegExp('\\b${RegExp.escape(term)}(s|es)?\\b').hasMatch(lower),
    );
  }

  /// A word with everything the AI reads it as: "pedas" and "spicy" share
  /// "curry", so a product tagged "spicy" matches "pedas".
  static Set<String> _meanings(String w) => {
    w,
    ...?_synonyms[w],
    ...?_ingredientWords[w],
  };

  static bool _sameWord(String a, String b) =>
      a == b || a == '${b}s' || b == '${a}s';

  static bool _known(String w) =>
      _synonyms.containsKey(w) ||
      _ingredientWords.containsKey(w) ||
      _categoryWords.containsKey(w);

  static bool _matchesAny(String w, List<Product> products) =>
      products.any((p) => _inNameOrTags(p, w) || _inIngredients(p, w));

  static Set<String> _vocabulary(List<Product> products) => {
    ..._synonyms.keys,
    ..._ingredientWords.keys,
    for (final p in products) ...[
      ...p.name.toLowerCase().split(_nonWord),
      ...p.tags,
      ...?p.ingredients?.toLowerCase().split(_nonWord),
    ],
  }..removeWhere((w) => w.length < 3);

  /// The known word closest to [w], with 1 typo (2 for long words); null
  /// when none is that close. Words under 4 letters are not guessed.
  static String? _closest(String w, Iterable<String> known) {
    if (w.length < 4) return null;
    String? best;
    var bestTypos = w.length >= 8 ? 2 : 1;
    for (final k in known) {
      if ((k.length - w.length).abs() > bestTypos) continue;
      final typos = _typos(w, k);
      if (typos < bestTypos || (typos == bestTypos && best == null)) {
        best = k;
        bestTypos = typos;
      }
    }
    return best;
  }

  /// Typos between two words: a letter added, missing, changed or two
  /// letters swapped.
  static int _typos(String a, String b) {
    final d = [
      for (var i = 0; i <= a.length; i++)
        [for (var j = 0; j <= b.length; j++) i == 0 ? j : (j == 0 ? i : 0)],
    ];
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final change = a[i - 1] == b[j - 1] ? 0 : 1;
        d[i][j] = min(
          min(d[i - 1][j] + 1, d[i][j - 1] + 1),
          d[i - 1][j - 1] + change,
        );
        if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
          d[i][j] = min(d[i][j], d[i - 2][j - 2] + 1);
        }
      }
    }
    return d[a.length][b.length];
  }
}

/// A word students typed in the planner that matched no product
/// (`wish_words/{word}`). Staff see these in "Teach the AI".
class WishWord {
  const WishWord(this.word, this.count, this.lastAt);

  final String word;
  final int count;
  final DateTime? lastAt;

  factory WishWord.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    return WishWord(doc.id, readInt(d['count']), readDate(d['lastAt']));
  }
}
