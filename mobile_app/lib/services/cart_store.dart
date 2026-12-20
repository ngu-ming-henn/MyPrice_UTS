import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// A cart saved on the phone: whose it is, barcode -> quantity and the
/// "No plastic bag" choice. Prices are not saved: they are read fresh
/// when the cart comes back (and again at "Accept & pack").
typedef SavedCart = ({String uid, Map<String, int> lines, bool noPlasticBag});

/// Keeps the student's cart in SQLite on the phone, so it survives Android
/// closing the app in the background (Topic 4/6: process death and local
/// persistence). Only the CartViewModel uses it; Views never touch storage.
class CartStore {
  /// [factory] and [path] are for tests (SQLite on the computer, in memory).
  CartStore({this._factory, this._path});

  final DatabaseFactory? _factory;
  final String? _path;
  Future<Database>? _db;

  Future<Database> get _open => _db ??= _openDatabase();

  Future<Database> _openDatabase() async =>
      (_factory ?? databaseFactory).openDatabase(
        _path ?? join(await getDatabasesPath(), 'smartshop.db'),
        options: OpenDatabaseOptions(
          version: 1,
          onCreate: (db, _) async {
            await db.execute(
              'CREATE TABLE cart_lines('
              'barcode TEXT PRIMARY KEY, qty INTEGER NOT NULL)',
            );
            await db.execute(
              'CREATE TABLE cart_info('
              'name TEXT PRIMARY KEY, value TEXT NOT NULL)',
            );
          },
        ),
      );

  /// The saved cart, or null when there is none.
  Future<SavedCart?> load() async {
    final db = await _open;
    final info = {
      for (final row in await db.query('cart_info'))
        row['name'] as String: row['value'] as String,
    };
    final uid = info['uid'];
    if (uid == null) return null;
    return (
      uid: uid,
      lines: {
        for (final row in await db.query('cart_lines'))
          row['barcode'] as String: row['qty'] as int,
      },
      noPlasticBag: info['noPlasticBag'] != 'false',
    );
  }

  /// Replaces the saved cart with [cart] (a cart is only a few rows).
  Future<void> save(SavedCart cart) async {
    final db = await _open;
    await db.transaction((tx) async {
      await tx.delete('cart_lines');
      for (final MapEntry(key: barcode, value: qty) in cart.lines.entries) {
        await tx.insert('cart_lines', {
          'barcode': barcode,
          'qty': qty,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final MapEntry(key: name, value: value) in {
        'uid': cart.uid,
        'noPlasticBag': '${cart.noPlasticBag}',
      }.entries) {
        await tx.insert('cart_info', {
          'name': name,
          'value': value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
  }

  /// Signed out: nothing of this user's cart stays on the phone.
  Future<void> clear() async {
    final db = await _open;
    await db.transaction((tx) async {
      await tx.delete('cart_lines');
      await tx.delete('cart_info');
    });
  }
}
