import 'package:flutter/foundation.dart' show debugPrint;

import '../../models/ai_brief.dart';
import '../../models/app_user.dart';
import '../../models/assistant.dart';
import '../../models/product.dart';
import '../../services/budget_planner_service.dart';
import '../../services/chat_ai_service.dart';
import '../../services/order_service.dart';
import '../../services/product_service.dart';
import '../../services/speech_service.dart';
import '../cart_view_model.dart';
import '../view_model.dart';

export '../../models/assistant.dart';

enum AssistantStatus { idle, listening, thinking, answered }

/// 🎙️ SmartShop AI: the student speaks (or types) "nak sarapan bawah RM5,
/// tak pedas" and gets meal combos from the AI Budget Planner, their order
/// status or the special deals (worked out on the phone). Everything else
/// (everyday talk, questions about the shop or anything) goes to Gemini
/// ([ChatAiService], free), told the shop's facts; when it cannot answer
/// (offline, free limit used up) the phone's own reply is shown.
class AssistantViewModel extends ViewModel {
  AssistantViewModel(
    this._speech,
    this._products,
    this._orders,
    this._planner,
    this._cart,
    this._uid, {
    required this.languageCode,
    ChatAiService? ai,
    AppUser? Function()? user,
  }) : _ai = ai,
       _user = user;

  final SpeechService _speech;
  final ProductService _products;
  final OrderService _orders;
  final BudgetPlannerService _planner;
  final CartViewModel _cart;
  final String _uid;
  final ChatAiService? _ai;
  final AppUser? Function()? _user;

  /// The chat with Gemini so far (the last few messages), so a follow-up
  /// like "and the cheaper one?" makes sense.
  final _aiChat = <ChatLine>[];
  static const _aiMemory = 8;

  /// The shop's products for Gemini, read at most every few minutes.
  List<Product>? _shelf;
  DateTime? _shelfAt;

  /// Gemini is on: the student can ask anything.
  bool get canAskAnything => _ai != null;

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

  /// Back to the start, to ask something else (a new chat).
  void reset() {
    if (listening) return;
    _aiChat.clear();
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
      final found = switch (request.task) {
        AssistantTask.plan => await _plan(request),
        AssistantTask.orders => await _openOrders(request),
        AssistantTask.deals => await _deals(request),
        AssistantTask.chat => AssistantAnswer(request: request),
      };
      // Everyday talk, and what the planner did not understand: Gemini.
      answer = found.task == AssistantTask.chat && _ai != null
          ? await _askAi(found)
          : found;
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
    // Nothing about shopping (no amount, no meal, no item it knows): not a
    // request for a plan. Say so kindly instead of planning a meal. With
    // Gemini to ask, only the words as typed count: one "fixed" into a
    // product ("hari sabtu pula?", pula -> gula) is another question.
    final judged = _ai == null ? wishes : request.wishes;
    if (!request.budgetHeard &&
        !request.mealSaid &&
        wishes.avoid.isEmpty &&
        !wishes.cheap &&
        judged.unmatched(products).length >= judged.prefer.length) {
      return const AssistantAnswer(request: AssistantRequest.notUnderstood());
    }
    // For staff to teach the AI; the answer does not wait for it.
    _planner.recordUnmatchedWords(unmatched).ignore();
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

  /// Gemini's answer to [heard], told the shop's facts and the chat so
  /// far; [local] (the phone's own reply) when it cannot answer.
  Future<AssistantAnswer> _askAi(AssistantAnswer local) async {
    final question = heard;
    try {
      final reply = await _ai!.reply(
        brief: shopBrief(
          now: DateTime.now(),
          products: await _shopProducts(),
          languageCode: languageCode,
          user: _user?.call(),
        ),
        history: List.of(_aiChat),
        question: question,
      );
      if (reply == null) return local;
      _aiChat.addAll([
        (fromStudent: true, text: question),
        (fromStudent: false, text: reply),
      ]);
      if (_aiChat.length > _aiMemory) {
        _aiChat.removeRange(0, _aiChat.length - _aiMemory);
      }
      return local.withAiReply(reply);
    } catch (e) {
      // Offline, the free daily limit used up, or AI Logic not set up (in
      // the phone's log, for whoever looks after the app).
      debugPrint('SmartShop AI: Gemini did not answer: $e');
      return local;
    }
  }

  Future<List<Product>> _shopProducts() async {
    final at = _shelfAt;
    if (_shelf == null ||
        at == null ||
        DateTime.now().difference(at) > const Duration(minutes: 5)) {
      _shelf = await _products.getActiveProducts();
      _shelfAt = DateTime.now();
    }
    return _shelf!;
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
