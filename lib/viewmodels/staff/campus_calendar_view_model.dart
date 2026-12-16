import '../../core/constants.dart';
import '../../models/campus_calendar.dart';
import '../../core/utils/format.dart';
import '../../models/money.dart';
import '../../services/money_service.dart';
import '../view_model.dart';

/// Campus calendar: the owner marks each week as normal, exam, semester
/// break or event (live), and sees how the kinds of week compared in the
/// closed days. The restock plan uses the marks too.
class CampusCalendarViewModel extends ViewModel {
  CampusCalendarViewModel(this._money, {DateTime? now})
    : thisWeek = weekStart(now ?? DateTime.now()) {
    follow(_money.watchCalendar(), (map) => _types = map);
    final today = dateOnly(now ?? DateTime.now());
    follow(
      _money.watchClosingsSince(
        DateTime(today.year, today.month, today.day - AppRules.historyDays),
      ),
      (list) => _closings = list,
    );
  }

  final MoneyService _money;

  /// Monday of the current week.
  final DateTime thisWeek;
  Map<String, String>? _types;
  List<DayClosing> _closings = const [];

  bool get loading => _types == null && error == null;

  /// Profit per day by kind of campus week (last [AppRules.historyDays]).
  WeekComparison get weeks => WeekComparison.of(_closings, _types ?? const {});

  DateTime _week(int offset) =>
      DateTime(thisWeek.year, thisWeek.month, thisWeek.day + 7 * offset);

  /// This week and the next 15 (about one semester).
  List<DateTime> get comingWeeks => [for (var i = 0; i < 16; i++) _week(i)];

  /// The last 12 weeks: marking them lets the app compare past sales.
  List<DateTime> get pastWeeks => [for (var i = 1; i <= 12; i++) _week(-i)];

  String typeOf(DateTime monday) => _types?[dayId(monday)] ?? WeekType.normal;

  /// Returns false if the change is queued offline.
  Future<bool> setType(DateTime monday, String type) =>
      _money.setWeekType(monday, type);

  /// The kind of week [monday] starts on the UTS academic calendar:
  /// revision and exams are exam weeks, mid- and end-semester breaks are
  /// breaks, registration is an event; null: a normal teaching week.
  static String? utsTypeOf(DateTime monday) {
    final sunday = monday.add(const Duration(days: 6));
    String? type;
    for (final d in utsCalendar) {
      final overlaps =
          !d.span.start.isAfter(sunday) && !d.span.end.isBefore(monday);
      if (!overlaps) continue;
      final kind = switch (d.kind) {
        CampusDateKind.revision || CampusDateKind.exams => WeekType.exam,
        CampusDateKind.rest => WeekType.semesterBreak,
        CampusDateKind.registration => WeekType.event,
        _ => null,
      };
      // Exams win over a break or registration in the same week.
      if (kind == WeekType.exam || (kind != null && type == null)) {
        type = kind;
      }
    }
    return type;
  }

  /// Marks the coming and past weeks from the UTS academic calendar
  /// (weeks already marked by hand stay). Returns how many changed.
  Future<int> fillFromUts() => run(() async {
    var changed = 0;
    for (final monday in [...pastWeeks, ...comingWeeks]) {
      final type = utsTypeOf(monday);
      if (type == null || typeOf(monday) != WeekType.normal) continue;
      await _money.setWeekType(monday, type);
      changed++;
    }
    return changed;
  });
}
