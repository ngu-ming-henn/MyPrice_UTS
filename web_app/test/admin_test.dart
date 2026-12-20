import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart' show DocumentSnapshot;
import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartshop/core/constants.dart';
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
import 'package:smartshop_admin/theme.dart';
import 'package:smartshop_admin/viewmodels/admin_analytics_view_model.dart';
import 'package:smartshop_admin/viewmodels/admin_dashboard_view_model.dart';
import 'package:smartshop_admin/viewmodels/admin_settings_view_model.dart';
import 'package:smartshop_admin/viewmodels/admin_users_view_model.dart';
import 'package:smartshop_admin/widgets/admin_widgets.dart';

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

/// Window sizes: a laptop, a tablet held both ways and a phone.
const laptop = Size(1440, 1000),
    tabletWide = Size(1180, 820),
    tabletTall = Size(820, 1180),
    phone = Size(390, 844);

/// The app's light and dark themes, following [settings] like the real one.
Widget themed(AdminSettingsViewModel settings, Widget home) =>
    ListenableBuilder(
      listenable: settings,
      builder: (_, _) => MaterialApp(
        theme: buildAdminTheme(useGoogleFonts: false),
        darkTheme: buildAdminTheme(
          brightness: Brightness.dark,
          useGoogleFonts: false,
        ),
        themeMode: settings.themeMode,
        locale: const Locale(AppStrings.english),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: home,
      ),
    );

/// Settings kept in a fake browser storage holding [saved].
Future<AdminSettingsViewModel> settingsWith([
  Map<String, Object> saved = const {},
]) async {
  SharedPreferences.setMockInitialValues(saved);
  return AdminSettingsViewModel(await SharedPreferences.getInstance());
}

/// Opens [page] in the admin shell on a [size] window (a laptop unless
/// said) and checks the accessibility guidelines: labelled buttons, 48 px
/// targets, contrast. [saved] is what the browser kept, e.g. dark mode.
Future<AdminSettingsViewModel> open<T extends ChangeNotifier>(
  WidgetTester tester,
  T Function() create,
  Widget page, {
  AppUser? me,
  String location = '/',
  Size size = laptop,
  Map<String, Object> saved = const {},
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final settings = await settingsWith(saved);
  final semantics = tester.ensureSemantics();
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => SignedIn(FakeAuth(), me ?? people.first),
        ),
        ChangeNotifierProvider.value(value: settings),
      ],
      child: themed(
        settings,
        AdminShell(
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
  return settings;
}

/// Opens the Dashboard, Users or Analytics page.
Future<AdminSettingsViewModel> openPage(
  WidgetTester t,
  String page, {
  Size size = laptop,
  Map<String, Object> saved = const {},
}) => switch (page) {
  'Dashboard' => open(
    t,
    () => AdminDashboardViewModel(FakeAuth(), FakeOrders(), clock: () => now),
    const DashboardScreen(),
    size: size,
    saved: saved,
  ),
  'Users' => open(
    t,
    () => AdminUsersViewModel(FakeAuth(), 'admin', clock: () => now),
    const UsersScreen(),
    location: '/users',
    size: size,
    saved: saved,
  ),
  _ => open(
    t,
    () => AdminAnalyticsViewModel(FakeOrders(), FakeProducts(), now: now),
    const AnalyticsScreen(),
    location: '/analytics',
    size: size,
    saved: saved,
  ),
};

/// Where the top bar starts: right of the side menu.
double menuWidth(WidgetTester tester) =>
    tester.getTopLeft(find.byType(AppBar)).dx;

/// The card around [text].
Finder cardOf(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(Card)).first;

Brightness shownBrightness(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(AdminShell))).brightness;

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
    const sizes = {
      'laptop': laptop,
      'tablet (landscape)': tabletWide,
      'tablet (portrait)': tabletTall,
      'phone': phone,
    };
    for (final page in ['Dashboard', 'Users', 'Analytics']) {
      for (final MapEntry(key: screen, value: size) in sizes.entries) {
        for (final mode in ['light', 'dark']) {
          testWidgets('$page on a $screen in $mode mode', (t) async {
            await openPage(
              t,
              page,
              size: size,
              saved: {AdminSettingsViewModel.themeKey: mode},
            );
            expect(shownBrightness(t).name, mode);
            expect(
              find.text(switch (page) {
                'Dashboard' => 'Total users',
                'Users' => 'User admin (you)',
                _ => 'Sales analytics',
              }),
              findsOneWidget,
            );
          });
        }
      }
    }
    testWidgets('an account that is not an admin is turned away', (t) async {
      await open(t, () => ValueNotifier(0), const SizedBox(), me: people[1]);
      expect(find.text('This account is not an admin'), findsOneWidget);
    });
    testWidgets('Login, and light or dark before logging in', (t) async {
      t.view.physicalSize = laptop;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final settings = await settingsWith();
      await t.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>(
              create: (_) => AuthViewModel(FakeAuth()),
            ),
            ChangeNotifierProvider.value(value: settings),
          ],
          child: themed(settings, const LoginScreen()),
        ),
      );
      await t.tap(find.text('Log in'));
      await t.pump();
      expect(find.text('Enter your email'), findsOneWidget);
      await t.tap(find.byTooltip('Dark mode'));
      await t.pumpAndSettle();
      expect(settings.themeMode, ThemeMode.dark);
      expect(find.byTooltip('Light mode'), findsOneWidget);
    });
  });

  group('big screens', () {
    testWidgets('panels side by side are as tall as each other', (t) async {
      await openPage(t, 'Dashboard');
      for (final (a, b) in [
        ('New accounts per day', 'Users by role'),
        ('Last opened the app', 'Newest accounts'),
      ]) {
        expect(t.getTopLeft(cardOf(a)).dy, t.getTopLeft(cardOf(b)).dy);
        expect(t.getSize(cardOf(a)).height, t.getSize(cardOf(b)).height);
      }
    });

    testWidgets('on an upright tablet they go one under the other', (t) async {
      await openPage(t, 'Dashboard', size: tabletTall);
      expect(
        t.getTopLeft(cardOf('Users by role')).dy,
        greaterThan(t.getBottomLeft(cardOf('New accounts per day')).dy),
      );
    });

    testWidgets('KPI cards share the rows evenly, never 5 and 1', (t) async {
      for (final size in [const Size(1920, 1080), laptop, tabletWide, phone]) {
        await openPage(t, 'Analytics', size: size);
        final cards = find.byType(KpiCard);
        final perRow = <double, int>{};
        for (var i = 0; i < 6; i++) {
          final y = t.getTopLeft(cards.at(i)).dy;
          perRow[y] = (perRow[y] ?? 0) + 1;
        }
        expect(perRow.values.toSet(), hasLength(1), reason: '$size: $perRow');
      }
    });

    testWidgets('very wide screens keep the page a readable width', (t) async {
      await openPage(t, 'Dashboard', size: const Size(2560, 1300));
      expect(t.getSize(find.byType(CardGrid)).width, lessThanOrEqualTo(1600));
    });
  });

  group('side menu', () {
    testWidgets('folds to icons and opens again, and is remembered', (t) async {
      final settings = await openPage(t, 'Dashboard');
      expect(menuWidth(t), menuOpenWidth);
      expect(find.byTooltip('Analytics'), findsNothing);

      await t.tap(find.byTooltip('Fold the menu'));
      // Every frame of the slide fits: the words fade, nothing overflows.
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 30));
        expect(t.takeException(), isNull);
      }
      await t.pumpAndSettle();
      expect(menuWidth(t), menuFoldedWidth);
      expect(settings.menuFolded, isTrue);
      // Folded, each icon tells its page's name.
      expect(find.byTooltip('Analytics'), findsOneWidget);

      await t.tap(find.byTooltip('Open the menu'));
      for (var i = 0; i < 12; i++) {
        await t.pump(const Duration(milliseconds: 30));
        expect(t.takeException(), isNull);
      }
      await t.pumpAndSettle();
      expect(menuWidth(t), menuOpenWidth);
      expect(settings.menuFolded, isFalse);
    });

    testWidgets('starts folded on a tablet and as a drawer on a phone', (
      t,
    ) async {
      await openPage(t, 'Dashboard', size: tabletWide);
      expect(menuWidth(t), menuFoldedWidth);
      await openPage(t, 'Dashboard', size: phone);
      expect(menuWidth(t), 0);
      expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    });

    testWidgets('stays open on a tablet once the admin opened it', (t) async {
      await openPage(
        t,
        'Dashboard',
        size: tabletWide,
        saved: {AdminSettingsViewModel.menuKey: false},
      );
      expect(menuWidth(t), menuOpenWidth);
    });
  });

  testWidgets('light and dark mode switch and are remembered', (t) async {
    final settings = await openPage(t, 'Dashboard');
    // The computer's setting until the admin picks one (light in tests).
    expect(settings.themeMode, ThemeMode.system);
    expect(shownBrightness(t), Brightness.light);

    await t.tap(find.byTooltip('Dark mode'));
    await t.pumpAndSettle();
    expect(shownBrightness(t), Brightness.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AdminSettingsViewModel.themeKey), 'dark');

    await t.tap(find.byTooltip('Light mode'));
    await t.pumpAndSettle();
    expect(shownBrightness(t), Brightness.light);
    expect(prefs.getString(AdminSettingsViewModel.themeKey), 'light');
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
