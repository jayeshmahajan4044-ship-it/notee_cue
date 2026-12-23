import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTypography {
  AppTypography._();

  static TextTheme buildTextTheme(NoteeColors colors) {
    final base = TextTheme(
      displayLarge: TextStyle(
        fontSize: 36,
        height: 1.15,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.8,
        color: colors.primaryText,
      ),
      displayMedium: TextStyle(
        fontSize: 30,
        height: 1.18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.6,
        color: colors.primaryText,
      ),
      headlineLarge: TextStyle(
        fontSize: 26,
        height: 1.22,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
        color: colors.primaryText,
      ),
      headlineMedium: TextStyle(
        fontSize: 22,
        height: 1.25,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: colors.primaryText,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        height: 1.3,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: colors.primaryText,
      ),
      titleMedium: TextStyle(
        fontSize: 16,
        height: 1.35,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.1,
        color: colors.primaryText,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: colors.primaryText,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        height: 1.45,
        fontWeight: FontWeight.w400,
        color: colors.primaryText,
      ),
      bodySmall: TextStyle(
        fontSize: 12,
        height: 1.4,
        fontWeight: FontWeight.w400,
        letterSpacing: 0.1,
        color: colors.secondaryText,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        height: 1.25,
        fontWeight: FontWeight.w600,
        color: colors.primaryText,
      ),
      labelSmall: TextStyle(
        fontSize: 11,
        height: 1.2,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.2,
        color: colors.secondaryText,
      ),
    );

    return GoogleFonts.interTextTheme(base);
  }
}
