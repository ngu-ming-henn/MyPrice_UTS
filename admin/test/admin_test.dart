import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' show DocumentSnapshot;
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/l10n/strings.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/services/auth_service.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/viewmodels/auth_view_model.dart';
import 'package:smartshop_admin/screens/analytics_screen.dart';
import 'package:smartshop_admin/screens/dashboard_screen.dart';
import 'package:smartshop_admin/screens/login_screen.dart';
import 'package:smartshop_admin/screens/shell.dart';
import 'package:smartshop_admin/screens/users_screen.dart';
import 'package:smartshop_admin/viewmodels/admin_analytics_view_model.dart';
import 'package:smartshop_admin/viewmodels/admin_dashboard_view_model.dart';
import 'package:smartshop_admin/viewmodels/admin_users_view_model.dart';

final now = DateTime(2026, 12, 20, 15);

AppUser person(
  String uid,
  String role, {
  int joinedDaysAgo = 40,
  int? seenDaysAgo,
}) => AppUser(
  uid: uid,
  name: 'User $uid',
  email: '$uid@student.uts.edu.my',
  studentId: role == UserRoles.student ? 'BCS$uid' : '',
  role: role,
  greenPoints: 10,
  walletSen: 1850,
  createdAt: now.subtract(Duration(days: joinedDaysAgo)),
  lastSeenAt: seenDaysAgo == null
      ? null
      : now.subtract(Duration(days: seenDaysAgo, hours: 1)),
);

final people = [
  person('admin', UserRoles.admin, seenDaysAgo: 0),
  person('owner', UserRoles.staff, seenDaysAgo: 1),
  person('crew', UserRoles.crew, seenDaysAgo: 10),
  person('s1', UserRoles.student, joinedDaysAgo: 2, seenDaysAgo: 0),
  person('s2', UserRoles.student, joinedDaysAgo: 3),
];

final milo = Product(
  barcode: 'milo',
  name: 'Milo Ais (cup)',
  category: 'Drinks',
  priceSen: 300,
  stock: 20,
  lowStockThreshold: 5,
);

Order order(String id, DateTime at, {String status = OrderStatus.collected}) =>
    Order(
      id: id,
      type: OrderType.preorder,
      userId: 's1',
      customerName: 'User s1',
      items: const [
        OrderItem(
          productId: 'milo',
          name: 'Milo Ais (cup)',
          unitPriceSen: 300,
          qty: 2,
          isSaveFood: false,
        ),
      ],
      totalSen: 600,
      status: status,
      noPlasticBag: true,
      pickupCode: 'ABC234',
      pointsEarned: 5,
      paymentMethod: PaymentMethod.wallet,
      paidInApp: true,
      createdAt: at,
      collectedAt: status == OrderStatus.collected ? at : null,
    );

final orders = [
  order('o1', DateTime(2026, 12, 20, 10)),
  order('o2', DateTime(2026, 12, 19, 12)),
  order('o3', DateTime(2026, 12, 20, 11), status: OrderStatus.ready),
];

class FakeAuth implements AuthService {
  final roles = <String, String>{};
  final resets = <String>[];

  @override
  Stream<User?> authStateChanges() => const Stream.empty();
  @override
  Stream<List<AppUser>> watchAllUsers() => Stream.value(people);
  @override
  Future<void> setRole(AppUser user, String role) async =>
      roles[user.uid] = role;
  @override
  Future<void> sendPasswordReset(String email) async => resets.add(email);
  @override
  Stream<DocumentSnapshot<Map<String, dynamic>>> watchUserDoc(String uid) =>
      const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeOrders implements OrderService {
  @override
  Stream<List<Order>> watchOrdersSince(DateTime since) => Stream.value(orders);
  @override
  Stream<List<Order>> watchCollectedSince(DateTime since) =>
      Stream.value(orders);
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

class FakeProducts implements ProductService {
  @override
  Stream<List<Product>> watchAllProducts() => Stream.value([milo]);
  @override
  Stream<Map<String, int>> watchCostPrices() => Stream.value({'milo': 150});
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Signed in as the admin.
class SignedIn extends AuthViewModel {
  SignedIn(super.service, this._me);
  final AppUser _me;
  @override
  AuthStatus get status => AuthStatus.signedIn;
  @override
  AppUser? get user => _me;
}

Future<void> settle() => Future<void>.delayed(Duration.zero);

/// Opens [page] in the admin shell on a laptop-sized window and checks the
/// accessibility guidelines: labelled buttons, 48 px targets, contrast.
Future<void> open<T extends ChangeNotifier>(
  WidgetTester tester,
  T Function() create,
  Widget page, {
  AppUser? me,
  String location = '/',
}) async {
  tester.view.physicalSize = const Size(1440, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final semantics = tester.ensureSemantics();
  await tester.pumpWidget(
    ChangeNotifierProvider<AuthViewModel>(
      create: (_) => SignedIn(FakeAuth(), me ?? people.first),
      child: MaterialApp(
        theme: buildAppTheme(useGoogleFonts: false),
        locale: const Locale(AppStrings.english),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: AdminShell(
          location: location,
          child: ChangeNotifierProvider<T>(
            create: (_) => create(),
            child: page,
          ),
        ),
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
  semantics.dispose();
}

void main() {
  group('Users', () {
    test('filters by role, active and search', () async {
      final vm = AdminUsersViewModel(FakeAuth(), 'admin', clock: () => now);
      await settle();
      expect(vm.count(null), 5);
      expect(vm.count(UserRoles.student), 2);
      expect(vm.activeCount, 3); // admin, owner, s1
      expect(vm.users.first.role, UserRoles.admin); // admins first

      vm.filter(UserRoles.student);
      expect(vm.users.map((u) => u.uid), ['s1', 's2']);
      vm.setActiveOnly(true);
      expect(vm.users.map((u) => u.uid), ['s1']);
      vm
        ..filter(null)
        ..setActiveOnly(false)
        ..search('BCSs2');
      expect(vm.users.single.uid, 's2');
      vm.dispose();
    });

    test(
      'role changes and password resets; never an admin or yourself',
      () async {
        final auth = FakeAuth();
        final vm = AdminUsersViewModel(auth, 'admin', clock: () => now);
        await settle();
        final admin = people[0], crew = people[2], s1 = people[3];
        expect(vm.canChangeRole(admin), isFalse);
        expect(vm.canChangeRole(crew), isTrue);
        expect(() => vm.setRole(admin, UserRoles.student), throwsStateError);

        await vm.setRole(crew, UserRoles.staff);
        expect(auth.roles, {'crew': UserRoles.staff});
        await vm.sendPasswordReset(s1);
        expect(auth.resets, ['s1@student.uts.edu.my']);
        vm.dispose();
      },
    );
  });

  test('dashboard: users, active, sign-ups and today', () async {
    final vm = AdminDashboardViewModel(
      FakeAuth(),
      FakeOrders(),
      clock: () => now,
    );
    await settle();
    expect(vm.totalUsers, 5);
    expect(vm.newThisWeek, 2);
    expect(vm.activeUsers, 3);
    expect(vm.activePct, 60);
    expect(vm.signUps.length, AdminDashboardViewModel.days);
    expect(vm.signUps.last.day, DateTime(2026, 12, 20));
    expect(vm.lastSeenGroups.first, ('Today', 2));
    expect(vm.salesTodaySen, 600);
    expect(vm.ordersToday, 1);
    expect(vm.waiting, 1);
    expect(vm.recentUsers.first.uid, 's1');
    vm.dispose();
  });

  group('pages open, readable and accessible', () {
    testWidgets('Dashboard', (t) async {
      await open(
        t,
        () =>
            AdminDashboardViewModel(FakeAuth(), FakeOrders(), clock: () => now),
        const DashboardScreen(),
      );
      expect(find.text('Total users'), findsOneWidget);
    });
    testWidgets('Users', (t) async {
      await open(
        t,
        () => AdminUsersViewModel(FakeAuth(), 'admin', clock: () => now),
        const UsersScreen(),
        location: '/users',
      );
      expect(find.text('User admin (you)'), findsOneWidget);
    });
    testWidgets('Analytics', (t) async {
      await open(
        t,
        () => AdminAnalyticsViewModel(FakeOrders(), FakeProducts(), now: now),
        const AnalyticsScreen(),
        location: '/analytics',
      );
      expect(find.text('Sales analytics'), findsOneWidget);
    });
    testWidgets('an account that is not an admin is turned away', (t) async {
      await open(t, () => ValueNotifier(0), const SizedBox(), me: people[1]);
      expect(find.text('This account is not an admin'), findsOneWidget);
    });
    testWidgets('Login', (t) async {
      t.view.physicalSize = const Size(1440, 1000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(FakeAuth()),
          child: MaterialApp(
            theme: buildAppTheme(useGoogleFonts: false),
            home: const LoginScreen(),
          ),
        ),
      );
      await t.tap(find.text('Log in'));
      await t.pump();
      expect(find.text('Enter your email'), findsOneWidget);
    });
  });

  test('MVVM: pages and widgets never use services or Firebase', () {
    final bad = <String>[];
    for (final folder in ['lib/screens', 'lib/widgets']) {
      for (final f in Directory(folder).listSync(recursive: true)) {
        if (f is! File || !f.path.endsWith('.dart')) continue;
        if (RegExp(r"services/|package:cloud_firestore|package:firebase_auth")
            .hasMatch(f.readAsStringSync())) {
          bad.add(f.path);
        }
      }
    }
    expect(bad, isEmpty);
  });
}
