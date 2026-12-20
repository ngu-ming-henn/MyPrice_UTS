// The year at UTS: the academic calendar, Sarawak's festivals and public
// holidays, and the special times ("occasions") the koperasi can run deals
// for. The app dresses up for the festivals (see festive.dart).
//
// Sources (update once a year):
// - UTS Academic Calendar for Undergraduates, Session 2026/2027
//   (uts.edu.my/academiccalendar, Amended Revision No. 2-2026).
// - Sarawak public holidays 2027 (Prime Minister's Department schedule).
//   Dates that follow the moon are marked tentative.

/// A special time the koperasi can set deals for. Festivals also change
/// the app's look.
enum Occasion {
  exams,
  christmas,
  chineseNewYear,
  hariRaya,
  gawai,
  merdeka,
  deepavali;

  /// Saved on a product's deal (`dealOccasion`).
  String get id => name;

  /// English (translated with tr).
  String get label => switch (this) {
    exams => 'Exam weeks',
    christmas => 'Christmas',
    chineseNewYear => 'Chinese New Year',
    hariRaya => 'Hari Raya',
    gawai => 'Gawai',
    merdeka => 'Merdeka',
    deepavali => 'Deepavali',
  };

  String get emoji => switch (this) {
    exams => '📚',
    christmas => '🎄',
    chineseNewYear => '🧧',
    hariRaya => '🌙',
    gawai => '🌾',
    merdeka => '🇲🇾',
    deepavali => '🪔',
  };

  bool get isFestival => this != exams;

  /// For small places, e.g. "11 days to Xmas".
  String get shortLabel => switch (this) {
    exams => 'Exams',
    christmas => 'Xmas',
    chineseNewYear => 'CNY',
    hariRaya => 'Raya',
    gawai => 'Gawai',
    merdeka => 'Merdeka',
    deepavali => 'Deepavali',
  };

  static Occasion? byId(String? id) =>
      values.where((o) => o.id == id).firstOrNull;
}

/// From [start] to [end], both days included.
class DateSpan {
  DateSpan(DateTime start, DateTime end)
    : start = DateTime(start.year, start.month, start.day),
      end = DateTime(end.year, end.month, end.day);

  final DateTime start;
  final DateTime end;

  bool contains(DateTime time) {
    final day = DateTime(time.year, time.month, time.day);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  /// Whole days from [time]'s day to [start] (0: starts today).
  int daysUntil(DateTime time) =>
      start.difference(DateTime(time.year, time.month, time.day)).inDays;
}

enum CampusDateKind {
  registration,
  classes,
  rest,
  revision,
  exams,
  festival,
  holiday,
}

/// A day or a few days on the calendar.
class CampusDate {
  CampusDate(
    this.title,
    DateTime start,
    DateTime end, {
    required this.kind,
    required this.emoji,
    this.occasion,
    this.publicHoliday = false,
    this.tentative = false,
    this.note,
  }) : span = DateSpan(start, end);

  CampusDate.day(
    String title,
    DateTime day, {
    required CampusDateKind kind,
    required String emoji,
    Occasion? occasion,
    bool publicHoliday = true,
    bool tentative = false,
    String? note,
  }) : this(
         title,
         day,
         day,
         kind: kind,
         emoji: emoji,
         occasion: occasion,
         publicHoliday: publicHoliday,
         tentative: tentative,
         note: note,
       );

  /// English (translated with tr).
  final String title;
  final DateSpan span;
  final CampusDateKind kind;
  final String emoji;

  /// The occasion it belongs to (deals and the festive look).
  final Occasion? occasion;

  /// A public holiday in Sarawak: the koperasi is closed.
  final bool publicHoliday;

  /// Follows the moon: the date may move a day.
  final bool tentative;
  final String? note;
}

DateTime _d(int y, int m, int d) => DateTime(y, m, d);

/// UTS undergraduate academic calendar, Session 2026/2027.
final utsCalendar = <CampusDate>[
  // September semester
  CampusDate(
    'Registration and orientation',
    _d(2026, 9, 29),
    _d(2026, 10, 2),
    kind: CampusDateKind.registration,
    emoji: '📝',
  ),
  CampusDate(
    'Classes (September semester)',
    _d(2026, 10, 5),
    _d(2026, 11, 22),
    kind: CampusDateKind.classes,
    emoji: '📚',
  ),
  CampusDate(
    'Mid-semester break',
    _d(2026, 11, 23),
    _d(2026, 11, 29),
    kind: CampusDateKind.rest,
    emoji: '🏖️',
  ),
  CampusDate(
    'Classes (September semester)',
    _d(2026, 11, 30),
    _d(2027, 1, 17),
    kind: CampusDateKind.classes,
    emoji: '📚',
  ),
  CampusDate(
    'Revision week',
    _d(2027, 1, 18),
    _d(2027, 1, 24),
    kind: CampusDateKind.revision,
    emoji: '📖',
    occasion: Occasion.exams,
  ),
  CampusDate(
    'Final exams',
    _d(2027, 1, 25),
    _d(2027, 2, 7),
    kind: CampusDateKind.exams,
    emoji: '✍️',
    occasion: Occasion.exams,
    note: 'Exams end before Chinese New Year Eve (by 4 Feb).',
  ),
  CampusDate(
    'End-semester break',
    _d(2027, 2, 8),
    _d(2027, 2, 21),
    kind: CampusDateKind.rest,
    emoji: '🏖️',
  ),
  // February semester
  CampusDate(
    'Registration and orientation',
    _d(2027, 2, 16),
    _d(2027, 2, 19),
    kind: CampusDateKind.registration,
    emoji: '📝',
  ),
  CampusDate(
    'Classes (February semester)',
    _d(2027, 2, 22),
    _d(2027, 4, 11),
    kind: CampusDateKind.classes,
    emoji: '📚',
  ),
  CampusDate(
    'Mid-semester break',
    _d(2027, 4, 12),
    _d(2027, 4, 18),
    kind: CampusDateKind.rest,
    emoji: '🏖️',
  ),
  CampusDate(
    'Classes (February semester)',
    _d(2027, 4, 19),
    _d(2027, 6, 6),
    kind: CampusDateKind.classes,
    emoji: '📚',
  ),
  CampusDate(
    'Revision week',
    _d(2027, 6, 7),
    _d(2027, 6, 13),
    kind: CampusDateKind.revision,
    emoji: '📖',
    occasion: Occasion.exams,
  ),
  CampusDate(
    'Final exams',
    _d(2027, 6, 14),
    _d(2027, 6, 27),
    kind: CampusDateKind.exams,
    emoji: '✍️',
    occasion: Occasion.exams,
  ),
  CampusDate(
    'End-semester break',
    _d(2027, 6, 28),
    _d(2027, 7, 11),
    kind: CampusDateKind.rest,
    emoji: '🏖️',
  ),
  // July (short) semester
  CampusDate(
    'Classes (July short semester)',
    _d(2027, 7, 12),
    _d(2027, 8, 29),
    kind: CampusDateKind.classes,
    emoji: '📚',
  ),
  CampusDate(
    'Revision week',
    _d(2027, 8, 30),
    _d(2027, 9, 5),
    kind: CampusDateKind.revision,
    emoji: '📖',
    occasion: Occasion.exams,
  ),
  CampusDate(
    'Final exams',
    _d(2027, 9, 6),
    _d(2027, 9, 12),
    kind: CampusDateKind.exams,
    emoji: '✍️',
    occasion: Occasion.exams,
  ),
  CampusDate(
    'End-semester break',
    _d(2027, 9, 13),
    _d(2027, 9, 26),
    kind: CampusDateKind.rest,
    emoji: '🏖️',
  ),
];

/// Festivals and public holidays in Sarawak, December 2026 to 2027.
final sarawakHolidays = <CampusDate>[
  CampusDate.day(
    'Christmas Day',
    _d(2026, 12, 25),
    kind: CampusDateKind.festival,
    emoji: '🎄',
    occasion: Occasion.christmas,
  ),
  CampusDate.day(
    "New Year's Day",
    _d(2027, 1, 1),
    kind: CampusDateKind.holiday,
    emoji: '🎉',
  ),
  CampusDate(
    'Chinese New Year',
    _d(2027, 2, 6),
    _d(2027, 2, 8),
    kind: CampusDateKind.festival,
    emoji: '🧧',
    occasion: Occasion.chineseNewYear,
    publicHoliday: true,
  ),
  CampusDate(
    'Hari Raya Aidilfitri',
    _d(2027, 3, 10),
    _d(2027, 3, 11),
    kind: CampusDateKind.festival,
    emoji: '🌙',
    occasion: Occasion.hariRaya,
    publicHoliday: true,
    tentative: true,
  ),
  CampusDate.day(
    'Good Friday',
    _d(2027, 3, 26),
    kind: CampusDateKind.holiday,
    emoji: '✝️',
  ),
  CampusDate.day(
    'Labour Day',
    _d(2027, 5, 1),
    kind: CampusDateKind.holiday,
    emoji: '🛠️',
  ),
  CampusDate.day(
    'Hari Raya Haji',
    _d(2027, 5, 17),
    kind: CampusDateKind.holiday,
    emoji: '🕌',
    tentative: true,
  ),
  CampusDate.day(
    'Wesak Day',
    _d(2027, 5, 20),
    kind: CampusDateKind.holiday,
    emoji: '🪷',
  ),
  CampusDate(
    'Gawai Dayak',
    _d(2027, 6, 1),
    _d(2027, 6, 2),
    kind: CampusDateKind.festival,
    emoji: '🌾',
    occasion: Occasion.gawai,
    publicHoliday: true,
  ),
  CampusDate.day(
    'Awal Muharram',
    _d(2027, 6, 6),
    kind: CampusDateKind.holiday,
    emoji: '🌙',
    tentative: true,
  ),
  CampusDate.day(
    "Agong's Birthday",
    _d(2027, 6, 7),
    kind: CampusDateKind.holiday,
    emoji: '👑',
  ),
  CampusDate.day(
    'Sarawak Day',
    _d(2027, 7, 22),
    kind: CampusDateKind.holiday,
    emoji: '🦜',
  ),
  CampusDate.day(
    'Maulidur Rasul',
    _d(2027, 8, 15),
    kind: CampusDateKind.holiday,
    emoji: '🕌',
    tentative: true,
  ),
  CampusDate.day(
    'Merdeka Day',
    _d(2027, 8, 31),
    kind: CampusDateKind.festival,
    emoji: '🇲🇾',
    occasion: Occasion.merdeka,
  ),
  CampusDate.day(
    'Malaysia Day',
    _d(2027, 9, 16),
    kind: CampusDateKind.festival,
    emoji: '🇲🇾',
    occasion: Occasion.merdeka,
  ),
  CampusDate.day(
    "Sarawak Governor's Birthday",
    _d(2027, 10, 9),
    kind: CampusDateKind.holiday,
    emoji: '👑',
  ),
  CampusDate.day(
    'Deepavali',
    _d(2027, 10, 28),
    kind: CampusDateKind.festival,
    emoji: '🪔',
    occasion: Occasion.deepavali,
    publicHoliday: false,
    tentative: true,
    note: 'Not a public holiday in Sarawak.',
  ),
  CampusDate.day(
    'Christmas Day',
    _d(2027, 12, 25),
    kind: CampusDateKind.festival,
    emoji: '🎄',
    occasion: Occasion.christmas,
  ),
];

/// When each occasion is on: its deals, and the festive look. A festival
/// starts about a week or two early, like the decorations in town.
final occasionWindows = <Occasion, List<DateSpan>>{
  Occasion.exams: [
    for (final d in utsCalendar)
      if (d.kind == CampusDateKind.revision)
        DateSpan(
          d.span.start,
          utsCalendar
              .firstWhere(
                (e) =>
                    e.kind == CampusDateKind.exams &&
                    !e.span.start.isBefore(d.span.start),
              )
              .span
              .end,
        ),
  ],
  Occasion.christmas: [
    DateSpan(_d(2026, 12, 11), _d(2026, 12, 26)),
    DateSpan(_d(2027, 12, 11), _d(2027, 12, 26)),
  ],
  Occasion.chineseNewYear: [DateSpan(_d(2027, 1, 27), _d(2027, 2, 10))],
  Occasion.hariRaya: [DateSpan(_d(2027, 3, 1), _d(2027, 3, 14))],
  Occasion.gawai: [DateSpan(_d(2027, 5, 22), _d(2027, 6, 3))],
  Occasion.merdeka: [DateSpan(_d(2027, 8, 24), _d(2027, 9, 16))],
  Occasion.deepavali: [DateSpan(_d(2027, 10, 19), _d(2027, 10, 30))],
};

/// Whether [occasion] is on at [time].
bool occasionIsOn(Occasion occasion, DateTime time) =>
    (occasionWindows[occasion] ?? const []).any((w) => w.contains(time));

/// The occasions on at [time] (festivals first).
List<Occasion> occasionsOn(DateTime time) => [
  for (final o in Occasion.values.reversed)
    if (occasionIsOn(o, time)) o,
];

/// The festival the app dresses up for at [time], if any.
Occasion? festivalOn(DateTime time) =>
    occasionsOn(time).where((o) => o.isFestival).firstOrNull;

/// [occasion]'s window that is on at [time], else the next one (null: no
/// more dates known).
DateSpan? windowOf(Occasion occasion, DateTime time) {
  final day = DateTime(time.year, time.month, time.day);
  for (final w in occasionWindows[occasion] ?? const <DateSpan>[]) {
    if (!w.end.isBefore(day)) return w;
  }
  return null;
}

/// The public holiday on [time]'s day (the koperasi is closed), if any.
CampusDate? holidayOn(DateTime time) => sarawakHolidays
    .where((h) => h.publicHoliday && h.span.contains(time))
    .firstOrNull;

/// The next exams or festival day (or the ones on now).
CampusDate? nextHighlight(DateTime time) => comingDates(time)
    .where(
      (d) =>
          d.kind == CampusDateKind.exams || d.kind == CampusDateKind.festival,
    )
    .firstOrNull;

/// Everything on the calendar that is on now or still to come within
/// [days], soonest first.
List<CampusDate> comingDates(DateTime time, {int days = 365}) {
  final today = DateTime(time.year, time.month, time.day);
  final until = today.add(Duration(days: days));
  return [
    for (final d in [...utsCalendar, ...sarawakHolidays])
      if (!d.span.end.isBefore(today) && !d.span.start.isAfter(until)) d,
  ]..sort((a, b) => a.span.start.compareTo(b.span.start));
}
