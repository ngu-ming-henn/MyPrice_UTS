import '../../models/campus_calendar.dart';
import '../../models/product.dart';
import '../../services/product_service.dart';
import '../view_model.dart';

/// The campus calendar: what is on at UTS (classes, breaks, exams) and the
/// festivals and public holidays in Sarawak, from today on, by month; how
/// many deals the koperasi has for each occasion.
class CalendarViewModel extends ViewModel {
  CalendarViewModel(ProductService products, {DateTime? now})
    : now = now ?? DateTime.now() {
    follow(products.watchActiveProducts(), (list) => _products = list);
  }

  final DateTime now;
  List<Product>? _products;

  /// The coming year, month by month (the first day of the month, its
  /// dates).
  List<(DateTime, List<CampusDate>)> get months {
    final byMonth = <DateTime, List<CampusDate>>{};
    for (final d in comingDates(now)) {
      // Things already running are listed in this month.
      final start = d.span.start.isBefore(now) ? now : d.span.start;
      byMonth.putIfAbsent(DateTime(start.year, start.month), () => []).add(d);
    }
    return [for (final e in byMonth.entries) (e.key, e.value)];
  }

  bool isNow(CampusDate d) => d.span.contains(now);

  /// What is on today.
  List<CampusDate> get today => [
    for (final d in comingDates(now, days: 0))
      if (d.span.contains(now)) d,
  ];

  /// The next final exams (or the ones going on).
  CampusDate? get nextExams =>
      comingDates(now).where((d) => d.kind == CampusDateKind.exams).firstOrNull;

  /// The next festival day (or today's).
  CampusDate? get nextFestival =>
      comingDates(now)
          .where((d) => d.kind == CampusDateKind.festival)
          .firstOrNull;

  /// Products with a deal set for [occasion] (on during its dates).
  int dealsFor(Occasion occasion) => (_products ?? const <Product>[])
      .where((p) => p.dealOccasion == occasion.id && p.saveFoodPriceSen != null)
      .length;
}
