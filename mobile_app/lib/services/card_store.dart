import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/payment.dart';

/// The student's saved cards, kept on this phone (per account). Only the
/// token, brand, last 4 digits, name and expiry: never the full number or
/// the CVV.
class CardStore extends ChangeNotifier {
  CardStore(this._prefs);

  final SharedPreferences _prefs;

  String _key(String uid) => 'saved_cards_$uid';

  List<SavedCard> cardsFor(String uid) {
    final raw = _prefs.getString(_key(uid));
    if (raw == null) return const [];
    try {
      return [
        for (final j in jsonDecode(raw) as List)
          SavedCard.fromJson(Map<String, dynamic>.from(j as Map)),
      ];
    } catch (_) {
      return const []; // an old or broken entry: start again
    }
  }

  Future<void> _write(String uid, List<SavedCard> cards) async {
    await _prefs.setString(
      _key(uid),
      jsonEncode([for (final c in cards) c.toJson()]),
    );
    notifyListeners();
  }

  /// Newest first.
  Future<void> add(String uid, SavedCard card) =>
      _write(uid, [card, ...cardsFor(uid)]);

  Future<void> remove(String uid, String token) => _write(uid, [
    for (final c in cardsFor(uid))
      if (c.token != token) c,
  ]);
}
