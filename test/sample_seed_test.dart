import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/services/product_service.dart';
import 'package:smartshop/services/sample_data.dart';

/// "More -> Load sample products" against an in-memory Firestore: the
/// demo catalogue, its photos, fresh dates and the Save Food deals.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized(); // the photos are assets

  Future<List<Product>> products(FakeFirebaseFirestore db) async =>
      (await db.collection('products').get()).docs
          .map(Product.fromDoc)
          .toList();

  test('an empty shop gets the whole demo catalogue with photos', () async {
    final db = FakeFirebaseFirestore();
    final result = await ProductService(db: db).seedSampleProducts('owner-1');

    final all = await products(db);
    expect(result.added, buildSampleProducts(DateTime.now()).length);
    expect(all.length, greaterThanOrEqualTo(30));

    final withPhotos = all.where((p) => p.thumb != null).toList();
    expect(withPhotos.length, sampleProductPhotos.length);
    expect(withPhotos.length, greaterThanOrEqualTo(30));
    for (final p in withPhotos) {
      expect(p.photoSides, ['front'], reason: p.name);
      final photos = await db.collection('product_photos').doc(p.barcode).get();
      expect(photos.data()?['front'], isA<Blob>(), reason: p.name);
    }

    // Demo deals on the Home straight away.
    final deals = all.where((p) => p.isOnSaveFood).map((p) => p.name);
    expect(deals, containsAll(['Curry Puff', 'White Bread Loaf']));
  });

  test('delete removes a product with its cost price and photos', () async {
    final db = FakeFirebaseFirestore();
    final service = ProductService(db: db);
    await service.seedSampleProducts('owner-1');
    final p = (await products(db)).firstWhere((p) => p.thumb != null);
    expect(
      (await db.collection('product_costs').doc(p.barcode).get()).exists,
      isTrue,
    );

    await service.deleteProduct(p.barcode);
    for (final collection in ['products', 'product_costs', 'product_photos']) {
      final doc = await db.collection(collection).doc(p.barcode).get();
      expect(doc.exists, isFalse, reason: collection);
    }
    // The other products stay.
    expect(
      (await products(db)).length,
      buildSampleProducts(DateTime.now()).length - 1,
    );
  });

  test(
    'loaded long ago: dates refreshed, photos added, owner edits kept',
    () async {
      final db = FakeFirebaseFirestore();
      final service = ProductService(db: db);
      await service.seedSampleProducts('owner-1');

      // A month later: the curry puffs "expired", no photos yet (an older
      // version of the app), and the owner renamed one product.
      final curryPuff = (await products(db))
          .firstWhere((p) => p.name == 'Curry Puff');
      final milo = (await products(db))
          .firstWhere((p) => p.name == 'Milo Can 400g');
      await db.collection('products').doc(curryPuff.barcode).update({
        'expiryDate': Timestamp.fromDate(DateTime(2026, 1, 1)),
        'saveFoodPriceSen': null,
        'thumb': FieldValue.delete(),
        'photoSides': FieldValue.delete(),
      });
      await db.collection('product_photos').doc(curryPuff.barcode).delete();
      await db.collection('products').doc(milo.barcode).update({
        'name': 'Milo Tin (owner)',
        'thumb': FieldValue.delete(),
        'photoSides': FieldValue.delete(),
      });

      final again = await service.seedSampleProducts('owner-1');
      expect(again.added, 0);

      final puff = (await products(db))
          .firstWhere((p) => p.name == 'Curry Puff');
      expect(puff.expiryDate!.isBefore(dateOnly(DateTime.now())), isFalse);
      expect(puff.isNearExpiry(), isTrue);
      expect(puff.isOnSaveFood, isTrue);
      expect(puff.thumb, isNotNull);

      // Renamed by the owner: left alone.
      final renamed = (await products(db))
          .firstWhere((p) => p.barcode == milo.barcode);
      expect(renamed.name, 'Milo Tin (owner)');
      expect(renamed.thumb, isNull);
    },
  );

  test(
    "older demo photos are swapped for better ones; the owner's stay",
    () async {
      final db = FakeFirebaseFirestore();
      final service = ProductService(db: db);
      await service.seedSampleProducts('owner-1');
      final all = await products(db);
      final crackers = all.firstWhere((p) => p.name == 'Cream Crackers');
      final milo = all.firstWhere((p) => p.name == 'Milo Can 400g');
      // An older app's demo photo (no revision number), and the owner's own.
      await db.collection('products').doc(crackers.barcode).update({
        'samplePhotoRev': FieldValue.delete(),
        'photoVersion': 1,
      });
      await db.collection('products').doc(milo.barcode).update({
        'samplePhotoRev': -1,
        'photoVersion': 1,
      });

      await service.seedSampleProducts('owner-1');
      final crackersDoc =
          (await db.collection('products').doc(crackers.barcode).get()).data()!;
      final miloDoc = (await db.collection('products').doc(milo.barcode).get())
          .data()!;
      expect(crackersDoc['samplePhotoRev'], samplePhotoRevision);
      expect(crackersDoc['photoVersion'], isNot(1));
      expect(miloDoc['samplePhotoRev'], -1);
      expect(miloDoc['photoVersion'], 1);
    },
  );

  test('occasion deals come with the demo', () async {
    final db = FakeFirebaseFirestore();
    await ProductService(db: db).seedSampleProducts('owner-1');
    final kinder = (await products(db))
        .firstWhere((p) => p.name == 'Kinder Bueno');
    expect(kinder.dealOccasion, 'christmas');
    expect(kinder.saveFoodPriceSen, lessThan(kinder.priceSen));
  });
}
