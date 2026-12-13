import '../../models/assistant.dart';
import '../../services/budget_planner_service.dart';
import '../../services/order_service.dart';
import '../../services/product_service.dart';
import '../../services/speech_service.dart';
import '../cart_view_model.dart';
import '../view_model.dart';

export '../../models/assistant.dart';

enum AssistantStatus { idle, listening, thinking, answered }

/// 🎙️ SmartShop AI: the student speaks (or types) "nak sarapan bawah RM5,
/// tak pedas" and gets meal combos from the AI Budget Planner, their order
/// status or the Save Food deals. Runs on the phone, no paid AI service.
class AssistantViewModel extends ViewModel {
  AssistantViewModel(
    this._speech,
    this._products,
    this._orders,
    this._planner,
    this._cart,
    this._uid, {
    required this.languageCode,
  });

  final SpeechService _speech;
  final ProductService _products;
  final OrderService _orders;
  final BudgetPlannerService _planner;
  final CartViewModel _cart;
  final String _uid;

  /// 'en' or 'ms': the language the phone listens for.
  final String languageCode;

  AssistantStatus status = AssistantStatus.idle;

  /// What the student said (so far) or typed.
  String heard = '';

  /// Loudness while listening (0..1), for the orb and the wave.
  double level = 0;

  AssistantAnswer? answer;

  /// The answer could not be made (e.g. offline).
  Object? failure;

  /// No speech recogniser on this phone, or the microphone was refused:
  /// the student can still type.
  bool voiceUnavailable = false;

  bool _voiceReady = false;

  bool get listening => status == AssistantStatus.listening;

  Future<void> startListening() async {
    if (listening) return;
    if (!_voiceReady) {
      try {
        _voiceReady = await _speech.init();
      } catch (_) {
        _voiceReady = false;
      }
      if (!_voiceReady) {
        voiceUnavailable = true;
        notify();
        return;
      }
    }
    heard = '';
    level = 0;
    failure = null;
    status = AssistantStatus.listening;
    notify();
    try {
      await _speech.listen(
        languageCode: languageCode,
        onWords: (words, done) {
          heard = words;
          notify();
          if (done) _finishListening();
        },
        onLevel: (l) {
          level = l;
          notify();
        },
        onStopped: _finishListening,
        onError: (_) => _finishListening(),
      );
    } catch (_) {
      voiceUnavailable = true;
      status = AssistantStatus.idle;
      notify();
    }
  }

  /// Back to the start, to ask something else.
  void reset() {
    if (listening) return;
    answer = null;
    failure = null;
    heard = '';
    status = AssistantStatus.idle;
    notify();
  }

  Future<void> stopListening() async {
    await _speech.stop();
    _finishListening();
  }

  void _finishListening() {
    if (!listening || disposed) return;
    level = 0;
    if (heard.trim().isEmpty) {
      status = answer == null ? AssistantStatus.idle : AssistantStatus.answered;
      notify();
      return;
    }
    ask(heard);
  }

  /// Answers [text] (spoken or typed).
  Future<void> ask(String text) async {
    if (text.trim().isEmpty) return;
    heard = text.trim();
    failure = null;
    status = AssistantStatus.thinking;
    notify();
    try {
      final request = AssistantRequest.parse(heard);
      answer = switch (request.task) {
        AssistantTask.plan => await _plan(request),
        AssistantTask.orders => await _openOrders(request),
        AssistantTask.deals => await _deals(request),
        AssistantTask.chat => AssistantAnswer(request: request),
      };
    } catch (e) {
      failure = e;
    }
    if (disposed) return;
    status = AssistantStatus.answered;
    notify();
  }

  Future<AssistantAnswer> _plan(AssistantRequest request) async {
    final products = await _products.getActiveProducts();
    final myCounts = await _planner.myPurchaseCounts(_uid);
    final wishes = request.wishes.withTyposFixed(products);
    final unmatched = wishes.unmatched(products);
    // For staff to teach the AI; the answer does not wait for it.
    _planner.recordUnmatchedWords(unmatched).ignore();
    // Nothing about shopping (no amount, no meal, no item it knows): not a
    // request for a plan. Say so kindly instead of planning a meal.
    if (!request.budgetHeard &&
        !request.mealSaid &&
        wishes.avoid.isEmpty &&
        !wishes.cheap &&
        unmatched.length >= wishes.prefer.length) {
      return const AssistantAnswer(request: AssistantRequest.notUnderstood());
    }
    // "pen and shampoo": a shopping list instead of a meal.
    final things = request.shoppingList(wishes, products);
    // The meal's tags lift items staff tagged, e.g. "sarapan".
    final planWishes = Wishes(
      prefer: [...wishes.prefer, ...request.mealTags],
      avoid: wishes.avoid,
      cheap: wishes.cheap,
    );
    return AssistantAnswer(
      request: request,
      wishes: wishes,
      things: things,
      unmatched: unmatched,
      combos: _planner.suggest(
        budgetSen: request.budgetSen,
        products: products,
        myCounts: myCounts,
        slots: request.slots,
        things: things,
        wishes: planWishes,
      ),
    );
  }

  Future<AssistantAnswer> _openOrders(AssistantRequest request) async {
    final mine = await _orders.watchMyOrders(_uid).first;
    return AssistantAnswer(
      request: request,
      orders: mine.where((o) => o.isPending || o.isReady).toList()
        ..sort((a, b) => b.sortTime.compareTo(a.sortTime)),
    );
  }

  Future<AssistantAnswer> _deals(AssistantRequest request) async {
    final products = await _products.getActiveProducts();
    return AssistantAnswer(
      request: request,
      deals: products.where((p) => p.isOnSaveFood && !p.isOutOfStock).toList()
        ..sort(
          (a, b) => (a.expiryDate ?? DateTime(9999)).compareTo(
            b.expiryDate ?? DateTime(9999),
          ),
        ),
    );
  }

  bool get cartHasItems => !_cart.isEmpty;

  /// Puts the combo in the cart (after emptying it when [replaceCart]).
  void addToCart(Combo combo, {required bool replaceCart}) {
    if (replaceCart) _cart.clear();
    for (final p in combo.items) {
      _cart.add(p);
    }
  }

  @override
  void dispose() {
    if (listening) _speech.stop().ignore();
    super.dispose();
  }
}
