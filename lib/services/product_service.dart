import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../core/utils/codes.dart';
import '../core/utils/errors.dart';
import '../core/utils/firestore_helpers.dart';
import '../core/utils/format.dart';
import '../models/product.dart';
import '../models/product_photo.dart';
import '../models/stock_movement.dart';
import 'sample_data.dart';

class ProductService {
  ProductService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _products =>
      _db.collection('products');

  /// Cost prices live in their own collection that only staff can read, so
  /// students never see the koperasi's margins.
  CollectionReference<Map<String, dynamic>> get _costs =>
      _db.collection('product_costs');

  /// The owner's photos of each side, one small document per product.
  CollectionReference<Map<String, dynamic>> get _photos =>
      _db.collection('product_photos');

  List<Product> _toSortedList(QuerySnapshot<Map<String, dynamic>> snap) =>
      snap.docs.map(Product.fromDoc).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

  /// Catalogue for students (disabled products are hidden).
  Stream<List<Product>> watchActiveProducts() => _products
      .where('isActive', isEqualTo: true)
      .snapshots()
      .map(_toSortedList);

  /// One-off load of the catalogue (from the phone cache when offline).
  Future<List<Product>> getActiveProducts() async =>
      _toSortedList(await _products.where('isActive', isEqualTo: true).get());

  /// Everything, for staff screens and alerts.
  Stream<List<Product>> watchAllProducts() =>
      _products.snapshots().map(_toSortedList);

  Stream<Product?> watchProduct(String barcode) {
    if (!isValidProductCode(barcode)) return Stream.value(null);
    return _products
        .doc(barcode)
        .snapshots()
        .map((doc) => doc.exists ? Product.fromDoc(doc) : null);
  }

  Future<Product?> findByBarcode(String code) async {
    if (!isValidProductCode(code)) return null;
    final doc = await _products.doc(code).get();
    return doc.exists ? Product.fromDoc(doc) : null;
  }

  // ------------------------------------------------------------ cost prices

  /// Cost price (sen) of every product that has one, by barcode. Staff only.
  Stream<Map<String, int>> watchCostPrices() => _costs.snapshots().map(
    (s) => {
      for (final d in s.docs)
        if (d.data()['costPriceSen'] is num)
          d.id: (d.data()['costPriceSen'] as num).toInt(),
    },
  );

  Future<int?> getCostPrice(String barcode) async {
    if (!isValidProductCode(barcode)) return null;
    final v = (await _costs.doc(barcode).get()).data()?['costPriceSen'];
    return v is num ? v.toInt() : null;
  }

  void _writeCost(WriteBatch batch, String barcode, int? costPriceSen) {
    final ref = _costs.doc(barcode);
    if (costPriceSen == null) {
      batch.delete(ref);
    } else {
      batch.set(ref, {
        'costPriceSen': costPriceSen,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }

  // --------------------------------------------------------------- products

  /// Creates a product. Opening stock (if any) is logged as a stock-in
  /// movement in the same batch.
  Future<void> createProduct(
    Product product, {
    required String staffId,
    String source = MovementSource.manual,
    int? costPriceSen,
  }) async {
    if (!isValidProductCode(product.barcode)) {
      throw const AppException(
        'That barcode cannot be used as a product code.',
      );
    }
    final ref = _products.doc(product.barcode);
    if ((await ref.get()).exists) {
      throw AppException('A product with code {code} already exists.', {
        'code': product.barcode,
      });
    }
    final batch = _db.batch()..set(ref, product.toNewMap());
    if (costPriceSen != null) _writeCost(batch, product.barcode, costPriceSen);
    if (product.stock > 0) {
      batch.set(
        _db.collection('stock_movements').doc(),
        StockMovement.newMap(
          productId: product.barcode,
          productName: product.name,
          type: MovementType.stockIn,
          quantity: product.stock,
          source: source,
          byUserId: staffId,
          expiryDate: product.expiryDate,
          stockAfter: product.stock,
        ),
      );
    }
    await batch.commit();
  }

  /// Updates details and the cost price (null removes it); stock is
  /// changed through StockService.
  Future<void> updateProduct(Product product, {int? costPriceSen}) {
    final batch = _db.batch()
      ..update(_products.doc(product.barcode), product.toDetailsMap());
    _writeCost(batch, product.barcode, costPriceSen);
    return batch.commit();
  }

  // ---------------------------------------------------------------- photos

  static Map<String, CutoutPhoto> _sidesOf(Map<String, dynamic>? d) => {
    for (final side in productSides)
      if (d?[side] is Blob)
        side: CutoutPhoto(
          (d![side] as Blob).bytes,
          (d['${side}Mask'] as Blob?)?.bytes,
        ),
  };

  /// The photos of each side (front first), live.
  Stream<Map<String, CutoutPhoto>> watchSidePhotos(String barcode) {
    if (!isValidProductCode(barcode)) return Stream.value(const {});
    return _photos.doc(barcode).snapshots().map((s) => _sidesOf(s.data()));
  }

  Future<Map<String, CutoutPhoto>> getSidePhotos(String barcode) async =>
      _sidesOf((await _photos.doc(barcode).get()).data());

  /// Saves the owner's photos ([sides], front first) and the small [thumb]
  /// for lists; no sides removes them. Owner only (see the rules).
  /// [sampleRevision]: a demo photo from the app (newer demo photos may
  /// replace it); the owner's own photos are never replaced.
  Future<void> savePhotos(
    String barcode,
    Map<String, CutoutPhoto> sides, {
    CutoutPhoto? thumb,
    int? sampleRevision,
  }) {
    final batch = _db.batch();
    final product = _products.doc(barcode);
    if (sides.isEmpty || thumb == null) {
      batch
        ..delete(_photos.doc(barcode))
        ..update(product, {
          'thumb': FieldValue.delete(),
          'thumbMask': FieldValue.delete(),
          'photoSides': FieldValue.delete(),
          'photoVersion': FieldValue.delete(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
    } else {
      batch
        ..set(_photos.doc(barcode), {
          for (final MapEntry(key: side, value: photo) in sides.entries) ...{
            side: Blob(photo.jpeg),
            if (photo.mask != null) '${side}Mask': Blob(photo.mask!),
          },
          'updatedAt': FieldValue.serverTimestamp(),
        })
        ..update(product, {
          'thumb': Blob(thumb.jpeg),
          'thumbMask': thumb.mask == null
              ? FieldValue.delete()
              : Blob(thumb.mask!),
          'photoSides': [
            for (final side in productSides)
              if (sides.containsKey(side)) side,
          ],
          'photoVersion': DateTime.now().millisecondsSinceEpoch,
          // -1: the owner's own photo (never replaced by a demo one).
          'samplePhotoRev': sampleRevision ?? -1,
          'updatedAt': FieldValue.serverTimestamp(),
        });
    }
    return batch.commit();
  }

  Future<void> setActive(String barcode, bool active) => _products
      .doc(barcode)
      .update({'isActive': active, 'updatedAt': FieldValue.serverTimestamp()});

  /// Deletes a product for good, with its cost price and photos (owner
  /// only, see the rules). Orders, receipts and the stock log keep their
  /// own copy of its name; an open order with it can no longer be packed
  /// ("no longer sold"). Disable hides a product without losing it.
  Future<void> deleteProduct(String barcode) =>
      (_db.batch()
            ..delete(_products.doc(barcode))
            ..delete(_costs.doc(barcode))
            ..delete(_photos.doc(barcode)))
          .commit();

  /// Sets (or clears with null) the Save Food price.
  Future<void> setSaveFoodPrice(String barcode, int? priceSen) =>
      _products.doc(barcode).update({
        'saveFoodPriceSen': priceSen,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  /// A free "SK-000123" code for items without a barcode.
  Future<String> newShortCode() async {
    for (var i = 0; i < 10; i++) {
      final code = generateShortProductCode();
      if (!(await _products.doc(code).get()).exists) return code;
    }
    throw const AppException('Could not generate a free code, try again.');
  }

  /// Adds the demo catalogue (section 14: "create ~50 sample products").
  /// Existing products keep their stock and prices; sample products loaded
  /// before descriptions, ingredients, tags or cost prices existed get
  /// them. Returns how many products were added, got a description,
  /// ingredients or tags, and got a cost price.
  Future<({int added, int described, int costed})> seedSampleProducts(
    String staffId,
  ) async {
    final existing = {
      for (final d in (await _products.get()).docs) d.id: d.data(),
    };
    final costed = {for (final d in (await _costs.get()).docs) d.id};
    final batch = _db.batch();
    var added = 0;
    var described = 0;
    var newCosts = 0;
    final today = dateOnly(DateTime.now());
    final needPhotos = <Product>[];
    for (final p in buildSampleProducts(DateTime.now())) {
      final old = existing[p.barcode];
      if (!costed.contains(p.barcode) &&
          (old == null || old['priceSen'] == p.priceSen)) {
        _writeCost(batch, p.barcode, sampleCostSen(p));
        if (old != null) newCosts++;
      }
      if (old != null) {
        // Only fill them in if staff have not renamed the product or
        // written their own.
        bool isEmpty(String field) =>
            ((old[field] as String?) ?? '').trim().isEmpty;
        final sameName = old['name'] == p.name;
        final update = <String, dynamic>{
          if (sameName && isEmpty('description') && p.description != null)
            'description': p.description,
          if (sameName && isEmpty('ingredients') && p.ingredients != null)
            'ingredients': p.ingredients,
          if (sameName &&
              ((old['tags'] as List?) ?? const []).isEmpty &&
              p.tags.isNotEmpty)
            'tags': p.tags,
        };
        // Demo data stays fresh: a sample whose date has passed gets its
        // new date again (and its demo Save Food price).
        final oldExpiry = readDate(old['expiryDate']);
        if (sameName &&
            p.expiryDate != null &&
            oldExpiry != null &&
            oldExpiry.isBefore(today)) {
          update['expiryDate'] = Timestamp.fromDate(p.expiryDate!);
          if (p.saveFoodPriceSen != null && old['saveFoodPriceSen'] == null) {
            update['saveFoodPriceSen'] = p.saveFoodPriceSen;
          }
        }
        // The demo's occasion deals (exam weeks, Christmas, CNY...).
        if (sameName &&
            p.dealOccasion != null &&
            old['dealOccasion'] == null &&
            old['saveFoodPriceSen'] == null) {
          update['saveFoodPriceSen'] = p.saveFoodPriceSen;
          update['dealOccasion'] = p.dealOccasion;
        }
        // A demo photo: added if missing, or swapped for a better cut-out
        // (front-only photos saved before the revision; the owner's own
        // photos are kept).
        final sides = ((old['photoSides'] as List?) ?? const []).toList();
        // Demo photos saved before revisions were kept have no number.
        final revision = old['samplePhotoRev'] is int
            ? old['samplePhotoRev'] as int
            : 0;
        final oldDemoPhoto =
            sides.length == 1 &&
            sides.first == 'front' &&
            revision >= 0 &&
            revision < samplePhotoRevision;
        if (sameName &&
            sampleProductPhotos.containsKey(p.name) &&
            (sides.isEmpty || oldDemoPhoto)) {
          needPhotos.add(p);
        }
        if (update.isNotEmpty) {
          batch.update(_products.doc(p.barcode), update);
          described++;
        }
        continue;
      }
      batch.set(_products.doc(p.barcode), p.toNewMap());
      batch.set(
        _db.collection('stock_movements').doc(),
        StockMovement.newMap(
          productId: p.barcode,
          productName: p.name,
          type: MovementType.stockIn,
          quantity: p.stock,
          source: MovementSource.manual,
          byUserId: staffId,
          expiryDate: p.expiryDate,
          stockAfter: p.stock,
        ),
      );
      added++;
      if (sampleProductPhotos.containsKey(p.name)) needPhotos.add(p);
    }
    if (added + described + newCosts > 0) await batch.commit();
    // Photos after the products exist (one small document each).
    for (final p in needPhotos) {
      final photo = await _samplePhoto(sampleProductPhotos[p.name]!);
      if (photo == null) continue;
      await savePhotos(
        p.barcode,
        {'front': photo.front},
        thumb: photo.thumb,
        sampleRevision: samplePhotoRevision,
      );
      if (existing.containsKey(p.barcode)) described++;
    }
    return (added: added, described: described, costed: newCosts);
  }

  /// A sample product's photo from the app (`assets/sample_photos/`):
  /// the photo, its shape, and the small one for lists.
  Future<({CutoutPhoto front, CutoutPhoto thumb})?> _samplePhoto(
    String file,
  ) async {
    Future<Uint8List?> asset(String name) async {
      try {
        final data = await rootBundle.load('assets/sample_photos/$name');
        return data.buffer.asUint8List();
      } catch (_) {
        return null; // no such file: e.g. a photo without a shape
      }
    }

    final jpeg = await asset('$file.jpg');
    final thumb = await asset('$file.thumb.jpg');
    if (jpeg == null || thumb == null) return null;
    return (
      front: CutoutPhoto(jpeg, await asset('$file.mask.png')),
      thumb: CutoutPhoto(thumb, await asset('$file.thumb.mask.png')),
    );
  }
}
