import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// UTS colours (navy and gold from uts.edu.my). Green stays for the
/// sustainability features: green points, no plastic bag, receipts saved.
/// One colour per feature, the same wherever it shows (the Home tabs,
/// the Profile shortcuts), so each is easy to spot.
class FeatureColors {
  FeatureColors._();
  static const orders = Color(0xFF1E88E5);
  static const wallet = Color(0xFFC9A227);
  static const calendar = Color(0xFF3949AB);
  static const map = Color(0xFF00897B);
  static const points = Color(0xFF2E7D32);
  static const money = Color(0xFF2E7D32);
  static const about = Color(0xFF607D8B);
}

class AppColors {
  AppColors._();
  static const primary = Color(0xFF262476); // UTS navy: app bar, main buttons
  static const primaryBright = Color(0xFF3A57E8); // gradients, focus
  static const primaryLight = Color(0xFFDCDDF7); // chips, highlights
  static const accent = Color(0xFFD4AF37); // UTS gold: badges, "Ready"
  static const eco = Color(0xFF2E7D32); // green: points and sustainability
  static const background = Color(0xFFF5F4FB); // soft pearl
  static const error = Color(0xFFD32F2F); // out of stock, errors
  static const warning = Color(
    0xFFE65100,
  ); // low stock (dark orange, AA contrast)
  static const textOnAccent = Color(0xFF3E2723);

  // Dark mode
  static const backgroundDark = Color(0xFF0E1022);
  static const surfaceDark = Color(0xFF191B33);
  static const appBarDark = Color(0xFF1A1950);
  static const primaryOnDark = Color(0xFFA3AEFF); // navy is too dark here
  static const ecoOnDark = Color(0xFF7BC47F);

  // Orange for small text (e.g. "Low stock"), readable (WCAG AA 4.5:1) on
  // light and dark backgrounds; [warning] stays for icons and fills.
  static const warningText = Color(0xFFB03A00);
  static const warningOnDark = Color(0xFFFFB74D);

  /// Navy to blue: splash, login and register headers, main buttons.
  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [primary, primaryBright],
  );

  /// Deep navy of the opening screen and the login header (they meet in
  /// the middle of the opening animation).
  static const openingGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF1C1A5E), primary, Color(0xFF34349A)],
    stops: [0, 0.55, 1],
  );

  /// Pearl background of the student Home and the AI assistant: white,
  /// then a touch of lavender and mint (soft AI-assistant look).
  static const pearlGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFBFAFE), Color(0xFFF1EFFB), Color(0xFFE3F4F1)],
    stops: [0, 0.6, 1],
  );
  static const pearlGradientDark = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF0E1022), Color(0xFF16163A), Color(0xFF0F2A2C)],
    stops: [0, 0.6, 1],
  );

  /// The AI orb: light blue centre, UTS navy edge.
  static const orbGradient = RadialGradient(
    center: Alignment(-0.3, -0.35),
    colors: [Color(0xFFBFD0FF), primaryBright, primary],
    stops: [0, 0.45, 1],
  );
}

/// Colours that change between light and dark mode.
extension ThemeColors on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  /// Navy text and icons in light mode, light indigo in dark mode.
  Color get brand => colors.primary;

  /// Green for points and sustainability, lighter in dark mode.
  Color get eco => isDark ? AppColors.ecoOnDark : AppColors.eco;

  /// Orange for small warning text: darker in light mode, lighter in dark
  /// mode, so it is easy to read in both.
  Color get warning => isDark ? AppColors.warningOnDark : AppColors.warningText;
}

ThemeData buildAppTheme({
  bool useGoogleFonts = true,
  Brightness brightness = Brightness.light,
}) {
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.primary,
    brightness: brightness,
    primary: dark ? AppColors.primaryOnDark : AppColors.primary,
    onPrimary: dark ? const Color(0xFF10123A) : Colors.white,
    secondary: AppColors.primaryBright,
    secondaryContainer: dark ? const Color(0xFF2E3170) : AppColors.primaryLight,
    onSecondaryContainer: dark ? Colors.white : AppColors.primary,
    tertiary: AppColors.accent,
    onTertiary: AppColors.textOnAccent,
    error: dark ? const Color(0xFFFF6B6B) : AppColors.error,
    surface: dark ? AppColors.surfaceDark : Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: dark
        ? AppColors.backgroundDark
        : AppColors.background,
  );

  final line = dark ? const Color(0xFF34375A) : const Color(0xFFD5D8E5);
  OutlineInputBorder border(Color color, [double width = 1]) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    textTheme: useGoogleFonts
        ? GoogleFonts.poppinsTextTheme(base.textTheme)
        : base.textTheme,
    // Light, airy app bars (soft AI-assistant look) with UTS navy text.
    appBarTheme: AppBarTheme(
      backgroundColor: dark ? AppColors.backgroundDark : AppColors.background,
      foregroundColor: dark ? Colors.white : AppColors.primary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      // The app bars are light (or see-through on a light page): dark
      // status bar icons; light ones in dark mode.
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      titleTextStyle: base.textTheme.titleLarge?.copyWith(
        color: dark ? Colors.white : AppColors.primary,
        fontWeight: FontWeight.w700,
      ),
    ),
    // Tabs under those light app bars: navy text, not white.
    tabBarTheme: TabBarThemeData(
      labelColor: dark ? Colors.white : AppColors.primary,
      unselectedLabelColor: scheme.onSurfaceVariant,
      indicatorColor: dark ? AppColors.primaryOnDark : AppColors.primary,
      labelStyle: base.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w700,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: scheme.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: scheme.secondaryContainer,
      labelTextStyle: WidgetStatePropertyAll(
        base.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: dark ? AppColors.primaryBright : null,
        foregroundColor: dark ? Colors.white : null,
        minimumSize: const Size(48, 52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: dark ? const Color(0xFF1F2240) : Colors.white,
      border: border(line),
      enabledBorder: border(line),
      focusedBorder: border(AppColors.primaryBright, 2),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 2),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    // Frosted-glass cards: almost white, a soft lavender edge.
    cardTheme: CardThemeData(
      color: dark
          ? AppColors.surfaceDark.withValues(alpha: 0.92)
          : Colors.white.withValues(alpha: 0.9),
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: dark
              ? Colors.white.withValues(alpha: 0.08)
              : AppColors.primaryLight.withValues(alpha: 0.9),
        ),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: const StadiumBorder(),
      backgroundColor: dark ? AppColors.surfaceDark : Colors.white,
      side: BorderSide(
        color: dark
            ? Colors.white.withValues(alpha: 0.12)
            : AppColors.primaryLight,
      ),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
  );
}
