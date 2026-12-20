import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/models/app_user.dart';
import 'package:smartshop/models/order.dart';
import 'package:smartshop/services/auth_service.dart';
import 'package:smartshop/services/order_service.dart';
import 'package:smartshop/viewmodels/view_model.dart';

import 'admin_users_view_model.dart' show activeDays, isActive;

/// Web Admin Dashboard: the accounts (live) and the orders of the last 30
/// days, as a quick picture: users by role, new and active users, sign-ups
/// per day, when people last opened the app, and today's shop numbers.
class AdminDashboardViewModel extends ViewModel {
  AdminDashboardViewModel(
    AuthService auth,
    OrderService orders, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    follow(auth.watchAllUsers(), (list) => _users = list);
    follow(
      orders.watchOrdersSince(
        DateTime(_today.year, _today.month, _today.day - (days - 1)),
      ),
      (list) => _orders = list,
    );
  }

  /// The sign-up chart covers this many days.
  static const days = 30;

  final DateTime Function() _clock;
  List<AppUser>? _users;
  List<Order>? _orders;

  bool get loading => (_users == null || _orders == null) && error == null;

  DateTime get now => _clock();
  DateTime get _today => dateOnly(now);
  List<AppUser> get _all => _users ?? const [];

  int get totalUsers => _all.length;
  int count(String role) => _all.where((u) => u.role == role).length;

  int get newThisWeek => _all
      .where(
        (u) => u.createdAt != null && now.difference(u.createdAt!).inDays < 7,
      )
      .length;

  int get activeUsers => _all.where((u) => isActive(u, now)).length;

  int get activePct =>
      totalUsers == 0 ? 0 : (activeUsers * 100 / totalUsers).round();

  /// New accounts per day, oldest first ([days] days up to today).
  List<({DateTime day, int count})> get signUps {
    final start = DateTime(_today.year, _today.month, _today.day - (days - 1));
    final counts = List.filled(days, 0);
    for (final u in _all) {
      final c = u.createdAt;
      if (c == null) continue;
      final i = daysUntil(c, from: start);
      if (i >= 0 && i < days) counts[i]++;
    }
    return [
      for (var i = 0; i < days; i++)
        (
          day: DateTime(start.year, start.month, start.day + i),
          count: counts[i],
        ),
    ];
  }

  /// When people last opened the app: today, this week, this month, longer
  /// ago (or never since "last active" was added).
  List<(String, int)> get lastSeenGroups {
    var today = 0, week = 0, month = 0, older = 0;
    for (final u in _all) {
      final seen = u.lastSeenAt;
      if (seen == null) {
        older++;
      } else if (!seen.isBefore(_today)) {
        today++;
      } else if (now.difference(seen).inDays < activeDays) {
        week++;
      } else if (now.difference(seen).inDays < 30) {
        month++;
      } else {
        older++;
      }
    }
    return [
      ('Today', today),
      ('This week', week),
      ('This month', month),
      ('Longer ago', older),
    ];
  }

  /// The newest accounts.
  List<AppUser> get recentUsers => ([
    ..._all.where((u) => u.createdAt != null),
  ]..sort((a, b) => b.createdAt!.compareTo(a.createdAt!))).take(6).toList();

  List<Order> get _list => _orders ?? const [];

  /// Collected today: the money taken.
  List<Order> get _soldToday => _list
      .where((o) => o.isCollected && !o.paidTime.isBefore(_today))
      .toList();

  int get salesTodaySen => _soldToday.fold(0, (s, o) => s + o.totalSen);
  int get ordersToday => _soldToday.length;

  /// Pre-orders waiting to be paid, packed or collected.
  int get waiting => _list.where((o) => o.isPending || o.isReady).length;

  /// Sales per day for the last 7 days (the small trend).
  List<int> get salesWeek {
    final start = DateTime(_today.year, _today.month, _today.day - 6);
    final sen = List.filled(7, 0);
    for (final o in _list.where((o) => o.isCollected)) {
      final i = daysUntil(o.paidTime, from: start);
      if (i >= 0 && i < 7) sen[i] += o.totalSen;
    }
    return sen;
  }

  int get salesWeekSen => salesWeek.fold(0, (s, v) => s + v);

  /// Owners and crew together (people working at the koperasi).
  int get staffCount => count(UserRoles.staff) + count(UserRoles.crew);
}
