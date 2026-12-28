import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/core/utils/photo_cut.dart';
import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/l10n/strings.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/money.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/models/product_photo.dart';
import 'package:smartshop/models/stock_movement.dart';
import 'package:smartshop/screens/common/add_card_screen.dart';
import 'package:smartshop/screens/common/payment_methods_screen.dart';
import 'package:smartshop/screens/common/profile_screen.dart';
import 'package:smartshop/screens/common/receipt_screen.dart';
import 'package:smartshop/screens/staff/alerts_screen.dart';
import 'package:smartshop/screens/staff/campus_calendar_screen.dart';
import 'package:smartshop/screens/staff/close_shop_screen.dart';
import 'package:smartshop/screens/staff/dashboard_screen.dart';
import 'package:smartshop/screens/staff/money_screen.dart';
import 'package:smartshop/screens/staff/more_screen.dart';
import 'package:smartshop/screens/staff/orders_queue_screen.dart';
import 'package:smartshop/screens/staff/product_form_screen.dart';
import 'package:smartshop/screens/staff/products_screen.dart';
import 'package:smartshop/screens/staff/qr_label_screen.dart';
import 'package:smartshop/screens/staff/reports_screen.dart';
import 'package:smartshop/screens/staff/restock_screen.dart';
import 'package:smartshop/screens/staff/staff_accounts_screen.dart';
import 'package:smartshop/screens/staff/stock_screen.dart';
import 'package:smartshop/screens/staff/teach_ai_screen.dart';
import 'package:smartshop/screens/student/assistant_screen.dart';
import 'package:smartshop/screens/student/cart_screen.dart';
import 'package:smartshop/screens/student/green_points_screen.dart';
import 'package:smartshop/screens/student/home_screen.dart';
import 'package:smartshop/screens/student/my_orders_screen.dart';
import 'package:smartshop/screens/student/order_detail_screen.dart';
import 'package:smartshop/screens/student/order_placed_screen.dart';
import 'package:smartshop/screens/student/product_detail_screen.dart';
import 'package:smartshop/screens/student/product_list_screen.dart';
import 'package:smartshop/screens/student/student_shell.dart';
import 'package:smartshop/services/auth_service.dart';
import 'package:smartshop/services/budget_planner_service.dart';
import 'package:smartshop/services/card_store.dart';
import 'package:smartshop/services/expiry_scan_service.dart';
import 'package:smartshop/services/money_service.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/payment_gateway.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/services/speech_service.dart';
import 'package:smartshop/services/stock_service.dart';
import 'package:smartshop/viewmodels/auth_view_model.dart';
import 'package:smartshop/viewmodels/cart_view_model.dart';
import 'package:smartshop/viewmodels/common/order_view_model.dart';
import 'package:smartshop/viewmodels/settings_view_model.dart';
import 'package:smartshop/viewmodels/wallet_view_model.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:smartshop/viewmodels/staff/alerts_view_model.dart';
import 'package:smartshop/viewmodels/staff/campus_calendar_view_model.dart';
import 'package:smartshop/viewmodels/staff/close_shop_view_model.dart';
import 'package:smartshop/viewmodels/staff/dashboard_view_model.dart';
import 'package:smartshop/viewmodels/staff/money_view_model.dart';
import 'package:smartshop/viewmodels/staff/more_view_model.dart';
import 'package:smartshop/viewmodels/staff/orders_queue_view_model.dart';
import 'package:smartshop/viewmodels/staff/product_form_view_model.dart';
import 'package:smartshop/viewmodels/staff/products_view_model.dart';
import 'package:smartshop/viewmodels/staff/qr_label_view_model.dart';
import 'package:smartshop/viewmodels/staff/reports_view_model.dart';
import 'package:smartshop/viewmodels/staff/restock_view_model.dart';
import 'package:smartshop/viewmodels/staff/staff_accounts_view_model.dart';
import 'package:smartshop/viewmodels/staff/stock_view_model.dart';
import 'package:smartshop/viewmodels/staff/teach_ai_view_model.dart';
import 'package:smartshop/viewmodels/student/assistant_view_model.dart';
import 'package:smartshop/viewmodels/student/checkout_view_model.dart';
import 'package:smartshop/viewmodels/student/green_points_view_model.dart';
import 'package:smartshop/viewmodels/student/home_view_model.dart';
import 'package:smartshop/viewmodels/student/my_orders_view_model.dart';
import 'package:smartshop/viewmodels/student/product_detail_view_model.dart';
import 'package:smartshop/viewmodels/student/product_list_view_model.dart';

// Every screen is opened the way the router builds it (View + ViewModel)
// over fake services: catches a missing ViewModel or a ViewModel that
// redraws while the page is still being built.

final maggi = Product(
  barcode: 'SK-000009',
  name: 'Maggi Kari',
  category: 'Food',
  priceSen: 1000,
  stock: 3,
  lowStockThreshold: 5,
  expiryDate: DateTime.now().add(const Duration(days: 2)),
  description: 'Spicy curry noodles.',
);

final ready = Order(
  id: 'order-1',
  type: OrderType.preorder,
  userId: 'student-1',
  customerName: 'Test1',
  items: const [
    OrderItem(
      productId: 'SK-000009',
      name: 'Maggi Kari',
      unitPriceSen: 1000,
      qty: 1,
      isSaveFood: false,
    ),
  ],
  totalSen: 1000,
  status: OrderStatus.ready,
  noPlasticBag: true,
  pickupCode: 'ABC234',
  pointsEarned: 5,
  createdAt: DateTime.now(),
);

/// Paid today by cash: gives the Money and Close shop screens numbers.
final sold = Order(
  id: 'order-2',
  type: OrderType.counter,
  userId: null,
  customerName: null,
  items: const [
    OrderItem(
      productId: 'SK-000009',
      name: 'Maggi Kari',
      unitPriceSen: 1000,
      qty: 2,
      isSaveFood: false,
    ),
  ],
  totalSen: 2000,
  status: OrderStatus.collected,
  noPlasticBag: false,
  pickupCode: null,
  pointsEarned: 0,
  paymentMethod: PaymentMethod.cash,
  createdAt: DateTime.now(),
  collectedAt: DateTime.now(),
);

/// A day closed last week, RM 2.40 short.
final lastWeek = DayClosing(
  day: dateOnly(DateTime.now().subtract(const Duration(days: 7))),
  salesSen: 12000,
  cashSen: 8000,
  qrSen: 4000,
  costSen: 8400,
  profitSen: 3600,
  orderCount: 30,
  wasteSen: 140,
  saveFoodSen: 300,
  floatSen: 5000,
  countedSen: 12760,
  products: {
    maggi.barcode: const ClosingLine(
      name: 'Maggi Kari',
      units: 12,
      salesSen: 12000,
      costSen: 8400,
    ),
  },
  closedAt: DateTime.now().subtract(const Duration(days: 7)),
  sample: true,
);

class FakeProducts implements ProductService {
  @override
  Stream<List<Product>> watchAllProducts() => Stream.value([maggi]);
  @override
  Stream<Map<String, int>> watchCostPrices() =>
      Stream.value({maggi.barcode: 700});
  @override
  Future<int?> getCostPrice(String barcode) async => 700;
  @override
  Stream<List<Product>> watchActiveProducts() => Stream.value([maggi]);
  @override
  Future<List<Product>> getActiveProducts() async => [maggi];
  @override
  Stream<Product?> watchProduct(String barcode) => Stream.value(maggi);
  @override
  Future<Product?> findByBarcode(String code) async => maggi;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// A pack photo the way the app saves it (see photo_cut.dart).
CutoutPhoto packPhoto(int red) {
  final picture = img.Image(width: 90, height: 120, numChannels: 4);
  for (final p in picture) {
    final inside = p.x >= 15 && p.x < 75 && p.y >= 10 && p.y < 110;
    p
      ..r = inside ? red : 0
      ..g = inside ? 60 : 0
      ..b = inside ? 40 : 0
      ..a = inside ? 255 : 0;
  }
  return cutOutPhoto(img.encodePng(picture)).photo;
}

/// Maggi photographed by the owner from the front and the right side.
class PhotoProducts extends FakeProducts {
  final front = packPhoto(200);

  @override
  Stream<Product?> watchProduct(String barcode) => Stream.value(
    Product(
      barcode: maggi.barcode,
      name: maggi.name,
      category: maggi.category,
      priceSen: maggi.priceSen,
      stock: maggi.stock,
      lowStockThreshold: maggi.lowStockThreshold,
      description: maggi.description,
      thumb: thumbnailOf(front),
      photoSides: const ['front', 'right'],
      photoVersion: 1,
    ),
  );
  @override
  Stream<Map<String, CutoutPhoto>> watchSidePhotos(String barcode) =>
      Stream.value({'front': front, 'right': packPhoto(120)});
}

class FakeOrders implements OrderService {
  @override
  Stream<List<Order>> watchQueue() => Stream.value([ready]);
  @override
  Stream<List<Order>> watchOrdersSince(DateTime since) => Stream.value([ready]);
  @override
  Stream<List<Order>> watchCollectedSince(DateTime since) =>
      Stream.value([sold]);
  @override
  Stream<List<Order>> watchMyOrders(String uid) => Stream.value([ready]);
  @override
  Stream<Order?> watchOrder(String id) => Stream.value(ready);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeStock implements StockService {
  @override
  Stream<List<StockMovement>> watchRecentMovements({int limit = 30}) =>
      Stream.value(const []);
  @override
  Stream<List<StockMovement>> watchMovementsSince(DateTime since) =>
      Stream.value(const []);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeMoney implements MoneyService {
  FakeMoney({this.closedToday});
  final DayClosing? closedToday;

  @override
  Stream<DayClosing?> watchClosing(DateTime day) => Stream.value(closedToday);
  @override
  Stream<List<DayClosing>> watchClosingsSince(DateTime since) =>
      Stream.value([lastWeek]);
  @override
  Stream<Map<String, String>> watchCalendar() => Stream.value({
    weekId(DateTime.now().add(const Duration(days: 7))): WeekType.exam,
    weekId(lastWeek.day): WeekType.exam,
  });
  @override
  Future<DayClosing?> lastClosingBefore(DateTime day) async => lastWeek;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// The owner's money data: crew screens must never ask for it.
class NoMoney implements MoneyService {
  @override
  dynamic noSuchMethod(Invocation i) =>
      throw StateError('Crew asked for owner data: ${i.memberName}');
}

class FakeAuth implements AuthService {
  @override
  Stream<User?> authStateChanges() => const Stream.empty();
  @override
  Stream<List<AppUser>> watchTeam() => Stream.value(const [
    AppUser(
      uid: 'staff-1',
      name: 'Aminah',
      email: 'aminah@uts.edu.my',
      studentId: '',
      role: UserRoles.staff,
      greenPoints: 0,
    ),
    AppUser(
      uid: 'crew-1',
      name: 'Ali',
      email: 'ali@uts.edu.my',
      studentId: 'BCS2301',
      role: UserRoles.crew,
      greenPoints: 10,
    ),
  ]);
  @override
  Stream<List<TeamInvite>> watchInvites() =>
      Stream.value(const [(email: 'new@uts.edu.my', role: UserRoles.crew)]);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// The real planner (suggest) over fake data.
class FakePlanner extends BudgetPlannerService {
  @override
  Stream<List<WishWord>> watchUnmatchedWords() => Stream.value([
    WishWord('keto', 5, DateTime.now()),
    const WishWord('coke', 2, null),
  ]);
  @override
  Future<Map<String, int>> myPurchaseCounts(String uid) async => const {};
  @override
  Future<void> recordUnmatchedWords(List<String> words) async {}
}

/// A phone without a speech recogniser: the assistant offers typing.
class NoSpeech implements SpeechService {
  @override
  Future<bool> init() async => false;
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeExpiry implements ExpiryScanService {
  @override
  Future<void> dispose() async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

final products = FakeProducts();
final orders = FakeOrders();
final stock = FakeStock();
final money = FakeMoney();

/// Signed in as [me], e.g. crew shopping for themselves.
class SignedInAs extends AuthViewModel {
  SignedInAs(this.me) : super(FakeAuth());
  final AppUser me;
  @override
  AuthStatus get status => AuthStatus.signedIn;
  @override
  AppUser? get user => me;
  @override
  bool get isStaff => me.isStaff;
  @override
  bool get isOwner => me.isOwner;
  @override
  bool get isCrew => me.isCrew;
}

/// [page] as the only page of a GoRouter, for pages that ask whether they
/// can go back.
Widget routed(Widget page) => Router.withConfig(
  config: GoRouter(
    routes: [GoRoute(path: '/', builder: (_, _) => page)],
  ),
);

/// Remembers the WhatsApp numbers the owner saves.
class PhoneAuth extends FakeAuth {
  final saved = <String, String>{};
  @override
  Future<void> setPhone(String uid, String phone) async => saved[uid] = phone;
}

/// Records the link instead of opening WhatsApp.
class FakeLauncher extends Fake
    with MockPlatformInterfaceMixin
    implements UrlLauncherPlatform {
  String? opened;
  @override
  Future<bool> canLaunch(String url) async => true;
  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened = url;
    return true;
  }

  /// The message in the opened link.
  String get text => Uri.parse(opened!).queryParameters['text']!;
}

const ownerAminah = AppUser(
  uid: 'staff-1',
  name: 'Aminah',
  email: 'aminah@uts.edu.my',
  studentId: '',
  role: UserRoles.staff,
  greenPoints: 0,
);

const crewAli = AppUser(
  uid: 'crew-1',
  name: 'Ali',
  email: 'ali@uts.edu.my',
  studentId: 'BCS2301',
  role: UserRoles.crew,
  greenPoints: 10,
);

/// Opens [view] with its ViewModel, like `_mvvm` in core/router.dart, and
/// checks Android's accessibility guidelines (Topic 3): every button has a
/// label for TalkBack, is at least 48 x 48 px, and text has enough contrast.
/// [me] signs someone in; [check] runs before the page closes.
Future<void> open<T extends ChangeNotifier>(
  WidgetTester tester,
  T Function(BuildContext c) create,
  Widget view, {
  AppUser? me,
  FutureOr<void> Function()? check,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final semantics = tester.ensureSemantics();
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => SettingsViewModel(prefs)),
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) =>
              me == null ? AuthViewModel(FakeAuth()) : SignedInAs(me),
        ),
        ChangeNotifierProvider(create: (_) => CartViewModel()),
        ChangeNotifierProvider(
          create: (_) => WalletViewModel(
            CardStore(prefs),
            SandboxGateway(delay: Duration.zero),
            uid: () => 'student-1',
          ),
        ),
      ],
      child: MaterialApp(
        theme: buildAppTheme(useGoogleFonts: false),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: ChangeNotifierProvider<T>(create: create, child: view),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
  final error = tester.takeException();
  expect(
    error,
    isNull,
    reason: error is FlutterError ? error.toStringDeep() : '$error',
  );
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(textContrastGuideline));
  await check?.call();
  semantics.dispose();
  await tester.pumpWidget(const SizedBox()); // close: stop timers, streams
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  group('crew shopping for themselves', () {
    testWidgets('the profile circle switches crew back to work', (t) async {
      HomeViewModel home(BuildContext _) =>
          HomeViewModel(products, orders, 'crew-1');
      await open(
        t,
        home,
        const StudentHomeScreen(),
        me: crewAli,
        check: () async {
          // The circle has the work badge and offers the modes.
          await t.tap(find.bySemanticsLabel('Profile and work'));
          // Home keeps animating (carousel), so no pumpAndSettle.
          await t.pump();
          await t.pump(const Duration(milliseconds: 600));
          expect(find.text('Back to work'), findsOneWidget);
          expect(find.text('You are here'), findsOneWidget);
        },
      );
      // Students: just their profile, no badge.
      await open(
        t,
        home,
        const StudentHomeScreen(),
        check: () {
          expect(find.bySemanticsLabel('Profile and work'), findsNothing);
          expect(find.bySemanticsLabel('Profile'), findsOneWidget);
        },
      );
    });

    testWidgets('Profile goes back to work, but not inside the staff app', (
      t,
    ) async {
      await open(
        t,
        (_) => ValueNotifier(0),
        routed(const ProfileScreen()),
        me: crewAli,
        check: () => expect(find.text('Back to work'), findsOneWidget),
      );
      await open(
        t,
        (_) => ValueNotifier(0),
        routed(const ProfileScreen(inStaffApp: true)),
        me: crewAli,
        check: () => expect(find.text('Back to work'), findsNothing),
      );
    });

    testWidgets('the bottom bar is the students\' one, the AI in the middle', (
      t,
    ) async {
      await open(
        t,
        (_) => ValueNotifier(0),
        const StudentShell(location: '/home', child: SizedBox.expand()),
        me: crewAli,
        check: () {
          expect(find.text('Work'), findsNothing);
          final middle =
              t.view.physicalSize.width / t.view.devicePixelRatio / 2;
          expect(t.getCenter(find.text('Ask AI')).dx, moreOrLessEquals(middle));
        },
      );
    });
  });

  group('WhatsApp lists straight to the crew', () {
    late FakeLauncher launcher;
    setUp(() => UrlLauncherPlatform.instance = launcher = FakeLauncher());

    testWidgets('Restock: pick Ali, type his number, his chat opens', (
      t,
    ) async {
      final auth = PhoneAuth();
      await open(
        t,
        (_) => RestockViewModel(
          products,
          orders,
          money,
          auth: auth,
          uid: 'staff-1',
        ),
        const RestockScreen(),
        me: ownerAminah,
        check: () async {
          await t.tap(find.byType(FloatingActionButton));
          await t.pumpAndSettle();
          // The crew, never yourself, then someone else (the supplier).
          expect(find.text('Ali'), findsOneWidget);
          expect(find.text('Aminah'), findsNothing);
          expect(find.text('Someone else'), findsOneWidget);

          await t.tap(find.text('Ali'));
          await t.pumpAndSettle();
          expect(find.text('WhatsApp number of Ali'), findsOneWidget);
          await t.enterText(find.byType(TextFormField), 'abc');
          await t.tap(find.text('Save and send'));
          await t.pump();
          expect(
            find.text('Enter a valid phone number, e.g. 012-345 6789'),
            findsOneWidget,
          );
          await t.enterText(find.byType(TextFormField), '012-345 6789');
          await t.tap(find.text('Save and send'));
          await t.pumpAndSettle();

          expect(auth.saved, {'crew-1': '012-345 6789'});
          expect(launcher.opened, startsWith('https://wa.me/60123456789?'));
          expect(launcher.text, startsWith('Hi Ali, please restock'));
          expect(launcher.text, contains('Maggi Kari'));
        },
      );
    });

    testWidgets('Alerts: the owner sends the low-stock list; crew cannot', (
      t,
    ) async {
      AlertsViewModel alerts(BuildContext _) =>
          AlertsViewModel(products, stock, 'staff-1', auth: PhoneAuth());
      await open(
        t,
        alerts,
        const AlertsScreen(),
        me: ownerAminah,
        check: () async {
          await t.tap(find.byTooltip('Send this list on WhatsApp'));
          await t.pumpAndSettle();
          await t.tap(find.text('Someone else'));
          await t.pumpAndSettle();
          expect(launcher.opened, startsWith('https://wa.me/?'));
          expect(launcher.text, startsWith('Running low at'));
          expect(launcher.text, contains('Maggi Kari: 3 left (min 5)'));
        },
      );
      await open(
        t,
        (_) => AlertsViewModel(products, stock, 'crew-1'),
        const AlertsScreen(),
        me: crewAli,
        check: () =>
            expect(find.byTooltip('Send this list on WhatsApp'), findsNothing),
      );
    });
  });

  group('student screens open with their ViewModel', () {
    testWidgets('Home', (t) async {
      await open(
        t,
        (_) => HomeViewModel(products, orders, 'student-1'),
        const StudentHomeScreen(),
      );
    });
    testWidgets('Product list', (t) async {
      await open(
        t,
        (_) => ProductListViewModel(products),
        const ProductListScreen(),
      );
    });
    testWidgets('SmartShop AI: waiting, then with an answer', (t) async {
      AssistantViewModel assistant(BuildContext c) => AssistantViewModel(
        NoSpeech(),
        products,
        orders,
        FakePlanner(),
        c.read<CartViewModel>(),
        'student-1',
        languageCode: 'en',
      );
      await open(t, assistant, const AssistantScreen());
      await open(
        t,
        assistant,
        const AssistantScreen(initialQuestion: 'Lunch under RM15, tak pedas'),
      );
      await open(
        t,
        assistant,
        const AssistantScreen(initialQuestion: 'Where is my order?'),
      );
    });
    testWidgets("Product page with the owner's photos", (t) async {
      await open(
        t,
        (c) => ProductDetailViewModel(
          PhotoProducts(),
          c.read<CartViewModel>(),
          maggi.barcode,
        ),
        const ProductDetailScreen(),
      );
    });
    testWidgets('Product page', (t) async {
      await open(
        t,
        (c) => ProductDetailViewModel(
          products,
          c.read<CartViewModel>(),
          maggi.barcode,
        ),
        const ProductDetailScreen(),
      );
    });
    testWidgets('Cart', (t) async {
      await open(
        t,
        (c) => CheckoutViewModel(
          orders,
          c.read<CartViewModel>(),
          c.read<AuthViewModel>(),
        ),
        const CartScreen(),
      );
    });
    testWidgets('My orders, order page, receipt, points', (t) async {
      await open(
        t,
        (_) => MyOrdersViewModel(orders, 'student-1'),
        const MyOrdersScreen(),
      );
      await open(
        t,
        (_) => OrderViewModel(orders, ready.id),
        const OrderDetailScreen(),
      );
      await open(
        t,
        (_) => OrderViewModel(orders, ready.id),
        const OrderPlacedScreen(),
      );
      // Paying in the app: the saved cards and adding one.
      await open(t, (_) => ChangeNotifier(), const PaymentMethodsScreen());
      await open(t, (_) => ChangeNotifier(), const AddCardScreen());
      await open(
        t,
        (_) => OrderViewModel(orders, ready.id),
        const ReceiptScreen(),
      );
      await open(
        t,
        (_) => GreenPointsViewModel(orders, 'student-1'),
        const GreenPointsScreen(),
      );
    });
  });

  group('staff screens open with their ViewModel', () {
    testWidgets('Dashboard for crew: no owner data', (t) async {
      await open(
        t,
        (_) => DashboardViewModel(
          products,
          orders,
          NoMoney(),
          'crew-1',
          isOwner: false,
        ),
        const DashboardScreen(),
      );
    });
    testWidgets('Dashboard', (t) async {
      await open(
        t,
        (_) => DashboardViewModel(products, orders, money, 'staff-1'),
        const DashboardScreen(),
      );
    });
    testWidgets('Orders queue', (t) async {
      await open(
        t,
        (_) => OrdersQueueViewModel(orders, 'staff-1'),
        const OrdersQueueScreen(),
      );
    });
    testWidgets('Products, new and edit form', (t) async {
      await open(t, (_) => ProductsViewModel(products), const ProductsScreen());
      await open(
        t,
        (_) => ProductFormViewModel(
          products,
          'staff-1',
          newBarcode: '9556001234567',
          expiryScanner: FakeExpiry(),
        ),
        const ProductFormScreen(),
      );
      await open(
        t,
        (_) => ProductFormViewModel(
          products,
          'staff-1',
          editBarcode: maggi.barcode,
          expiryScanner: FakeExpiry(),
        ),
        const ProductFormScreen(),
      );
    });
    testWidgets('Stock', (t) async {
      await open(
        t,
        (_) => StockViewModel(
          products,
          stock,
          'staff-1',
          expiryScanner: FakeExpiry(),
        ),
        const StockScreen(),
      );
    });
    testWidgets('Alerts', (t) async {
      await open(
        t,
        (_) => AlertsViewModel(products, stock, 'staff-1'),
        const AlertsScreen(),
      );
    });
    testWidgets('QR label', (t) async {
      await open(
        t,
        (_) => QrLabelViewModel(products, maggi.barcode),
        const QrLabelScreen(),
      );
    });
    testWidgets('Money, Close shop, Restock plan, Campus calendar', (t) async {
      await open(
        t,
        (_) => MoneyViewModel(orders, stock, products, money),
        const MoneyScreen(),
      );
      await open(
        t,
        (_) => CloseShopViewModel(orders, stock, products, money, 'staff-1'),
        const CloseShopScreen(),
      );
      // Already closed today: the saved summary is shown.
      await open(
        t,
        (_) => CloseShopViewModel(
          orders,
          stock,
          products,
          FakeMoney(closedToday: lastWeek),
          'staff-1',
        ),
        const CloseShopScreen(),
      );
      await open(
        t,
        (_) => RestockViewModel(products, orders, money),
        const RestockScreen(),
      );
      await open(
        t,
        (_) => CampusCalendarViewModel(money),
        const CampusCalendarScreen(),
      );
    });
    testWidgets('Reports, More, Staff accounts, Teach the AI', (t) async {
      await open(
        t,
        (_) => ReportsViewModel(orders, stock, products),
        const ReportsScreen(),
      );
      await open(
        t,
        (_) => MoreViewModel(products, money, 'staff-1'),
        const MoreScreen(),
      );
      await open(
        t,
        (_) => StaffAccountsViewModel(FakeAuth(), 'staff-1'),
        const StaffAccountsScreen(),
      );
      await open(
        t,
        (_) => TeachAiViewModel(FakePlanner()),
        const TeachAiScreen(),
      );
    });
  });
}
