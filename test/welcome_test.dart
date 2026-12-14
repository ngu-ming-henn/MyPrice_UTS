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

/// Signed in as [me].
class _SignedIn extends AuthViewModel {
  _SignedIn(this.me) : super(_NoFirebase());
  final AppUser me;
  @override
  AppUser? get user => me;
  @override
  AuthStatus get status => AuthStatus.signedIn;
}

AppUser person({String role = UserRoles.student, DateTime? joined}) => AppUser(
  uid: 'stu1',
  name: 'Siti Aminah',
  email: 'siti@student.uts.edu.my',
  studentId: 'BCS2',
  role: role,
  greenPoints: 120,
  walletSen: 2000,
  createdAt: joined ?? DateTime(2026, 1, 5),
);

/// The welcome for [me] (with [lessMotion], as the phone's setting).
Future<WelcomeGate> welcome(
  WidgetTester tester,
  AppUser me, {
  bool lessMotion = false,
}) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.625;
  addTearDown(tester.view.reset);
  final gate = WelcomeGate();
  await tester.pumpWidget(
    ChangeNotifierProvider<AuthViewModel>(
      key: UniqueKey(), // a fresh screen each time
      create: (_) => _SignedIn(me),
      child: MaterialApp(
        theme: buildAppTheme(useGoogleFonts: false),
        supportedLocales: AppStrings.supportedLocales,
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: lessMotion),
          child: child!,
        ),
        home: WelcomeScreen(gate: gate),
      ),
    ),
  );
  return gate;
}

void main() {
  testWidgets('welcomes back by name with the wallet and points, then goes '
      'on by itself', (tester) async {
    final gate = await welcome(tester, person());
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('Welcome back,'), findsOneWidget);
    expect(find.text('Siti'), findsOneWidget);
    expect(find.textContaining('RM 20.00'), findsOneWidget);
    expect(find.textContaining('120 green points'), findsOneWidget);
    expect(gate.shownTo('stu1'), isFalse);

    // About 3 s in all, then a short fade: Home opens.
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 400));
    expect(gate.shownTo('stu1'), isTrue);
  });

  testWidgets('Skip (or a tap anywhere) goes on at once', (tester) async {
    final gate = await welcome(tester, person());
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(gate.shownTo('stu1'), isTrue);
  });

  testWidgets('a new account is welcomed to SmartShop; staff see their role', (
    tester,
  ) async {
    await welcome(tester, person(joined: DateTime.now()));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.text('Welcome to SmartShop,'), findsOneWidget);

    await welcome(tester, person(role: UserRoles.staff));
    await tester.pump(const Duration(milliseconds: 2400));
    expect(find.textContaining('Owner'), findsOneWidget);
    expect(find.textContaining('RM 20.00'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('less motion: all shown at once, still goes on', (tester) async {
    final gate = await welcome(tester, person(), lessMotion: true);
    await tester.pump();
    expect(find.text('Siti'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 2300));
    expect(gate.shownTo('stu1'), isTrue);
  });

  testWidgets('TalkBack labels, 48 px buttons, readable text', (tester) async {
    final semantics = tester.ensureSemantics();
    await welcome(tester, person());
    await tester.pump(const Duration(milliseconds: 2400));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    await tester.pump(const Duration(seconds: 2));
    semantics.dispose();
  });

  test('once per sign-in: shown after it ends, again after signing out', () {
    final gate = WelcomeGate();
    var told = 0;
    gate.addListener(() => told++);
    expect(gate.shownTo('stu1'), isFalse);
    gate.finish('stu1');
    gate.finish('stu1');
    expect(gate.shownTo('stu1'), isTrue);
    expect(told, 1);
    expect(gate.shownTo('stu2'), isFalse); // someone else signs in
    gate.reset();
    expect(gate.shownTo('stu1'), isFalse);
  });

  test('the koperasi is open on weekdays only', () {
    expect(ShopLocation.isOpen(DateTime(2026, 12, 14, 10)), isTrue); // Mon
    expect(ShopLocation.isOpen(DateTime(2026, 12, 14, 19)), isFalse);
    expect(ShopLocation.isOpen(DateTime(2026, 12, 19, 10)), isFalse); // Sat
  });
}
