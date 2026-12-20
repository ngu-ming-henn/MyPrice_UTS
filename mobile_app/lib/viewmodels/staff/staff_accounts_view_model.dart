import '../../core/constants.dart';
import '../../models/app_user.dart';
import '../../services/auth_service.dart';
import '../view_model.dart';

/// More -> Team (owners only): the owners, the part-time crew and the
/// emails added before they had an account, all live. Owners add people,
/// change roles and remove people from the team (they become students).
class StaffAccountsViewModel extends ViewModel {
  StaffAccountsViewModel(this._auth, this._myUid) {
    follow(_auth.watchTeam(), (list) => _team = list);
    follow(_auth.watchInvites(), (list) => _invites = list);
  }

  final AuthService _auth;
  final String _myUid;
  List<AppUser>? _team;
  List<TeamInvite>? _invites;

  bool get loading => (_team == null || _invites == null) && error == null;

  List<AppUser> _sorted(bool Function(AppUser) where) =>
      (_team ?? const <AppUser>[]).where(where).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

  /// A-Z by name.
  List<AppUser> get owners => _sorted((u) => u.isOwner);
  List<AppUser> get crew => _sorted((u) => u.isCrew);

  bool isMe(AppUser user) => user.uid == _myUid;

  /// Added emails that have no account yet.
  List<TeamInvite> get waiting {
    final joined = {
      for (final u in _team ?? const <AppUser>[]) u.email.toLowerCase(),
    };
    return (_invites ?? const <TeamInvite>[])
        .where((i) => !joined.contains(i.email))
        .toList();
  }

  /// True when they already had an account (changed now), false when the
  /// email waits until they register.
  Future<bool> add(String email, {required String role}) =>
      _auth.addToTeam(email, role, byUid: _myUid);

  Future<void> makeOwner(AppUser user) => _auth.setRole(user, UserRoles.staff);

  Future<void> makeCrew(AppUser user) => _auth.setRole(user, UserRoles.crew);

  /// Back to a normal student account: their orders and points stay.
  Future<void> removeFromTeam(AppUser user) =>
      _auth.setRole(user, UserRoles.student);

  Future<void> removeInvite(String email) => _auth.removeInvite(email);
}
