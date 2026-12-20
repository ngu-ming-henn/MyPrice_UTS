import 'package:flutter/material.dart'
    show Brightness, ChangeNotifier, ThemeMode;
import 'package:shared_preferences/shared_preferences.dart';

/// The admin's look, kept in the browser (shared_preferences uses its local
/// storage): light or dark mode, and the side menu open or folded to icons.
class AdminSettingsViewModel extends ChangeNotifier {
  AdminSettingsViewModel(this._prefs);

  final SharedPreferences _prefs;
  static const themeKey = 'admin.themeMode';
  static const menuKey = 'admin.menuFolded';

  /// The computer's setting until the admin picks light or dark.
  ThemeMode get themeMode => switch (_prefs.getString(themeKey)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  /// Switches to the other look from the one on screen.
  Future<void> toggleTheme(Brightness shown) async {
    await _prefs.setString(
      themeKey,
      shown == Brightness.dark ? ThemeMode.light.name : ThemeMode.dark.name,
    );
    notifyListeners();
  }

  /// Folded to icons, or null until the admin folds or opens it (then the
  /// window's width decides).
  bool? get menuFolded => _prefs.getBool(menuKey);

  Future<void> setMenuFolded(bool value) async {
    await _prefs.setBool(menuKey, value);
    notifyListeners();
  }
}
