import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:smartshop/core/router.dart';
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/screens/student/product_detail_screen.dart';
import 'package:smartshop/viewmodels/cart_view_model.dart';
import 'package:smartshop/viewmodels/student/product_detail_view_model.dart';
import 'package:smartshop/widgets/common.dart';
import 'package:smartshop/widgets/product_widgets.dart';

import 'screens_test.dart' show FakeProducts;

Product product({int stock = 25, int? saveFoodPriceSen}) => Product(
  barcode: '2000000000017',
  name: 'Kuih Lapis',
  category: 'Food',
  priceSen: 150,
  saveFoodPriceSen: saveFoodPriceSen,
  stock: stock,
  lowStockThreshold: 5,
);

Widget wrap(Widget child) => MaterialApp(
  theme: buildAppTheme(useGoogleFonts: false),
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('stock badge shows clear stock status', (tester) async {
    await tester.pumpWidget(wrap(StockBadge(product: product(stock: 25))));
    expect(find.text('In stock (25)'), findsOneWidget);

    await tester.pumpWidget(wrap(StockBadge(product: product(stock: 3))));
    expect(find.text('Low stock (3)'), findsOneWidget);

    await tester.pumpWidget(wrap(StockBadge(product: product(stock: 0))));
    expect(find.text('Out of stock'), findsOneWidget);
  });

  testWidgets('product tile shows the deal price and badge', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      wrap(
        ProductTile(
          product: product(saveFoodPriceSen: 100),
          onTap: () => tapped = true,
        ),
      ),
    );
    expect(find.text('Kuih Lapis'), findsOneWidget);
    expect(find.text('RM 1.00'), findsOneWidget); // deal price
    expect(find.text('RM 1.50'), findsOneWidget); // struck-through normal price
    expect(find.text('DEAL'), findsOneWidget);
    await tester.tap(find.text('Kuih Lapis'));
    expect(tapped, isTrue);
  });

  testWidgets('a card opens its product page at once; the photo flies', (
    tester,
  ) async {
    final p = product();
    final tag = productHeroTag('grid', p);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: Center(
              child: SizedBox(
                height: 260,
                child: ProductCard(
                  product: p,
                  heroTag: tag,
                  onTap: () => openProduct(context, p, heroTag: tag),
                ),
              ),
            ),
          ),
        ),
        GoRoute(
          path: '/product/:code',
          builder: (context, state) {
            final link = state.extra! as ProductLink;
            return ChangeNotifierProvider(
              create: (c) => ProductDetailViewModel(
                // The live product never arrives here: the page must
                // still show the one the card handed over.
                _NeverProducts(),
                c.read<CartViewModel>(),
                state.pathParameters['code']!,
                shown: link.product,
              ),
              child: ProductDetailScreen(heroTag: link.heroTag),
            );
          },
        ),
      ],
    );
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => CartViewModel(),
        child: MaterialApp.router(
          theme: buildAppTheme(useGoogleFonts: false),
          routerConfig: router,
        ),
      ),
    );
    await tester.tap(find.text('Kuih Lapis'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    // Mid-way: the page is there already (no spinner), and both photos
    // carry the same tag, so the photo flies between them.
    expect(find.byType(LoadingView), findsNothing);
    expect(
      find.text(
        'Pre-order now. Pay in the app, or in cash at the counter before we '
        'pack it.',
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Hero && w.tag == tag,
        skipOffstage: false,
      ),
      findsNWidgets(2),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ProductDetailScreen), findsOneWidget);
  });

  testWidgets('quantity stepper respects min and max', (tester) async {
    var value = 1;
    await tester.pumpWidget(
      wrap(
        StatefulBuilder(
          builder: (context, setState) => QtyStepper(
            value: value,
            max: 2,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      ),
    );
    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    expect(value, 2);
    await tester.tap(find.byTooltip('More')); // disabled at max
    await tester.pump();
    expect(value, 2);
  });
}

/// A product service whose product is still on its way.
class _NeverProducts extends FakeProducts {
  @override
  Stream<Product?> watchProduct(String barcode) => const Stream.empty();
}
