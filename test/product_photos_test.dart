import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:smartshop/core/theme.dart';
import 'package:smartshop/core/utils/photo_cut.dart';
import 'package:smartshop/l10n/strings.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/models/product_photo.dart';
import 'package:smartshop/services/expiry_scan_service.dart';
import 'package:smartshop/services/product_photo_service.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/viewmodels/staff/product_form_view_model.dart';
import 'package:smartshop/widgets/cutout_image.dart';
import 'package:smartshop/widgets/product_sides_viewer.dart';
import 'package:smartshop/widgets/product_widgets.dart';

/// A pack photographed from one side: a coloured box on a see-through
/// background, then saved the way the app saves it.
CutoutPhoto packPhoto(int red) {
  final picture = img.Image(width: 120, height: 160, numChannels: 4);
  for (final p in picture) {
    final inside = p.x >= 20 && p.x < 100 && p.y >= 10 && p.y < 150;
    p
      ..r = inside ? red : 0
      ..g = inside ? 80 : 0
      ..b = inside ? 40 : 0
      ..a = inside ? 255 : 0;
  }
  return cutOutPhoto(img.encodePng(picture)).photo;
}

Product product({List<String> sides = const []}) => Product(
  barcode: '2000000000015',
  name: 'Milo Can 400g',
  category: 'Drinks',
  priceSen: 1850,
  stock: 10,
  lowStockThreshold: 5,
  photoSides: sides,
  photoVersion: 1,
);

/// Records what the form saves.
class FakeProducts implements ProductService {
  Map<String, CutoutPhoto>? savedSides;
  CutoutPhoto? savedThumb;

  @override
  Future<void> createProduct(
    Product product, {
    required String staffId,
    String source = 'manual',
    int? costPriceSen,
  }) async {}

  @override
  Future<void> savePhotos(
    String barcode,
    Map<String, CutoutPhoto> sides, {
    CutoutPhoto? thumb,
  }) async {
    savedSides = sides;
    savedThumb = thumb;
  }

  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// The camera and the AI, without a phone.
class FakePhotos implements ProductPhotoService {
  var snapped = 0;

  @override
  Future<String?> pick({required bool camera}) async => 'photo.jpg';
  @override
  Future<PhotoCut> cutOut(String path) async =>
      PhotoCut(packPhoto(100 + 40 * snapped++), foundProduct: true);
  @override
  Future<CutoutPhoto> thumbnail(CutoutPhoto photo) async => thumbnailOf(photo);
  @override
  Future<void> dispose() async {}
}

class NoExpiry implements ExpiryScanService {
  @override
  Future<void> dispose() async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

Widget app(Widget child, {bool lessMotion = false}) => MaterialApp(
  theme: buildAppTheme(useGoogleFonts: false),
  supportedLocales: AppStrings.supportedLocales,
  localizationsDelegates: GlobalMaterialLocalizations.delegates,
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: lessMotion),
      child: Scaffold(body: Center(child: child)),
    ),
  ),
);

void main() {
  test('owner snaps the front, then more sides; all are saved', () async {
    final products = FakeProducts();
    final vm = ProductFormViewModel(
      products,
      'owner-1',
      newBarcode: '2000000000015',
      expiryScanner: NoExpiry(),
      photoService: FakePhotos(),
    );
    expect(vm.canSnap('front'), isTrue);
    expect(vm.canSnap('right'), isFalse); // the front comes first

    final cut = await vm.snapSide('front', camera: true);
    expect(cut!.foundProduct, isTrue);
    expect(vm.canSnap('right'), isTrue);
    await vm.snapSide('back', camera: false);
    expect(vm.sides.keys, ['front', 'back']);

    await vm.save(
      code: '2000000000015',
      name: 'Milo Can 400g',
      description: '',
      ingredients: '',
      tags: '',
      priceSen: 1850,
      costPriceSen: null,
      saveFoodPriceSen: null,
      lowStockThreshold: 5,
      openingStock: 10,
      imageUrl: '',
    );
    expect(products.savedSides!.keys, ['front', 'back']);
    final thumb = img.decodeJpg(products.savedThumb!.jpeg)!;
    expect(thumb.height, lessThanOrEqualTo(productThumbSize)); // small

    // Without the front there is nothing to turn.
    vm.removeSide('front');
    expect(vm.sides, isEmpty);
    vm.dispose();
  });

  group('student turns the product through its real sides', () {
    List<(String, ProductPicture)> sides() => [
      for (final (i, side) in ['front', 'right', 'back'].indexed)
        (
          side,
          (
            image: CutoutImage(packPhoto(80 + 60 * i), cacheKey: 'milo/$side'),
            key: 'milo/$side',
          ),
        ),
    ];

    testWidgets('drag left: right side, then back', (tester) async {
      await tester.pumpWidget(
        app(
          ProductSidesViewer(
            product: product(sides: ['front', 'right', 'back']),
            sides: sides(),
          ),
          lessMotion: true, // no turning by itself in this test
        ),
      );
      await tester.pump();
      expect(find.text('Front'), findsOneWidget);

      await tester.drag(find.byType(ProductSidesViewer), const Offset(-70, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Right side'), findsOneWidget);

      await tester.drag(find.byType(ProductSidesViewer), const Offset(-70, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Back side'), findsOneWidget);

      // Back the other way.
      await tester.drag(find.byType(ProductSidesViewer), const Offset(70, 0));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Right side'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('turns by itself until touched', (tester) async {
      await tester.pumpWidget(
        app(
          ProductSidesViewer(
            product: product(sides: ['front', 'right', 'back']),
            sides: sides(),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Front'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1900));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Right side'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('TalkBack says what it shows and can turn it', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(
        app(
          ProductSidesViewer(
            product: product(sides: ['front', 'right', 'back']),
            sides: sides(),
          ),
          lessMotion: true,
        ),
      );
      await tester.pump();
      expect(
        tester.getSemantics(find.byType(ProductSidesViewer)),
        matchesSemantics(
          label: 'Milo Can 400g, photos of 3 sides',
          value: 'Front',
          hint: 'Drag to turn',
          isImage: true,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
        ),
      );
      handle.dispose();
      await tester.pumpWidget(const SizedBox());
    });
  });

  test('a saved product reads its photo fields', () {
    final p = product(sides: ['front', 'right']);
    expect(p.photoSides, ['front', 'right']);
    expect(productPicture(p), isNull); // no thumbnail yet: link or emoji
    final withThumb = Product(
      barcode: p.barcode,
      name: p.name,
      category: p.category,
      priceSen: p.priceSen,
      stock: p.stock,
      lowStockThreshold: p.lowStockThreshold,
      thumb: CutoutPhoto(Uint8List(0)),
      photoVersion: 7,
    );
    expect(productPicture(withThumb)!.key, '2000000000015/thumb/7');
  });
}
