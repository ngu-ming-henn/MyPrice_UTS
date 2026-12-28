import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../view_model.dart';

/// The owner's team with their phone numbers, to send a list (restock,
/// alerts) straight to one of them on WhatsApp. Only owners may list the
/// accounts, so for crew the team stays empty (and nothing breaks).
mixin TeamContacts on ViewModel {
  AuthService? _auth;
  StreamSubscription<List<AppUser>>? _teamSub;
  List<AppUser> _team = const [];

  /// Crew first, then the other owners, by name; never yourself.
  List<AppUser> get team => _team;

  @protected
  void followTeam(AuthService auth, String myUid) {
    _auth = auth;
    _teamSub = auth.watchTeam().listen(
      (list) {
        _team =
            [
              for (final u in list)
                if (u.uid != myUid) u,
            ]..sort((a, b) {
              if (a.isCrew != b.isCrew) return a.isCrew ? -1 : 1;
              return a.name.toLowerCase().compareTo(b.name.toLowerCase());
            });
        notify();
      },
      // No team list: only "someone else" is offered.
      onError: (Object _) {},
    );
  }

  /// Saves [member]'s WhatsApp number in their profile, for next time.
  Future<void> savePhone(AppUser member, String phone) async {
    await _auth?.setPhone(member.uid, phone);
  }

  @override
  void dispose() {
    _teamSub?.cancel();
    super.dispose();
  }
}
