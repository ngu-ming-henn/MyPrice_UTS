import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/campus_calendar.dart';
import '../viewmodels/settings_view_model.dart';
import 'ai_widgets.dart';

/// How the app dresses up for a festival: the colours of its slide on
/// Home, the things on it, the greeting and the robot's hat.
class FestiveLook {
  const FestiveLook({
    required this.greeting,
    required this.colors,
    required this.icons,
    required this.hat,
  });

  /// English (translated with tr).
  final String greeting;

  /// Dark enough for white text.
  final List<Color> colors;

  /// What stands on its slide (big first).
  final List<String> icons;
  final MascotHat hat;
}

const festiveLooks = <Occasion, FestiveLook>{
  Occasion.christmas: FestiveLook(
    greeting: 'Merry Christmas!',
    colors: [Color(0xFFC62828), Color(0xFF1B5E20)],
    icons: ['🎄', '🎁', '⛄'],
    hat: MascotHat.santa,
  ),
  Occasion.chineseNewYear: FestiveLook(
    greeting: 'Gong Xi Fa Cai!',
    colors: [Color(0xFFD32F2F), Color(0xFF8E0000)],
    icons: ['🧧', '🏮', '🍊'],
    hat: MascotHat.cny,
  ),
  Occasion.hariRaya: FestiveLook(
    greeting: 'Selamat Hari Raya Aidilfitri!',
    colors: [Color(0xFF1B5E20), Color(0xFF0D3B1E)],
    icons: ['🌙', '🕌', '✨'],
    hat: MascotHat.songkok,
  ),
  Occasion.gawai: FestiveLook(
    greeting: 'Selamat Hari Gawai! Gayu Guru Gerai Nyamai',
    colors: [Color(0xFFB23A1C), Color(0xFF3E2723)],
    icons: ['🌾', '🪶', '🍚'],
    hat: MascotHat.gawai,
  ),
  Occasion.merdeka: FestiveLook(
    greeting: 'Selamat Hari Merdeka!',
    colors: [Color(0xFF0D1A6B), Color(0xFFB71C1C)],
    icons: ['🇲🇾', '🎆', '✨'],
    hat: MascotHat.merdeka,
  ),
  Occasion.deepavali: FestiveLook(
    greeting: 'Happy Deepavali!',
    colors: [Color(0xFF6A1B9A), Color(0xFFBF360C)],
    icons: ['🪔', '🌼', '✨'],
    hat: MascotHat.deepavali,
  ),
};

/// The exam weeks' colours and things (no festive hat).
const examColors = [Color(0xFF283593), Color(0xFF4527A0)];
const examIcons = ['📚', '✍️', '☕'];

/// The festival the app is dressed for today (null: none today, or the
/// festive look is turned off in Settings).
Occasion? festiveNow(BuildContext context) {
  var on = true;
  try {
    on = context.watch<SettingsViewModel>().festiveOn;
  } on ProviderNotFoundException {
    // A screen shown on its own (tests): by the date.
  }
  return on ? festivalOn(DateTime.now()) : null;
}

/// The robot's hat today (null: none).
MascotHat? festiveHat(BuildContext context) =>
    festiveLooks[festiveNow(context)]?.hat;
