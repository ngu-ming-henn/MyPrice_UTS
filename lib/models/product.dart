import 'package:cloud_firestore/cloud_firestore.dart';

import 'campus_calendar.dart';

import '../core/constants.dart';
import '../core/utils/firestore_helpers.dart';
import '../core/utils/format.dart';
import 'product_photo.dart';

enum StockStatus { inStock, low, out }

/// A document in `products/{barcode}`.
class Product {
  const Product({
    required this.barcode,
    required this.name,
    required this.category,
    required this.priceSen,
    required this.stock,
    required this.lowStockThreshold,
    this.saveFoodPriceSen,
    this.dealOccasion,
    this.soldCount = 0,
    this.expiryDate,
    this.imageUrl,
    this.description,
    this.ingredients,
    this.tags = const [],
    this.thumb,
    this.photoSides = const [],
    this.photoVersion = 0,
    this.isActive = true,
    this.updatedAt,
  });

  final String barcode; // Firestore document ID
  final String name;
  final String category;
  final int priceSen; // RM18.50 -> 1850
  final int? saveFoodPriceSen; // null = no deal

  /// The occasion the deal is for (an [Occasion] id, e.g. "exams"): on
  /// only during its dates. Null: on until staff take it off.
  final String? dealOccasion;
  final int stock;
  final int soldCount; // total units sold (AI Budget Planner popularity)
  final int lowStockThreshold;
  final DateTime? expiryDate; // nearest expiry date
  final String? imageUrl;
  final String? description; // "About this product" on the product page
  final String? ingredients; // as printed on the pack; read by the AI planner
  final List<String> tags; // words students might type, e.g. "energy"

  /// The owner's own photo, small, for lists (the sides in full are in
  /// `product_photos/{barcode}`). Null: the image link or the emoji.
  final CutoutPhoto? thumb;

  /// Which sides were photographed, e.g. ['front', 'right'].
  final List<String> photoSides;

  /// Changes when the photos change, so phones load the new ones.
  final int photoVersion;
  final bool isActive;
  final DateTime? updatedAt;

  bool get isOutOfStock => stock <= 0;
  bool get isLowStock => stock > 0 && stock <= lowStockThreshold;

  /// On a deal now (an occasion's deal only during its dates).
  bool get isOnSaveFood =>
      saveFoodPriceSen != null &&
      (dealOccasion == null || dealIsOnAt(DateTime.now()));

  /// Whether an occasion deal is on at [time] (an unknown occasion: no).
  bool dealIsOnAt(DateTime time) {
    final occasion = Occasion.byId(dealOccasion);
    return occasion != null && occasionIsOn(occasion, time);
  }

  /// Business rule 7.4: low stock when `stock <= lowStockThreshold`
  /// (includes out of stock).
  bool get needsRestock => stock <= lowStockThreshold;

  /// Without a code from a manufacturer, e.g. "SK-000123".
  bool get hasShortCode => barcode.startsWith(shortCodePrefix);

  int get effectivePriceSen => isOnSaveFood ? saveFoodPriceSen! : priceSen;
  int get saveFoodSavingSen =>
      isOnSaveFood ? (priceSen - saveFoodPriceSen!).clamp(0, priceSen) : 0;

  StockStatus get stockStatus => isOutOfStock
      ? StockStatus.out
      : isLowStock
      ? StockStatus.low
      : StockStatus.inStock;

  int? daysToExpiry({DateTime? now}) =>
      expiryDate == null ? null : daysUntil(expiryDate!, from: now);

  bool isExpired({DateTime? now}) {
    final days = daysToExpiry(now: now);
    return days != null && days < 0;
  }

  /// Business rule 7.4: expiry date within 3 days (and not yet expired).
  bool isNearExpiry({DateTime? now}) {
    final days = daysToExpiry(now: now);
    return days != null && days >= 0 && days <= AppRules.nearExpiryDays;
  }

  /// Shows in the staff "Near expiry" alerts: still has stock and is
  /// near expiry or already expired (needs a write-off).
  bool needsExpiryAction({DateTime? now}) =>
      stock > 0 && (isNearExpiry(now: now) || isExpired(now: now));

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data()!;
    final imageUrl = (d['imageUrl'] as String?)?.trim();
    final description = (d['description'] as String?)?.trim();
    final ingredients = (d['ingredients'] as String?)?.trim();
    return Product(
      barcode: doc.id,
      name: d['name'] as String? ?? doc.id,
      category: d['category'] as String? ?? 'Others',
      priceSen: readInt(d['priceSen']),
      saveFoodPriceSen: readIntOrNull(d['saveFoodPriceSen']),
      dealOccasion: d['dealOccasion'] as String?,
      stock: readInt(d['stock']),
      soldCount: readInt(d['soldCount']),
      lowStockThreshold: readInt(
        d['lowStockThreshold'],
        AppRules.defaultLowStockThreshold,
      ),
      expiryDate: readDate(d['expiryDate']),
      imageUrl: imageUrl == null || imageUrl.isEmpty ? null : imageUrl,
      description: description == null || description.isEmpty
          ? null
          : description,
      ingredients: ingredients == null || ingredients.isEmpty
          ? null
          : ingredients,
      tags: parseTags(((d['tags'] as List?) ?? const []).join(',')),
      thumb: d['thumb'] is Blob
          ? CutoutPhoto(
              (d['thumb'] as Blob).bytes,
              (d['thumbMask'] as Blob?)?.bytes,
            )
          : null,
      photoSides: [
        for (final side in (d['photoSides'] as List?) ?? const [])
          if (side is String) side,
      ],
      photoVersion: readInt(d['photoVersion']),
      isActive: d['isActive'] as bool? ?? true,
      updatedAt: readDate(d['updatedAt']),
    );
  }

  /// All fields except `stock` and `soldCount`, which only change through
  /// StockService / OrderService so that every change is logged in
  /// `stock_movements`.
  Map<String, dynamic> toDetailsMap() => {
    'name': name,
    'category': category,
    'priceSen': priceSen,
    'saveFoodPriceSen': saveFoodPriceSen,
    'dealOccasion': saveFoodPriceSen == null ? null : dealOccasion,
    'lowStockThreshold': lowStockThreshold,
    'expiryDate': toTimestamp(expiryDate),
    'imageUrl': imageUrl,
    'description': description,
    'ingredients': ingredients,
    'tags': tags,
    'isActive': isActive,
    'updatedAt': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toNewMap() => {
    ...toDetailsMap(),
    'stock': stock,
    'soldCount': soldCount,
  };
}

/// Tags typed by staff ("Energy, exam , sarapan") as clean words:
/// lower case, no blanks, no repeats.
List<String> parseTags(String text) => {
  for (final t in text.split(','))
    if (t.trim().isNotEmpty) t.trim().toLowerCase(),
}.toList();
