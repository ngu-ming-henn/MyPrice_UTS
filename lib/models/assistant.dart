import 'budget_plan.dart';
import 'order.dart';
import 'product.dart';

/// What the student asked the voice assistant for.
enum AssistantTask {
  /// A meal plan within a budget (the AI Budget Planner).
  plan,

  /// "Where is my order?": the status of open orders.
  orders,

  /// "Any Save Food deals?": near-expiry items sold cheaper.
  deals,
}

/// A spoken (or typed) request, e.g. "nak sarapan bawah RM5, tak pedas":
/// what to do, the budget, the meal and the wishes for the planner.
class AssistantRequest {
  const AssistantRequest({
    required this.task,
    required this.budgetSen,
    required this.slots,
    required this.wishes,
    this.budgetHeard = false,
    this.mealTags = const [],
    this.mealSaid = false,
  });

  final AssistantTask task;
  final int budgetSen;

  /// The categories of the meal, e.g. breakfast = Food + Drinks.
  final List<String> slots;
  final Wishes wishes;

  /// The student said an amount (otherwise [defaultBudgetSen]).
  final bool budgetHeard;

  /// Tags of the meal said ("sarapan" -> breakfast, sarapan): products
  /// staff tagged so go first. Not reported as unknown words.
  final List<String> mealTags;

  /// A meal word ("sarapan", "drink") chose the categories.
  final bool mealSaid;

  /// Things that are not food turn the plan into a shopping list: "pen and
  /// shampoo" gets a pen and a shampoo; a theme staff tagged ("barang
  /// hostel", "exam") or a category ("alat tulis") up to 3 different
  /// items. Empty when a meal was said or only food was named: then the
  /// meal is planned as usual. [wishes] are the ones with typos fixed.
  List<WantedThing> shoppingList(Wishes wishes, List<Product> products) {
    if (mealSaid) return const [];
    const meal = {'Food', 'Drinks', 'Snacks'};
    final things = <WantedThing>[];
    var notFood = false;
    for (final word in wishes.prefer) {
      // A category, or a tag staff gave several products, is a theme.
      final theme =
          Wishes.isCategoryWord(word) ||
          products.where((p) => p.tags.contains(word)).length >= 2;
      final thing = WantedThing(word, upTo: theme ? 3 : 1);
      final fitting = products.where(thing.fits);
      if (fitting.isEmpty) continue;
      notFood |= fitting.any((p) => !meal.contains(p.category));
      things.add(thing);
    }
    return notFood ? things.take(5).toList() : const [];
  }

  /// Used when no amount is said.
  static const defaultBudgetSen = 1000;

  /// Food + drink + snack, like the planner.
  static const defaultSlots = ['Food', 'Drinks', 'Snacks'];

  // "Where is my order?", "order saya dah siap?" - but not "saya nak order
  // nasi lemak" (that is a wish to buy).
  static final _ordersAsked = [
    RegExp(r'\b(track|status)\b'),
    RegExp(r'\bmy (orders?|pesanan)\b'),
    RegExp(r'\b(orders?|pesanan|tempahan) saya\b'),
    RegExp(r'\b(where|mana)\b.*\b(orders?|pesanan|tempahan)\b'),
    RegExp(r'\b(orders?|pesanan|tempahan)\b.*\b(ready|siap)\b'),
  ];
  static final _dealsAsked = RegExp(
    r'\b(save food|deals?|discounts?|diskaun|promo(tion)?s?|offers?|tawaran)\b',
  );

  /// Meal words choose the categories (and the meal's tags); they are not
  /// wishes.
  static final _meals = <RegExp, (List<String>, List<String>)>{
    RegExp(r'\b(breakfast|sarapan|pagi)\b'): (
      MealType.breakfast.slots,
      ['breakfast', 'sarapan'],
    ),
    RegExp(r'\b(snacks?|sneks?|supper|petang|minum petang)\b'): (
      MealType.snack.slots,
      ['snack', 'snek', 'supper'],
    ),
    RegExp(r'\b(lunch|dinner|tengah ?hari|makan malam|malam)\b'): (
      MealType.lunch.slots,
      ['lunch', 'dinner'],
    ),
    RegExp(r'\b(drinks?|minuman)\b'): (['Drinks'], <String>[]),
  };

  /// Amounts said as words ("lima ringgit", "ten ringgit").
  static const _numbers = {
    'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6,
    'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'fifteen': 15,
    'twenty': 20, 'satu': 1, 'dua': 2, 'tiga': 3, 'empat': 4, 'lima': 5,
    'enam': 6, 'tujuh': 7, 'lapan': 8, 'sembilan': 9, 'sepuluh': 10,
    'lima belas': 15, 'dua puluh': 20, //
  };

  /// "RM8", "rm 8.50", "8 ringgit": any amount the student says.
  static final _amount = RegExp(
    r'rm\s*(\d+(?:\.\d{1,2})?)|(\d+(?:\.\d{1,2})?)\s*(?:ringgit|rm)\b',
  );

  factory AssistantRequest.parse(String said) {
    var text = said.toLowerCase().trim();
    // Longest first, so "dua puluh" is read before "dua".
    final numberWords = _numbers.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final word in numberWords) {
      text = text.replaceAll(
        RegExp('\\b$word\\b(?=\\s*(ringgit|rm)\\b)'),
        '${_numbers[word]}',
      );
    }

    if (_ordersAsked.any((r) => r.hasMatch(text))) {
      return const AssistantRequest(
        task: AssistantTask.orders,
        budgetSen: defaultBudgetSen,
        slots: defaultSlots,
        wishes: Wishes.none,
      );
    }
    if (_dealsAsked.hasMatch(text)) {
      return const AssistantRequest(
        task: AssistantTask.deals,
        budgetSen: defaultBudgetSen,
        slots: defaultSlots,
        wishes: Wishes.none,
      );
    }

    var slots = defaultSlots;
    var mealTags = const <String>[];
    var mealSaid = false;
    for (final MapEntry(key: meal, value: (mealSlots, tags))
        in _meals.entries) {
      if (meal.hasMatch(text)) {
        slots = mealSlots;
        mealTags = tags;
        mealSaid = true;
        text = text.replaceAll(meal, ' ');
        break;
      }
    }

    // Spoken, "under RM5" is the whole budget (the planner screen has a
    // budget box, so there it means per item).
    final wishes = Wishes.parse(text);
    var budgetSen = wishes.maxItemPriceSen;
    if (budgetSen == null) {
      final m = _amount.firstMatch(text);
      final value = m == null ? null : double.tryParse(m[1] ?? m[2]!);
      if (value != null) budgetSen = (value * 100).round();
    }
    return AssistantRequest(
      task: AssistantTask.plan,
      budgetSen: budgetSen ?? defaultBudgetSen,
      budgetHeard: budgetSen != null,
      slots: slots,
      mealTags: mealTags,
      mealSaid: mealSaid,
      wishes: Wishes(
        prefer: wishes.prefer,
        avoid: wishes.avoid,
        cheap: wishes.cheap,
      ),
    );
  }
}

/// What the assistant found for a request.
class AssistantAnswer {
  const AssistantAnswer({
    required this.request,
    this.wishes = Wishes.none,
    this.things = const [],
    this.combos = const [],
    this.unmatched = const [],
    this.orders = const [],
    this.deals = const [],
  });

  final AssistantRequest request;

  /// The planner's wishes after fixing typos.
  final Wishes wishes;

  /// The shopping list planned instead of a meal (empty for a meal).
  final List<WantedThing> things;
  final List<Combo> combos;
  final List<String> unmatched;

  /// Open orders (pending or ready), newest first.
  final List<Order> orders;

  /// Save Food items in stock, the ones expiring first at the front.
  final List<Product> deals;

  AssistantTask get task => request.task;
}
