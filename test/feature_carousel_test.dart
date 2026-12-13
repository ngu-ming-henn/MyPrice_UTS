import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/l10n/strings.dart';
import 'package:smartshop/widgets/feature_carousel.dart';

FeatureSlide slide(String title, List<String> tapped) => FeatureSlide(
  colors: const [AppColors.primary, AppColors.primaryBright],
  art: const SizedBox(width: 100, height: 80),
  leading: const Icon(Icons.star, color: Colors.white),
  title: title,
  body: 'About $title',
  onTap: () => tapped.add(title),
);

Widget app(List<String> tapped, {bool lessMotion = false}) => MaterialApp(
  theme: buildAppTheme(useGoogleFonts: false),
  supportedLocales: AppStrings.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: lessMotion),
      child: Scaffold(
        body: FeatureCarousel(
          slides: [
            slide('AI tip', tapped),
            slide('Budget Planner', tapped),
            slide('Green shopping', tapped),
          ],
        ),
      ),
    ),
  ),
);

/// Which slide is on screen (the others are off to the side).
String shown(WidgetTester tester) => [
  for (final title in ['AI tip', 'Budget Planner', 'Green shopping'])
    if (find.text(title).hitTestable().evaluate().isNotEmpty) title,
].join();

void main() {
  testWidgets('tap a dot: that slide; tap the slide: its feature', (
    tester,
  ) async {
    final tapped = <String>[];
    await tester.pumpWidget(app(tapped));
    expect(shown(tester), 'AI tip');

    final semantics = tester.ensureSemantics();
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Slide 3 of 3')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(shown(tester), 'Green shopping');

    await tester.tap(find.text('Green shopping'));
    expect(tapped, ['Green shopping']);
    semantics.dispose();
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('moves on by itself every 5 seconds, and back to the start', (
    tester,
  ) async {
    await tester.pumpWidget(app([]));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 700));
    expect(shown(tester), 'Budget Planner');
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 700));
    expect(shown(tester), 'Green shopping');
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(milliseconds: 700));
    expect(shown(tester), 'AI tip');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('swipe left: the next slide', (tester) async {
    await tester.pumpWidget(app([]));
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    // (The photo's slow zoom never stops, so wait a fixed time.)
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(shown(tester), 'Budget Planner');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('"reduce motion" on the phone: it stays still', (tester) async {
    await tester.pumpWidget(app([], lessMotion: true));
    await tester.pump(const Duration(seconds: 12));
    expect(shown(tester), 'AI tip');
    await tester.pumpWidget(const SizedBox());
  });
}
