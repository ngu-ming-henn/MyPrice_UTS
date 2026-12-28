import '../../core/constants.dart';
import '../../core/utils/format.dart';
import '../../l10n/strings.dart';
import '../../models/app_user.dart';
import '../../models/product.dart';
import '../../services/auth_service.dart';
import '../../services/product_service.dart';
import '../../services/stock_service.dart';
import '../view_model.dart';
import 'team_contacts.dart';

/// Alerts: low-stock and near-expiry products (live), Save Food deals and
/// writing off expired stock. The owner can send either list on WhatsApp
/// straight to one of the crew ([team]).
class AlertsViewModel extends ViewModel with TeamContacts {
  AlertsViewModel(
    this._products,
    this._stock,
    this._staffId, {
    AuthService? auth,
    DateTime? now,
  }) : _today = dateOnly(now ?? DateTime.now()) {
    follow(_products.watchAllProducts(), (list) => _all = list);
    if (auth != null) followTeam(auth, _staffId);
  }

  final DateTime _today;

  final ProductService _products;
  final StockService _stock;
  final String _staffId;
  List<Product>? _all;

  bool get loading => _all == null && error == null;

  Iterable<Product> get _active =>
      (_all ?? const <Product>[]).where((p) => p.isActive);

  /// Fewest left first.
  List<Product> get lowStock =>
      _active.where((p) => p.needsRestock).toList()
        ..sort((a, b) => a.stock.compareTo(b.stock));

  /// Expiring first.
  List<Product> get nearExpiry =>
      _active.where((p) => p.needsExpiryAction()).toList()
        ..sort((a, b) => a.expiryDate!.compareTo(b.expiryDate!));

  Future<void> startSaveFood(Product p, int priceSen) =>
      _products.setSaveFoodPrice(p.barcode, priceSen);

  Future<void> endSaveFood(Product p) =>
      _products.setSaveFoodPrice(p.barcode, null);

  /// The low-stock list as a WhatsApp message, to one of the crew ([to])
  /// or to anyone.
  String lowStockMessage({AppUser? to}) => _message(
    to,
    'Hi {name}, these items are running low at {shop} ({date}):',
    'Running low at {shop} ({date}):',
    [
      for (final p in lowStock)
        AppStrings.tr('• {name}: {count} left (min {min})', {
          'name': p.name,
          'count': p.stock,
          'min': p.lowStockThreshold,
        }),
    ],
    'Please restock them. Thank you!',
  );

  /// The near-expiry list as a WhatsApp message.
  String nearExpiryMessage({AppUser? to}) => _message(
    to,
    'Hi {name}, these items at {shop} expire soon ({date}):',
    'Expiring soon at {shop} ({date}):',
    [
      for (final p in nearExpiry)
        AppStrings.tr('• {name}: {count} in stock, expires {date}', {
          'name': p.name,
          'count': p.stock,
          'date': dateFormat('d MMM').format(p.expiryDate!),
        }),
    ],
    'Please check them on the shelf. Thank you!',
  );

  String _message(
    AppUser? to,
    String toSomeone,
    String toAnyone,
    List<String> lines,
    String end,
  ) {
    final args = {
      'name': to?.firstName ?? '',
      'shop': ShopLocation.name,
      'date': formatDate(_today),
    };
    return [
      AppStrings.tr(to == null ? toAnyone : toSomeone, args),
      ...lines,
      AppStrings.tr(end),
    ].join('\n');
  }

  /// Expired items thrown away (logged in the stock history).
  Future<void> writeOff(Product p, int quantity) => _stock.stockOut(
    productId: p.barcode,
    quantity: quantity,
    staffId: _staffId,
    type: MovementType.expired,
  );
}
