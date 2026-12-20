import 'package:flutter_test/flutter_test.dart';
import 'package:smartshop/services/cart_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// The real SQLite code of the saved cart, run on the computer (in memory).
void main() {
  setUpAll(sqfliteFfiInit);

  CartStore store() =>
      CartStore(factory: databaseFactoryFfi, path: inMemoryDatabasePath);

  test('saves, reads back and clears the cart', () async {
    final cart = store();
    expect(await cart.load(), isNull); // nothing saved yet

    await cart.save((
      uid: 'stu1',
      lines: {'9556001213723': 2, 'SK-000004': 1},
      noPlasticBag: false,
    ));
    final saved = await cart.load();
    expect(saved?.uid, 'stu1');
    expect(saved?.lines, {'9556001213723': 2, 'SK-000004': 1});
    expect(saved?.noPlasticBag, isFalse);

    // Saving again replaces the cart (a removed item is gone).
    await cart.save((uid: 'stu1', lines: {'SK-000004': 3}, noPlasticBag: true));
    final again = await cart.load();
    expect(again?.lines, {'SK-000004': 3});
    expect(again?.noPlasticBag, isTrue);

    await cart.clear();
    expect(await cart.load(), isNull);
  });
}
