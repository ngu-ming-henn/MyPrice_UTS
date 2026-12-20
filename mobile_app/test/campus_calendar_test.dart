import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartshop/core/constants.dart';
import 'package:smartshop/core/utils/format.dart';
import 'package:smartshop/models/campus_calendar.dart';
import 'package:smartshop/models/product.dart';
import 'package:smartshop/viewmodels/settings_view_model.dart';
import 'package:smartshop/viewmodels/staff/campus_calendar_view_model.dart';

/// The UTS academic calendar 2026/2027, Sarawak's festivals and holidays,
/// and the occasions deals and the festive look follow.
void main() {
  setUpAll(() => initializeDateFormatting('ms'));
  DateTime d(int y, int m, int day) => DateTime(y, m, day, 10);

  test('occasions are on during their dates only', () {
    expect(occasionIsOn(Occasion.christmas, d(2026, 12, 14)), isTrue);
    expect(occasionIsOn(Occasion.christmas, d(2026, 12, 1)), isFalse);
    expect(occasionIsOn(Occasion.christmas, d(2026, 12, 26)), isTrue);
    expect(occasionIsOn(Occasion.christmas, d(2026, 12, 27)), isFalse);
    // Revision week to the last exam day.
    expect(occasionIsOn(Occasion.exams, d(2027, 1, 18)), isTrue);
    expect(occasionIsOn(Occasion.exams, d(2027, 2, 7)), isTrue);
    expect(occasionIsOn(Occasion.exams, d(2027, 1, 10)), isFalse);
    expect(occasionIsOn(Occasion.exams, d(2027, 6, 20)), isTrue);
    expect(occasionIsOn(Occasion.gawai, d(2027, 6, 1)), isTrue);
  });

  test('the festive look: the festival, even during exams', () {
    expect(festivalOn(d(2026, 12, 20)), Occasion.christmas);
    expect(festivalOn(d(2027, 2, 3)), Occasion.chineseNewYear);
    expect(occasionsOn(d(2027, 2, 3)), contains(Occasion.exams));
    expect(festivalOn(d(2027, 1, 10)), isNull);
    expect(festivalOn(d(2027, 10, 28)), Occasion.deepavali);
  });

  test(
    'public holidays close the koperasi (Deepavali is not one in Sarawak)',
    () {
      expect(holidayOn(d(2026, 12, 25))?.title, 'Christmas Day');
      expect(holidayOn(d(2027, 2, 8))?.title, 'Chinese New Year');
      expect(holidayOn(d(2027, 6, 2))?.title, 'Gawai Dayak');
      expect(holidayOn(d(2027, 10, 28)), isNull);
      expect(holidayOn(d(2026, 12, 14)), isNull);
    },
  );

  test('the next window, and what is coming up, soonest first', () {
    final exams = windowOf(Occasion.exams, d(2026, 12, 14))!;
    expect(exams.start, DateTime(2027, 1, 18));
    expect(exams.end, DateTime(2027, 2, 7));
    expect(exams.daysUntil(d(2026, 12, 14)), 35);

    final coming = comingDates(d(2026, 12, 14));
    expect(coming.first.title, 'Classes (September semester)'); // on now
    for (var i = 1; i < coming.length; i++) {
      expect(coming[i].span.start.isBefore(coming[i - 1].span.start), isFalse);
    }
    expect(coming.map((c) => c.title), contains('Gawai Dayak'));
    // November's break is over; the next one is in April.
    expect(
      coming.firstWhere((c) => c.title == 'Mid-semester break').span.start,
      DateTime(2027, 4, 12),
    );
  });

  test('a deal for an occasion is on only during it', () {
    const kinder = Product(
      barcode: 'k',
      name: 'Kinder Bueno',
      category: 'Snacks',
      priceSen: 450,
      stock: 10,
      lowStockThreshold: 3,
      saveFoodPriceSen: 360,
      dealOccasion: 'christmas',
    );
    expect(kinder.dealIsOnAt(d(2026, 12, 20)), isTrue);
    expect(kinder.dealIsOnAt(d(2027, 1, 5)), isFalse);
    const unknown = Product(
      barcode: 'u',
      name: 'Old deal',
      category: 'Snacks',
      priceSen: 450,
      stock: 10,
      lowStockThreshold: 3,
      saveFoodPriceSen: 360,
      dealOccasion: 'no-such-occasion',
    );
    expect(unknown.isOnSaveFood, isFalse);
    expect(unknown.effectivePriceSen, 450);
  });

  test("the owner's weeks from the UTS calendar", () {
    String? week(int y, int m, int day) =>
        CampusCalendarViewModel.utsTypeOf(DateTime(y, m, day));
    expect(week(2027, 1, 18), WeekType.exam); // revision week
    expect(week(2027, 2, 1), WeekType.exam);
    expect(week(2027, 2, 8), WeekType.semesterBreak);
    expect(week(2026, 11, 23), WeekType.semesterBreak);
    expect(week(2026, 9, 28), WeekType.event); // registration
    expect(week(2026, 12, 7), isNull); // classes
  });

  test('day ranges read short', () {
    expect(
      formatDayRange(DateTime(2026, 12, 25), DateTime(2026, 12, 25)),
      '25 Dec',
    );
    expect(
      formatDayRange(DateTime(2027, 1, 18), DateTime(2027, 1, 24)),
      '18–24 Jan',
    );
    expect(
      formatDayRange(DateTime(2027, 1, 27), DateTime(2027, 2, 10)),
      '27 Jan – 10 Feb',
    );
  });

  test('the festive look can be previewed or turned off', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsViewModel(await SharedPreferences.getInstance());
    expect(settings.festiveMode, SettingsViewModel.festiveAuto);
    await settings.setFestiveMode(Occasion.gawai.id);
    expect(settings.festiveMode, 'gawai');
    await settings.setFestiveMode(SettingsViewModel.festiveOff);
    expect(settings.festiveMode, 'off');
  });
}
