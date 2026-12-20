import '../../core/constants.dart';
import '../../models/product.dart';
import '../../models/product_photo.dart';
import '../../services/expiry_scan_service.dart';
import '../../services/product_photo_service.dart';
import '../../services/product_service.dart';
import '../view_model.dart';

/// Add a product ([newBarcode]; "generate" makes an SK- code) or edit one
/// ([editBarcode]). Holds the choices that are not text fields (category,
/// expiry date, shown to students) and saves the product.
class ProductFormViewModel extends ViewModel {
  ProductFormViewModel(
    this._products,
    this._staffId, {
    this.newBarcode,
    this.editBarcode,
    ExpiryScanService? expiryScanner,
    ProductPhotoService? photoService,
  }) : _expiry = expiryScanner ?? ExpiryScanService(),
       _photos = photoService ?? ProductPhotoService(),
       // Editing: loading from the start (the page opens on a spinner).
       loading = editBarcode != null {
    if (newBarcode != null && newBarcode != 'generate') {
      source = MovementSource.barcode;
    }
  }

  final ProductService _products;
  final ExpiryScanService _expiry;
  final ProductPhotoService _photos;
  final String _staffId;
  final String? newBarcode;
  final String? editBarcode;

  bool get isNew => editBarcode == null;

  /// The code given when the form opened (scanned or typed), if any.
  String get initialCode =>
      newBarcode == null || newBarcode == 'generate' ? '' : newBarcode!;

  bool get wantsGeneratedCode => newBarcode == 'generate';

  String category = productCategories.first;
  DateTime? expiryDate;
  bool isActive = true;

  /// What the deal is for: null (always on) or an Occasion id.
  String? dealOccasion;

  /// How the code was entered, logged with the opening stock.
  String source = MovementSource.manual;

  /// The product before editing (its stock is not changed here).
  Product? original;

  /// Its cost price (staff only), loaded with it.
  int? originalCostSen;

  /// ✨ The owner's photos by side (front first), background removed.
  final Map<String, CutoutPhoto> sides = {};

  /// The side the AI is working on (a spinner on that slot).
  String? cuttingSide;

  bool _photosChanged = false;
  int _photoEdits = 0;

  /// The front comes first; the other sides only after it.
  bool canSnap(String side) => side == 'front' || sides.containsKey('front');

  /// Names a photo for the picture cache (a new one after every edit).
  String photoKey(String side) =>
      '${editBarcode ?? 'new'}/$side/${original?.photoVersion}/$_photoEdits';

  /// Snaps [side] and lets the AI remove the background. Null when the
  /// owner cancels.
  Future<PhotoCut?> snapSide(String side, {required bool camera}) async {
    final path = await _photos.pick(camera: camera);
    if (path == null) return null;
    cuttingSide = side;
    notify();
    try {
      final cut = await _photos.cutOut(path);
      sides[side] = cut.photo;
      _photoEdits++;
      _photosChanged = true;
      return cut;
    } finally {
      cuttingSide = null;
      notify();
    }
  }

  /// Without the front there is nothing to turn: removing it removes all.
  void removeSide(String side) {
    side == 'front' ? sides.clear() : sides.remove(side);
    _photoEdits++;
    _photosChanged = true;
    notify();
  }

  bool loading;

  /// Loads the product being edited; null when it no longer exists. Called
  /// while the page is first built, so it only redraws once it is done.
  Future<Product?> loadExisting() async {
    try {
      final p = await _products.findByBarcode(editBarcode!);
      if (p != null) {
        original = p;
        originalCostSen = await _products.getCostPrice(p.barcode);
        if (p.photoSides.isNotEmpty) {
          sides.addAll(await _products.getSidePhotos(p.barcode));
        }
        category = productCategories.contains(p.category)
            ? p.category
            : 'Others';
        expiryDate = p.expiryDate;
        isActive = p.isActive;
        dealOccasion = p.dealOccasion;
      }
      return p;
    } finally {
      loading = false;
      notify();
    }
  }

  /// A free "SK-000123" code for items without a barcode.
  Future<String> generateCode() async {
    final code = await _products.newShortCode();
    source = MovementSource.manual;
    notify();
    return code;
  }

  void usedScannedCode() {
    source = MovementSource.barcode;
  }

  void setCategory(String value) {
    category = value;
    notify();
  }

  void setExpiry(DateTime? date) {
    expiryDate = date;
    notify();
  }

  void setDealOccasion(String? value) {
    dealOccasion = value;
    notify();
  }

  void setActive(bool value) {
    isActive = value;
    notify();
  }

  /// 📷 AI: reads the expiry date from a photo; null when none was found.
  Future<DateTime?> readExpiryDate() async {
    final date = await _expiry.scanExpiryDate();
    if (date != null) setExpiry(date);
    return date;
  }

  Future<Product> save({
    required String code,
    required String name,
    required String description,
    required String ingredients,
    required String tags,
    required int priceSen,
    required int? costPriceSen,
    required int? saveFoodPriceSen,
    required int lowStockThreshold,
    required int openingStock,
    required String imageUrl,
  }) => run(() async {
    final product = Product(
      barcode: code.trim(),
      name: name.trim(),
      category: category,
      priceSen: priceSen,
      saveFoodPriceSen: saveFoodPriceSen,
      dealOccasion: dealOccasion,
      stock: isNew ? openingStock : original!.stock,
      lowStockThreshold: lowStockThreshold,
      expiryDate: expiryDate,
      imageUrl: imageUrl.trim().isEmpty ? null : imageUrl.trim(),
      description: description.trim().isEmpty ? null : description.trim(),
      ingredients: ingredients.trim().isEmpty ? null : ingredients.trim(),
      tags: parseTags(tags),
      isActive: isActive,
    );
    if (isNew) {
      await _products.createProduct(
        product,
        staffId: _staffId,
        source: source,
        costPriceSen: costPriceSen,
      );
    } else {
      await _products.updateProduct(product, costPriceSen: costPriceSen);
    }
    if (_photosChanged) {
      final ordered = {
        for (final side in productSides)
          if (sides[side] case final photo?) side: photo,
      };
      await _products.savePhotos(
        product.barcode,
        ordered,
        thumb: ordered.isEmpty
            ? null
            : await _photos.thumbnail(ordered.values.first),
      );
      _photosChanged = false;
    }
    return product;
  });

  /// Deletes the product being edited for good (with its cost price and
  /// photos).
  Future<void> delete() => run(() => _products.deleteProduct(editBarcode!));

  @override
  void dispose() {
    _expiry.dispose();
    _photos.dispose();
    super.dispose();
  }
}
