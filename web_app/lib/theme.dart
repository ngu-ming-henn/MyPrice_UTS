import 'package:flutter/material.dart';
import 'package:smartshop/core/theme.dart';

/// The app's theme, with buttons and tooltips sized for a mouse on a laptop
/// or a finger on a tablet rather than a phone (still 48 px targets).
ThemeData buildAdminTheme({
  Brightness brightness = Brightness.light,
  bool useGoogleFonts = true,
}) {
  final base = buildAppTheme(
    brightness: brightness,
    useGoogleFonts: useGoogleFonts,
  );
  final dark = brightness == Brightness.dark;
  return base.copyWith(
    filledButtonTheme: FilledButtonThemeData(
      style: base.filledButtonTheme.style?.copyWith(
        minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
        // From the text theme, so it keeps the app's font (Poppins).
        textStyle: WidgetStatePropertyAll(
          base.textTheme.labelLarge?.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      waitDuration: const Duration(milliseconds: 400),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFFE6E7F5) : const Color(0xFF263238),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: TextStyle(
        color: dark ? const Color(0xFF10123A) : Colors.white,
        fontSize: 12,
      ),
    ),
    dividerTheme: DividerThemeData(
      color: dark
          ? Colors.white.withValues(alpha: 0.08)
          : AppColors.primaryLight,
    ),
  );
}
