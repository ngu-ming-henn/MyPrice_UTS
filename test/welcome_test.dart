import 'package:firebase_auth/firebase_auth.dart' show User;
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/router.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/l10n/strings.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/screens/auth/welcome_screen.dart';
import 'package:smartshop/services/auth_service.dart';
import 'package:smartshop/viewmodels/auth_view_model.dart';

class _NoFirebase implements AuthService {
  @override
  Stream<User?> authStateChanges() => const Stream.empty();
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Signs in and out as the test says.
class _Auth extends AuthViewModel {
  _Auth() : super(_NoFirebase());
  AppUser? me;
  AuthStatus state = AuthStatus.unknown;
  @override
  AppUser? get user => me;
  @override
  AuthStatus get status => state;

  void become(AppUser who) {
    me = who;
    state = AuthStatus.signedIn;
    notifyListeners();
  }

  void leave() {
    me = null;
    state = AuthStatus.signedOut;
    notifyListeners();
  }
}

AppUser person({
  String uid = 'stu1',
  String role = UserRoles.student,
  DateTime? joined,
}) => AppUser(
  uid: uid,
  name: 'Siti Aminah',
  email: 'siti@student.uts.edu.my',
  studentId: 'BCS2',
  role: role,
  greenPoints: 120,
  walletSen: 2000,
  createdAt: joined ?? DateTime(2026, 1, 5),
);

/// The app as in app.dart: a Home page, the welcome layer over it, for
/// [me] just signed in (with [lessMotion], the phone's setting).
Future<WelcomeGate> welcome(
  WidgetTester tester,
  AppUser me, {
  bool lessMotion = false,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final auth = _Auth()..become(me);
  final splash = SplashGate()..finish();
  final gate = WelcomeGate(auth, splash);
  addTearDown(gate.dispose);
  await tester.pumpWidget(
    ChangeNotifierProvider<AuthViewModel>.value(
      key: UniqueKey(), // a fresh app each time
      value: auth,
      child: MaterialApp(
        theme: buildAppTheme(useGoogleFonts: false),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: lessMotion),
          child: WelcomeLayer(gate: gate, child: child!),
        ),
        home: Scaffold(
          body: Center(
            child: ElevatedButton(onPressed: () {}, child: const Text('HOME')),
          ),
        ),
      ),
    ),
  );
  return gate;
}

void main() {
  testWidgets('welcomes back by name over Home, then lifts away', (
    tester,
  ) async {
    final gate = await welcome(tester, person());
    await tester.pump(const Duration(milliseconds: 2400));
    expect(gate.showing, isTrue);
    expect(find.text('Welcome back,'), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.textContaining('RM 20.00'), findsOneWidget);
    expect(find.textContaining('120 green points'), findsOneWidget);
    // Home is already open under it (but not tappable yet).
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('HOME').hitTestable(), findsNothing);

    // The animation is done after 3 s; the welcome stays until 5 s.
    await tester.pump(const Duration(seconds: 2));
    expect(gate.showing, isTrue);
    expect(find.text('Siti'), findsOneWidget);

    // Then the curtain lifts (0.65 s) and Home is there.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
    expect(gate.showing, isFalse);
    expect(find.byType(WelcomeScreen), findsNothing);
    expect(find.text('HOME').hitTestable(), findsOneWidget);
  });

  testWidgets('Skip (or a tap anywhere) goes on at once', (tester) async {
    final gate = await welcome(tester, person());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 700));
    expect(gate.showing, isFalse);
    expect(find.text('HOME').hitTestable(), findsOneWidget);
  });

  testWidgets('a new account is welcomed to SmartShop; staff see their role', (
    tester,
  ) async {
    await welcome(tester, person(joined: DateTime.now()));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('Welcome to SmartShop,'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));

    await welcome(tester, person(role: UserRoles.staff));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.textContaining('Owner'), findsOneWidget);
    expect(find.textContaining('RM 20.00'), findsNothing);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('less motion: all shown at once, still goes on', (tester) async {
    final gate = await welcome(tester, person(), lessMotion: true);
    await tester.pump();
    expect(find.text('Siti'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 4900));
    expect(gate.showing, isTrue); // 5 s to read it
    await tester.pump(const Duration(milliseconds: 200));
    expect(gate.showing, isFalse);
  });

  testWidgets('TalkBack labels, 48 px buttons, readable text; TalkBack '
      'does not read Home under it', (tester) async {
    final semantics = tester.ensureSemantics();
    await welcome(tester, person());
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.bySemanticsLabel('HOME'), findsNothing);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await tester.pump(const Duration(milliseconds: 2700)); // the show ends
    await tester.pump(const Duration(milliseconds: 700)); // the lift
    await tester.pump(); // the frame without the welcome
    expect(find.bySemanticsLabel('HOME'), findsOneWidget);
    semantics.dispose();
  });

  test('once per sign-in, after the opening; again after signing out', () {
    final auth = _Auth();
    final splash = SplashGate();
    final gate = WelcomeGate(auth, splash);
    auth.become(person());
    expect(gate.showing, isFalse); // the opening is still playing
    splash.finish();
    expect(gate.showing, isTrue);
    gate.finish();
    expect(gate.showing, isFalse);
    auth.become(person()); // a profile update: not again
    expect(gate.showing, isFalse);
    auth.leave();
    auth.become(person());
    expect(gate.showing, isTrue); // signed in again
    gate.finish();
    auth.become(person(uid: 'stu2')); // someone else
    expect(gate.showing, isTrue);
    gate.dispose();
  });

  test('the koperasi is open on weekdays only', () {
    expect(ShopLocation.isOpen(DateTime(2026, 12, 14, 10)), isTrue); // Mon
    expect(ShopLocation.isOpen(DateTime(2026, 12, 14, 19)), isFalse);
    expect(ShopLocation.isOpen(DateTime(2026, 12, 19, 10)), isFalse); // Sat
  });
}
