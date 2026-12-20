import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/router.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/money.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/services/money_service.dart';
import 'package:smartshop/services/auth_service.dart';
import 'package:smartshop/services/budget_planner_service.dart';
import 'package:smartshop/services/cart_store.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/viewmodels/cart_view_model.dart';
import 'package:smartshop/viewmodels/staff/dashboard_view_model.dart';
import 'package:smartshop/viewmodels/staff/orders_queue_view_model.dart';
import 'package:smartshop/viewmodels/staff/staff_accounts_view_model.dart';
import 'package:smartshop/viewmodels/student/budget_planner_view_model.dart';
import 'package:smartshop/viewmodels/student/product_list_view_model.dart';

// MVVM pays off here: ViewModels are tested with fake services, without a
// phone, a screen or Firebase.

/// Live product list the test controls.
class FakeProducts implements ProductService {
  final all = StreamController<List<Product>>.broadcast();

  @override
  Stream<List<Product>> watchAllProducts() => all.stream;

  @override
  Stream<List<Product>> watchActiveProducts() =>
      all.stream.map((l) => l.where((p) => p.isActive).toList());

  /// What the AI Budget Planner loads.
  List<Product> active = const [];

  @override
  Future<List<Product>> getActiveProducts() async => active;

  @override
  Future<Product?> findByBarcode(String code) async {
    for (final p in active) {
      if (p.barcode == code) return p;
    }
    return null;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

AppUser person(String uid, String role, {String? email}) => AppUser(
  uid: uid,
  name: uid,
  email: email ?? '$uid@uts.edu.my',
  studentId: '',
  role: role,
  greenPoints: 0,
);

/// Team data the test controls; records the role changes.
class FakeTeam implements AuthService {
  final team = StreamController<List<AppUser>>.broadcast();
  final invites = StreamController<List<TeamInvite>>.broadcast();
  final roles = <String, String>{};

  @override
  Stream<List<AppUser>> watchTeam() => team.stream;
  @override
  Stream<List<TeamInvite>> watchInvites() => invites.stream;
  @override
  Future<void> setRole(AppUser user, String role) async =>
      roles[user.uid] = role;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The phone's SQLite cart, kept in memory.
class FakeCartStore implements CartStore {
  SavedCart? saved;

  @override
  Future<SavedCart?> load() async => saved;
  @override
  Future<void> save(SavedCart cart) async => saved = cart;
  @override
  Future<void> clear() async => saved = null;
}

/// The planner without Firebase: no past purchases; records the words it
/// would save for "Teach the AI".
class FakePlanner extends BudgetPlannerService {
  final recorded = <String>[];

  @override
  Future<Map<String, int>> myPurchaseCounts(String uid) async => const {};

  @override
  Future<void> recordUnmatchedWords(List<String> words) async =>
      recorded.addAll(words);
}

/// Live orders the test controls; records staff actions.
class FakeOrders implements OrderService {
  final queue = StreamController<List<Order>>.broadcast();
  final today = StreamController<List<Order>>.broadcast();
  final accepted = <String>[];
  Completer<void>? holdAccept;

  @override
  Stream<List<Order>> watchQueue() => queue.stream;

  @override
  Stream<List<Order>> watchOrdersSince(DateTime since) => today.stream;

  @override
  Future<void> acceptAndPack(String orderId, {required String staffId}) async {
    await holdAccept?.future;
    accepted.add('$orderId by $staffId');
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Closings and Campus calendar the test controls.
class FakeMoney implements MoneyService {
  final closing = StreamController<DayClosing?>.broadcast();
  final history = StreamController<List<DayClosing>>.broadcast();
  final calendar = StreamController<Map<String, String>>.broadcast();
  final saved = <DayClosing>[];

  @override
  Stream<DayClosing?> watchClosing(DateTime day) => closing.stream;
  @override
  Stream<List<DayClosing>> watchClosingsSince(DateTime since) => history.stream;
  @override
  Stream<Map<String, String>> watchCalendar() => calendar.stream;
  @override
  Future<DayClosing?> lastClosingBefore(DateTime day) async => null;
  @override
  Future<bool> saveClosing(DayClosing closing) async {
    saved.add(closing);
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

Product product(
  String name, {
  int stock = 10,
  String category = 'Food',
  bool active = true,
  DateTime? expiry,
  int priceSen = 300,
}) => Product(
  barcode: name,
  name: name,
  category: category,
  priceSen: priceSen,
  stock: stock,
  lowStockThreshold: 5,
  expiryDate: expiry,
  isActive: active,
);

/// [paid]: false for a cash pre-order not paid at the counter yet.
Order order(String id, String status, {int totalSen = 500, bool paid = true}) =>
    Order(
      id: id,
      type: OrderType.preorder,
      userId: 'student-1',
      customerName: 'Test1',
      items: const [],
      totalSen: totalSen,
      status: status,
      noPlasticBag: true,
      pickupCode: 'ABC234',
      pointsEarned: 5,
      paidInApp: paid,
      paymentMethod: paid ? PaymentMethod.wallet : null,
      payWith: paid ? PaymentMethod.wallet : PaymentMethod.cash,
      createdAt: DateTime(2026, 11, 13, 9),
      collectedAt: status == OrderStatus.collected
          ? DateTime(2026, 11, 13, 10)
          : null,
    );

Future<void> settle() => Future<void>.delayed(Duration.zero);

void main() {
  test('dashboard turns live data into the numbers on screen', () async {
    final products = FakeProducts();
    final orders = FakeOrders();
    final vm = DashboardViewModel(
      products,
      orders,
      FakeMoney(),
      'staff-1',
      now: DateTime(2026, 11, 13, 12),
    );
    var redraws = 0;
    vm.addListener(() => redraws++);
    expect(vm.loadingSales, isTrue);

    products.all.add([
      product('Bread', stock: 2), // low stock
      product('Milk', expiry: DateTime(2026, 11, 14)), // near expiry
      product('Pen', category: 'Stationery'),
      product('Old', stock: 0, active: false), // hidden: not counted
    ]);
    orders.queue.add([
      order('a', OrderStatus.pending),
      order('b', OrderStatus.pending),
      order('c', OrderStatus.ready),
    ]);
    orders.today.add([
      order('d', OrderStatus.collected, totalSen: 1200),
      order('e', OrderStatus.collected, totalSen: 350),
      order('f', OrderStatus.cancelled, totalSen: 900), // not a sale
    ]);
    await settle();

    expect(vm.lowStockCount, 1);
    expect(vm.nearExpiryCount, 1);
    expect(vm.pendingCount, 2);
    expect(vm.readyCount, 1);
    expect(vm.todaySales.map((o) => o.id), ['d', 'e']);
    expect(vm.salesTodaySen, 1550);
    expect(vm.shopIsEmpty, isFalse);
    expect(redraws, 3); // the View redraws on every live update

    // A new order arrives: the dashboard updates by itself.
    orders.queue.add([
      order('a', OrderStatus.pending),
      order('b', OrderStatus.pending),
      order('g', OrderStatus.pending),
      order('c', OrderStatus.ready),
    ]);
    await settle();
    expect(vm.pendingCount, 3);
    vm.dispose();
  });

  test('empty shop is offered the sample products', () async {
    final products = FakeProducts();
    final vm = DashboardViewModel(
      products,
      FakeOrders(),
      FakeMoney(),
      'staff-1',
    );
    products.all.add(const []);
    await settle();
    expect(vm.shopIsEmpty, isTrue);
    vm.dispose();
  });

  test('orders queue: cash orders are paid first, then packed', () async {
    final orders = FakeOrders();
    final vm = OrdersQueueViewModel(orders, 'staff-1');
    orders.queue.add([
      order('a', OrderStatus.pending),
      order('b', OrderStatus.pending, paid: false),
      order('c', OrderStatus.ready),
    ]);
    await settle();
    expect(vm.toPay.map((o) => o.id), ['b']);
    expect(vm.pending.map((o) => o.id), ['a']);
    expect(vm.ready.map((o) => o.id), ['c']);
    vm.dispose();
  });

  test('orders queue shows a spinner only on the order being packed', () async {
    final orders = FakeOrders()..holdAccept = Completer<void>();
    final vm = OrdersQueueViewModel(orders, 'staff-1');
    orders.queue.add([
      order('a', OrderStatus.pending),
      order('b', OrderStatus.pending),
    ]);
    await settle();
    expect(vm.pending, hasLength(2));

    final packing = vm.accept(vm.pending.first);
    expect(vm.isBusy('a'), isTrue);
    expect(vm.isBusy('b'), isFalse);
    orders.holdAccept!.complete();
    await packing;
    expect(vm.isBusy('a'), isFalse);
    expect(orders.accepted, ['a by staff-1']);
    vm.dispose();
  });

  test('product list filters by search, category and stock', () async {
    final products = FakeProducts();
    final vm = ProductListViewModel(products, initialCategory: 'Food');
    expect(vm.items, isNull); // loading
    products.all.add([
      product('Maggi Kari'),
      product('Milo', category: 'Drinks'),
      product('Bread', stock: 0),
    ]);
    await settle();
    expect(vm.items!.map((p) => p.name), ['Maggi Kari', 'Bread']);

    vm.showInStockOnly(true);
    expect(vm.items!.map((p) => p.name), ['Maggi Kari']);

    vm.showCategory(null);
    vm.search('mil');
    expect(vm.items!.map((p) => p.name), ['Milo']);
    vm.dispose();
  });

  test('planner fixes typos and passes unknown words on to staff', () async {
    final products = FakeProducts()
      ..active = [
        product('Nescafe Latte', category: 'Drinks'),
        product('Maggi Kari'),
        product('Roti Kaya'),
      ];
    final planner = FakePlanner();
    final vm = BudgetPlannerViewModel(
      planner,
      products,
      CartViewModel(),
      'student-1',
    );
    await vm.suggest(budgetSen: 1000, wishes: 'nescaffe, keto, no spicy');
    expect(vm.usedWishes.fixed, {'nescaffe': 'nescafe'});
    expect(vm.unmatched, ['keto']);
    expect(planner.recorded, ['keto']);
    final names = vm.combos!.expand((c) => c.items).map((p) => p.name);
    expect(names, isNot(contains('Maggi Kari')));
    expect(
      vm.combos!.first.items.map((p) => p.name),
      contains('Nescafe Latte'),
    );
    vm.dispose();
  });

  test('roles: crew are students who work; the owner does everything', () {
    final crew = person('ali', UserRoles.crew);
    final owner = person('aminah', UserRoles.staff);
    final student = person('siti', UserRoles.student);
    expect([crew.isStaff, crew.isCrew, crew.isOwner], [true, true, false]);
    expect([owner.isStaff, owner.isCrew, owner.isOwner], [true, false, true]);
    expect([student.isStaff, student.isCrew], [false, false]);
  });

  test('crew may not open the owner pages', () {
    for (final loc in [
      '/staff/money',
      '/staff/close',
      '/staff/restock',
      '/staff/calendar',
      '/staff/reports',
      '/staff/product-new',
      '/staff/product/SK-000001',
      '/staff/accounts',
      '/staff/teach-ai',
    ]) {
      expect(isOwnerOnlyRoute(loc), isTrue, reason: loc);
    }
    for (final loc in [
      '/staff',
      '/staff/orders',
      '/staff/stock',
      '/staff/counter',
      '/staff/alerts',
      '/staff/products',
      '/staff/label/SK-000001',
      '/staff/more',
    ]) {
      expect(isOwnerOnlyRoute(loc), isFalse, reason: loc);
    }
  });

  test('team: owners, crew and who is still waiting to join', () async {
    final auth = FakeTeam();
    final vm = StaffAccountsViewModel(auth, 'aminah');
    expect(vm.loading, isTrue);
    final ali = person('ali', UserRoles.crew, email: 'Ali@uts.edu.my');
    auth.team.add([person('aminah', UserRoles.staff), ali]);
    auth.invites.add([
      (email: 'ali@uts.edu.my', role: UserRoles.crew), // already joined
      (email: 'mei@uts.edu.my', role: UserRoles.crew),
    ]);
    await settle();
    expect(vm.owners.map((u) => u.uid), ['aminah']);
    expect(vm.crew.map((u) => u.uid), ['ali']);
    expect(vm.waiting.map((i) => i.email), ['mei@uts.edu.my']);
    expect(vm.isMe(vm.owners.single), isTrue);

    await vm.makeOwner(ali);
    expect(auth.roles['ali'], UserRoles.staff);
    await vm.removeFromTeam(ali);
    expect(auth.roles['ali'], UserRoles.student);
    vm.dispose();
  });

  test('cart survives Android closing the app, with fresh prices', () async {
    final store = FakeCartStore();
    final products = FakeProducts()
      ..active = [product('Milo', category: 'Drinks'), product('Bread')];
    final cart = CartViewModel(store: store, products: products);
    await cart.restoreFor('stu1');
    cart
      ..add(products.active[0], qty: 5)
      ..add(products.active[1])
      ..setNoPlasticBag(false);
    await settle();
    expect(store.saved?.uid, 'stu1');
    expect(store.saved?.lines, {'Milo': 5, 'Bread': 1});
    expect(store.saved?.noPlasticBag, isFalse);

    // Android closed the app. Since then Milo costs more and only 3 are
    // left, and the bread is sold out.
    products.active = [
      product('Milo', category: 'Drinks', priceSen: 350, stock: 3),
      product('Bread', stock: 0),
    ];
    final reopened = CartViewModel(store: store, products: products);
    await reopened.restoreFor('stu1');
    expect(reopened.lines.map((l) => (l.product.name, l.qty)), [('Milo', 3)]);
    expect(reopened.lines.single.unitPriceSen, 350);
    expect(reopened.noPlasticBag, isFalse);
    expect(store.saved?.lines, {'Milo': 3}); // saved as it is now
  });

  test("someone else's saved cart is not shown; sign-out forgets it", () async {
    final store = FakeCartStore()
      ..saved = (uid: 'stu1', lines: {'Milo': 2}, noPlasticBag: true);
    final products = FakeProducts()..active = [product('Milo')];
    final cart = CartViewModel(store: store, products: products);
    await cart.restoreFor('stu2');
    expect(cart.isEmpty, isTrue);
    await settle();
    expect(store.saved?.uid, 'stu2');
    expect(store.saved?.lines, isEmpty);

    cart.add(products.active.single);
    cart.forgetUser();
    await settle();
    expect(cart.isEmpty, isTrue);
    expect(store.saved, isNull);
  });

  test('the staff counter sale cart is never saved on the phone', () {
    final cart = CartViewModel()..add(product('Milo'));
    expect(cart.itemCount, 1); // no store: nothing to save, no error
  });
}
