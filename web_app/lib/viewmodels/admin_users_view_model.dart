import 'package:smartshop/core/constants.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/services/auth_service.dart';
import 'package:smartshop/viewmodels/view_model.dart';

/// Active means: opened the app in the last this many days.
const activeDays = 7;

bool isActive(AppUser u, DateTime now) {
  final seen = u.lastSeenAt;
  return seen != null && now.difference(seen).inDays < activeDays;
}

/// Web Admin Users: every account (live), searched and filtered by role or
/// "active", a password-reset email for someone who forgot theirs, and
/// changing a role (student, crew or owner). The rules never let the admin
/// change their own role or another admin's.
class AdminUsersViewModel extends ViewModel {
  AdminUsersViewModel(this._auth, this._myUid, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    follow(_auth.watchAllUsers(), (list) => _all = list);
  }

  final AuthService _auth;
  final String _myUid;
  final DateTime Function() _clock;
  List<AppUser>? _all;
  String _query = '';

  /// A UserRoles value, or null for everyone.
  String? role;

  /// Only people active in the last [activeDays] days.
  bool activeOnly = false;

  bool get loading => _all == null && error == null;

  DateTime get now => _clock();

  /// How many accounts have [r] (null: all).
  int count(String? r) => r == null
      ? (_all?.length ?? 0)
      : (_all ?? const <AppUser>[]).where((u) => u.role == r).length;

  int get activeCount =>
      (_all ?? const <AppUser>[]).where((u) => isActive(u, now)).length;

  List<AppUser> get users =>
      (_all ?? const <AppUser>[]).where(_matches).toList()..sort((a, b) {
        // Admins, owners, crew, then students; by name in each.
        final byRole = _rank(a.role).compareTo(_rank(b.role));
        return byRole != 0
            ? byRole
            : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });

  static int _rank(String r) => switch (r) {
    UserRoles.admin => 0,
    UserRoles.staff => 1,
    UserRoles.crew => 2,
    _ => 3,
  };

  bool _matches(AppUser u) {
    if (role != null && u.role != role) return false;
    if (activeOnly && !isActive(u, now)) return false;
    if (_query.isEmpty) return true;
    return u.name.toLowerCase().contains(_query) ||
        u.email.toLowerCase().contains(_query) ||
        u.studentId.toLowerCase().contains(_query);
  }

  bool isMe(AppUser u) => u.uid == _myUid;

  /// Admins (and yourself) keep their role; it is changed in the console.
  bool canChangeRole(AppUser u) => !isMe(u) && !u.isAdmin;

  void search(String text) {
    _query = text.trim().toLowerCase();
    notify();
  }

  void filter(String? value) {
    role = value;
    notify();
  }

  void setActiveOnly(bool value) {
    activeOnly = value;
    notify();
  }

  Future<void> setRole(AppUser user, String newRole) {
    if (!canChangeRole(user)) {
      throw StateError('This role cannot be changed here.');
    }
    return run(() => _auth.setRole(user, newRole));
  }

  /// Firebase emails [user] a link to choose a new password.
  Future<void> sendPasswordReset(AppUser user) =>
      run(() => _auth.sendPasswordReset(user.email));
}
