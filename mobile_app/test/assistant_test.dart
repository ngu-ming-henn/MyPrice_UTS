import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/models/ai_brief.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/assistant.dart';
import 'package:smartshop/models/budget_plan.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/services/budget_planner_service.dart';
import 'package:smartshop/services/chat_ai_service.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/services/speech_service.dart';
import 'package:smartshop/viewmodels/cart_view_model.dart';
import 'package:smartshop/viewmodels/student/assistant_view_model.dart';

Product item(
  String name,
  String category,
  int priceSen, {
  int? saveFoodPriceSen,
  String? ingredients,
  List<String> tags = const [],
}) => Product(
  barcode: name,
  name: name,
  category: category,
  priceSen: priceSen,
  saveFoodPriceSen: saveFoodPriceSen,
  stock: 10,
  lowStockThreshold: 5,
  ingredients: ingredients,
  tags: tags,
);

Order order(String id, String status) => Order(
  id: id,
  type: OrderType.preorder,
  userId: 'stu1',
  customerName: 'Siti',
  items: const [],
  totalSen: 300,
  status: status,
  noPlasticBag: true,
  pickupCode: 'ABC234',
  pointsEarned: 5,
  createdAt: DateTime(2026, 12, 3, 8),
);

final shop = [
  item('Roti Kaya (bun)', 'Food', 180, tags: ['breakfast', 'sarapan']),
  item('Curry Puff', 'Food', 150, ingredients: 'Potato, curry powder, chilli.'),
  item('Teh Ais (cup)', 'Drinks', 250),
  item('Milo Ais (cup)', 'Drinks', 300),
  item('Chocolate Bar', 'Snacks', 320),
  item('Bread', 'Food', 390, saveFoodPriceSen: 200),
  item('Blue Ballpoint Pen', 'Stationery', 150),
  item('Shampoo 170ml', 'Others', 990, tags: ['hostel', 'mandi', 'syampu']),
  item('Toothbrush', 'Others', 350, tags: ['hostel', 'mandi']),
  item('Laundry Pods (15 pcs)', 'Others', 990, tags: ['hostel', 'dobi']),
];

class FakeProducts implements ProductService {
  @override
  Future<List<Product>> getActiveProducts() async => shop;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeOrders implements OrderService {
  List<Order> mine = const [];
  @override
  Stream<List<Order>> watchMyOrders(String uid) => Stream.value(mine);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakePlanner extends BudgetPlannerService {
  final recorded = <String>[];
  @override
  Future<Map<String, int>> myPurchaseCounts(String uid) async => const {};
  @override
  Future<void> recordUnmatchedWords(List<String> words) async =>
      recorded.addAll(words);
}

/// Gemini, answering as the test wants (or offline).
class FakeChatAi implements ChatAiService {
  FakeChatAi({this.fails = false});
  final bool fails;
  final asked = <String>[];
  final briefs = <String>[];
  final histories = <List<ChatLine>>[];

  @override
  Future<String?> reply({
    required String brief,
    required List<ChatLine> history,
    required String question,
  }) async {
    asked.add(question);
    briefs.add(brief);
    histories.add(history);
    if (fails) throw Exception('offline');
    return 'Gemini: $question';
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A microphone the test speaks into.
class FakeSpeech implements SpeechService {
  FakeSpeech({this.available = true});
  final bool available;
  void Function(String words, bool done)? speak;
  void Function(double level)? loudness;
  String? language;

  @override
  Future<bool> init() async => available;
  @override
  Future<void> listen({
    required String languageCode,
    required void Function(String words, bool done) onWords,
    required void Function(double level) onLevel,
    required void Function() onStopped,
    required void Function(String error) onError,
  }) async {
    language = languageCode;
    speak = onWords;
    loudness = onLevel;
  }

  @override
  Future<void> stop() async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  group('understands what the student says', () {
    test('a meal with a budget, in Malay or English', () {
      for (final said in [
        'Nak sarapan bawah RM5, tak pedas',
        'breakfast under rm 5, no spicy',
        'sarapan lima ringgit tak nak pedas',
      ]) {
        final r = AssistantRequest.parse(said);
        expect(r.task, AssistantTask.plan, reason: said);
        expect(r.budgetSen, 500, reason: said);
        expect(r.budgetHeard, isTrue, reason: said);
        expect(r.slots, MealType.breakfast.slots, reason: said);
        // Said aloud, "under RM5" is the whole budget, not per item.
        expect(r.wishes.maxItemPriceSen, isNull, reason: said);
        expect(r.wishes.avoid.single, anyOf('pedas', 'spicy'), reason: said);
      }
    });

    test('no amount: RM10; drinks only for "cold drink"', () {
      final r = AssistantRequest.parse('Cold drink, kurang manis');
      expect(r.budgetSen, AssistantRequest.defaultBudgetSen);
      expect(r.budgetHeard, isFalse);
      expect(r.slots, ['Drinks']);
      expect(r.wishes.prefer, ['cold']);
      expect(r.wishes.avoid, ['manis']);
    });

    test('"where is my order" is about orders, "order nasi" is a wish', () {
      for (final said in [
        'Where is my order?',
        'mana pesanan saya',
        'order saya dah siap ke',
        'track my order',
      ]) {
        expect(
          AssistantRequest.parse(said).task,
          AssistantTask.orders,
          reason: said,
        );
      }
      final buy = AssistantRequest.parse('saya nak order nasi lemak');
      expect(buy.task, AssistantTask.plan);
      expect(buy.wishes.prefer, ['nasi', 'lemak']);
    });

    test('Save Food deals', () {
      for (final said in ['Any Save Food deals?', 'ada diskaun tak']) {
        expect(
          AssistantRequest.parse(said).task,
          AssistantTask.deals,
          reason: said,
        );
      }
    });
  });

  group('everyday talk and common questions', () {
    ChatTopic? topic(String said) => AssistantRequest.parse(said).chatTopic;
    test('greetings, thanks, who are you', () {
      expect(topic('hi'), ChatTopic.hello);
      expect(topic('Selamat pagi'), ChatTopic.hello);
      expect(topic('thank you!'), ChatTopic.thanks);
      expect(topic('terima kasih'), ChatTopic.thanks);
      expect(topic('how are you?'), ChatTopic.howAreYou);
      expect(topic('who are you'), ChatTopic.whoAreYou);
      expect(topic('what can you do'), ChatTopic.help);
      expect(topic('bye'), ChatTopic.bye);
    });
    test('shop questions', () {
      expect(topic('what time do you open?'), ChatTopic.hours);
      expect(topic('koperasi tutup pukul berapa'), ChatTopic.hours);
      expect(topic('where is the koperasi'), ChatTopic.location);
      expect(topic('can I pay by card'), ChatTopic.payment);
      expect(topic('boleh bayar guna tng'), ChatTopic.payment);
      expect(topic('how many green points do I have'), ChatTopic.points);
      expect(topic('how do I collect my food'), ChatTopic.pickup);
    });
    test('a shopping request is still a plan', () {
      expect(
        AssistantRequest.parse('hi, lunch under RM8').task,
        AssistantTask.plan,
      );
      expect(
        AssistantRequest.parse('drink under RM3').task,
        AssistantTask.plan,
      );
      expect(
        AssistantRequest.parse('where is my order').task,
        AssistantTask.orders,
      );
    });
  });

  group('SmartShop AI (voice assistant)', () {
    AssistantViewModel assistant({
      FakeSpeech? speech,
      FakeOrders? orders,
      FakePlanner? planner,
    }) => AssistantViewModel(
      speech ?? FakeSpeech(),
      FakeProducts(),
      orders ?? FakeOrders(),
      planner ?? FakePlanner(),
      CartViewModel(),
      'stu1',
      languageCode: 'ms',
    );

    test('listens, then plans a meal within the budget', () async {
      final speech = FakeSpeech();
      final vm = assistant(speech: speech);
      await vm.startListening();
      expect(vm.status, AssistantStatus.listening);
      expect(speech.language, 'ms');

      speech.loudness!(0.7);
      speech.speak!('nak sarapan bawah RM5', false);
      expect(vm.heard, 'nak sarapan bawah RM5');
      expect(vm.level, 0.7);

      speech.speak!('nak sarapan bawah RM5 tak pedas', true);
      await pumpEventQueue();
      expect(vm.status, AssistantStatus.answered);
      final answer = vm.answer!;
      expect(answer.task, AssistantTask.plan);
      expect(answer.combos, isNotEmpty);
      for (final c in answer.combos) {
        expect(c.totalSen, lessThanOrEqualTo(500));
        // Breakfast: food and drinks only; nothing spicy.
        expect(c.items.map((p) => p.category), everyElement(isNot('Snacks')));
        expect(c.items.map((p) => p.name), isNot(contains('Curry Puff')));
      }
      // The tag "sarapan" lifts the roti kaya to the first combo.
      expect(
        answer.combos.first.items.map((p) => p.name),
        contains('Roti Kaya (bun)'),
      );
      vm.dispose();
    });

    test(
      'a typed question works the same; unknown words go to staff',
      () async {
        final planner = FakePlanner();
        final vm = assistant(planner: planner);
        await vm.ask('keto drink under RM3');
        expect(vm.answer!.unmatched, ['keto']);
        expect(planner.recorded, ['keto']);
        vm.dispose();
      },
    );

    test('"pen and shampoo": a shopping list, not a meal', () async {
      for (final said in [
        'Pen and shampoo under RM15',
        'pen dan syampu bawah RM15',
      ]) {
        final vm = assistant();
        await vm.ask(said);
        final answer = vm.answer!;
        expect(answer.things, hasLength(2), reason: said);
        expect(answer.unmatched, isEmpty, reason: said);
        expect(
          answer.combos.first.items.map((p) => p.name),
          containsAll(['Blue Ballpoint Pen', 'Shampoo 170ml']),
          reason: said,
        );
        for (final c in answer.combos) {
          expect(c.totalSen, lessThanOrEqualTo(1500), reason: said);
        }
        vm.dispose();
      }
    });

    test('a theme ("barang hostel") gets different items', () async {
      final vm = assistant();
      await vm.ask('Barang hostel bawah RM25');
      final answer = vm.answer!;
      expect(answer.things.single.word, 'hostel');
      final best = answer.combos.first.items;
      expect(best, hasLength(3));
      expect(best.toSet(), hasLength(3));
      expect(best.map((p) => p.category), everyElement('Others'));
      // The same items in another order are not shown twice.
      final sets = answer.combos
          .map((c) => (c.items.map((p) => p.name).toList()..sort()).join())
          .toList();
      expect(sets.toSet(), hasLength(sets.length));
      vm.dispose();
    });

    test('a category word or food only: as before', () async {
      final vm = assistant();
      await vm.ask('alat tulis');
      expect(vm.answer!.things.single.word, 'tulis');
      expect(vm.answer!.unmatched, isEmpty);
      expect(
        vm.answer!.combos.expand((c) => c.items).map((p) => p.category),
        everyElement('Stationery'),
      );

      await vm.ask('milo and chocolate');
      expect(vm.answer!.things, isEmpty);
      expect(
        vm.answer!.combos.expand((c) => c.items).map((p) => p.category),
        everyElement(isIn(AssistantRequest.defaultSlots)),
      );
      vm.dispose();
    });

    test('tells the order status, newest open order first', () async {
      final orders = FakeOrders()
        ..mine = [
          order('done', OrderStatus.collected),
          order('ready', OrderStatus.ready),
        ];
      final vm = assistant(orders: orders);
      await vm.ask('Where is my order?');
      expect(vm.answer!.task, AssistantTask.orders);
      expect(vm.answer!.orders.map((o) => o.id), ['ready']);
      vm.dispose();
    });

    test('everyday talk gets a reply, not a meal plan', () async {
      final vm = assistant();
      await vm.ask('what is the weather like');
      expect(vm.answer!.request.task, AssistantTask.chat);
      expect(vm.answer!.request.chatTopic, ChatTopic.unknown);
      await vm.ask('nak makan, tak pedas');
      expect(vm.answer!.request.task, AssistantTask.plan);
      vm.dispose();
    });

    test('lists the Save Food deals', () async {
      final vm = assistant();
      await vm.ask('Any Save Food deals?');
      expect(vm.answer!.deals.map((p) => p.name), ['Bread']);
      vm.dispose();
    });

    test('no microphone: says so, and typing still works', () async {
      final vm = assistant(speech: FakeSpeech(available: false));
      await vm.startListening();
      expect(vm.voiceUnavailable, isTrue);
      expect(vm.status, AssistantStatus.idle);
      await vm.ask('teh ais');
      expect(vm.status, AssistantStatus.answered);
      vm.dispose();
    });

    test('a combo goes into the cart', () async {
      final cart = CartViewModel();
      final vm = AssistantViewModel(
        FakeSpeech(),
        FakeProducts(),
        FakeOrders(),
        FakePlanner(),
        cart,
        'stu1',
        languageCode: 'en',
      );
      await vm.ask('breakfast under RM5');
      vm.addToCart(vm.answer!.combos.first, replaceCart: false);
      expect(cart.itemCount, vm.answer!.combos.first.items.length);
      vm.dispose();
    });
  });

  group('Gemini answers the rest', () {
    const siti = AppUser(
      uid: 'stu1',
      name: 'Siti Aminah',
      email: 'siti@student.uts.edu.my',
      studentId: 'BCS2',
      role: UserRoles.student,
      greenPoints: 120,
    );
    AssistantViewModel withAi(FakeChatAi ai, {FakePlanner? planner}) =>
        AssistantViewModel(
          FakeSpeech(),
          FakeProducts(),
          FakeOrders(),
          planner ?? FakePlanner(),
          CartViewModel(),
          'stu1',
          languageCode: 'en',
          ai: ai,
          user: () => siti,
        );

    test('what the phone does not understand, told the shop facts', () async {
      final ai = FakeChatAi();
      final vm = withAi(ai);
      expect(vm.canAskAnything, isTrue);
      await vm.ask('what is the weather like');
      expect(vm.answer!.aiReply, 'Gemini: what is the weather like');
      expect(vm.answer!.request.chatTopic, ChatTopic.unknown);
      expect(ai.briefs.single, contains('Milo Ais (cup) | Drinks | RM 3.00'));
      expect(ai.briefs.single, contains('Siti, 120 green points'));
      vm.dispose();
    });

    test('a follow-up remembers the chat; a new chat does not', () async {
      final ai = FakeChatAi();
      final vm = withAi(ai);
      await vm.ask('what is the weather like');
      await vm.ask('how about tomorrow?');
      expect(ai.histories.last.map((l) => l.text), [
        'what is the weather like',
        'Gemini: what is the weather like',
      ]);
      expect(ai.histories.last.first.fromStudent, isTrue);
      vm.reset();
      await vm.ask('what is the weather like');
      expect(ai.histories.last, isEmpty);
      vm.dispose();
    });

    test('budget meals, orders and deals stay on the phone', () async {
      final ai = FakeChatAi();
      final vm = withAi(ai);
      await vm.ask('breakfast under RM5');
      expect(vm.answer!.combos, isNotEmpty);
      await vm.ask('Where is my order?');
      await vm.ask('Any special deals?');
      expect(ai.asked, isEmpty);
      vm.dispose();
    });

    test('a follow-up is not read as a typo for a product', () async {
      final ai = FakeChatAi();
      final planner = FakePlanner();
      final vm = withAi(ai, planner: planner);
      // "pula" is close to "gula" (sugar), but this asks about Saturday.
      await vm.ask('hari sabtu pula?');
      expect(vm.answer!.aiReply, isNotNull);
      expect(ai.asked, ['hari sabtu pula?']);
      expect(planner.recorded, isEmpty); // not a word for staff to teach
      vm.dispose();
    });

    test('the examples on the page still plan on the phone', () async {
      final ai = FakeChatAi();
      final vm = withAi(ai);
      for (final said in [
        'Breakfast under RM5, tak pedas',
        'Nak air sejuk, kurang manis',
        'Pen and shampoo under RM15',
        'Hostel stuff under RM20',
        'nak milo',
      ]) {
        await vm.ask(said);
        expect(vm.answer!.task, AssistantTask.plan, reason: said);
      }
      expect(ai.asked, isEmpty);
      vm.dispose();
    });

    test("offline: the phone's own reply", () async {
      final vm = withAi(FakeChatAi(fails: true));
      await vm.ask('what is the weather like');
      expect(vm.answer!.aiReply, isNull);
      expect(vm.answer!.request.chatTopic, ChatTopic.unknown);
      expect(vm.failure, isNull);
      vm.dispose();
    });

    test('the brief: prices, deals, stock, open or closed', () {
      final products = [
        ...shop,
        const Product(
          barcode: 'x',
          name: 'Kopi O',
          category: 'Drinks',
          priceSen: 200,
          stock: 0,
          lowStockThreshold: 5,
        ),
      ];
      final monday = shopBrief(
        now: DateTime(2026, 12, 14, 10),
        products: products,
        languageCode: 'ms',
      );
      expect(monday, contains('Right now: open'));
      expect(monday, contains('Bahasa Melayu'));
      expect(
        monday,
        contains('Bread | Food | RM 2.00 on a deal (normally RM 3.90)'),
      );
      expect(monday, contains('Kopi O | Drinks | RM 2.00 | out of stock'));
      final christmas = shopBrief(
        now: DateTime(2026, 12, 25, 10),
        products: products,
        languageCode: 'en',
      );
      expect(christmas, contains('Right now: closed (public holiday'));
      expect(
        shopBrief(
          now: DateTime(2026, 12, 19, 10), // a Saturday
          products: const [],
          languageCode: 'en',
        ),
        contains('Right now: closed.'),
      );
    });

    test('replies show as plain chat text', () {
      expect(
        plainReply('## Tips\n**Sleep** well\n* Drink water\n- Eat'),
        'Tips\nSleep well\n• Drink water\n• Eat',
      );
    });
  });
}
