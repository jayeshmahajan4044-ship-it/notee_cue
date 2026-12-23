import 'package:flutter/material.dart';

@immutable
class NoteeColors extends ThemeExtension<NoteeColors> {
  const NoteeColors({
    required this.background,
    required this.primarySurface,
    required this.secondarySurface,
    required this.elevatedSurface,
    required this.primaryText,
    required this.secondaryText,
    required this.border,
    required this.primaryAccent,
    required this.onPrimaryAccent,
    required this.secondaryAccent,
    required this.softLavender,
    required this.onSoftLavender,
    required this.success,
    required this.warning,
    required this.error,
    required this.ctaBackground,
    required this.ctaForeground,
    required this.isDark,
  });

  final Color background;
  final Color primarySurface;
  final Color secondarySurface;
  final Color elevatedSurface;
  final Color primaryText;
  final Color secondaryText;
  final Color border;
  final Color primaryAccent;
  final Color onPrimaryAccent;
  final Color secondaryAccent;
  final Color softLavender;
  final Color onSoftLavender;
  final Color success;
  final Color warning;
  final Color error;
  final Color ctaBackground;
  final Color ctaForeground;
  final bool isDark;

  static const NoteeColors light = NoteeColors(
    background: Color(0xFFF7F8FC),
    primarySurface: Color(0xFFFFFFFF),
    secondarySurface: Color(0xFFF0F1F8),
    elevatedSurface: Color(0xFFFFFFFF),
    primaryText: Color(0xFF17181D),
    secondaryText: Color(0xFF858793),
    border: Color(0xFFE9EAF0),
    primaryAccent: Color(0xFFC9FA55),
    onPrimaryAccent: Color(0xFF17181D),
    secondaryAccent: Color(0xFF4968ED),
    softLavender: Color(0xFFEEF0FF),
    onSoftLavender: Color(0xFF17181D),
    success: Color(0xFF269D70),
    warning: Color(0xFFE6A43B),
    error: Color(0xFFDC5555),
    ctaBackground: Color(0xFF17181D),
    ctaForeground: Color(0xFFFFFFFF),
    isDark: false,
  );

  static const NoteeColors dark = NoteeColors(
    background: Color(0xFF111214),
    primarySurface: Color(0xFF1B1D20),
    secondarySurface: Color(0xFF25272B),
    elevatedSurface: Color(0xFF2B2D31),
    primaryText: Color(0xFFF4F4F5),
    secondaryText: Color(0xFF96989F),
    border: Color(0xFF303237),
    primaryAccent: Color(0xFFD2FF65),
    onPrimaryAccent: Color(0xFF111214),
    secondaryAccent: Color(0xFF6685FF),
    softLavender: Color(0xFFD9DDFF),
    onSoftLavender: Color(0xFF111214),
    success: Color(0xFF48BD8B),
    warning: Color(0xFFF2BC62),
    error: Color(0xFFF07878),
    ctaBackground: Color(0xFFD2FF65),
    ctaForeground: Color(0xFF111214),
    isDark: true,
  );

  @override
  NoteeColors copyWith({
    Color? background,
    Color? primarySurface,
    Color? secondarySurface,
    Color? elevatedSurface,
    Color? primaryText,
    Color? secondaryText,
    Color? border,
    Color? primaryAccent,
    Color? onPrimaryAccent,
    Color? secondaryAccent,
    Color? softLavender,
    Color? onSoftLavender,
    Color? success,
    Color? warning,
    Color? error,
    Color? ctaBackground,
    Color? ctaForeground,
    bool? isDark,
  }) {
    return NoteeColors(
      background: background ?? this.background,
      primarySurface: primarySurface ?? this.primarySurface,
      secondarySurface: secondarySurface ?? this.secondarySurface,
      elevatedSurface: elevatedSurface ?? this.elevatedSurface,
      primaryText: primaryText ?? this.primaryText,
      secondaryText: secondaryText ?? this.secondaryText,
      border: border ?? this.border,
      primaryAccent: primaryAccent ?? this.primaryAccent,
      onPrimaryAccent: onPrimaryAccent ?? this.onPrimaryAccent,
      secondaryAccent: secondaryAccent ?? this.secondaryAccent,
      softLavender: softLavender ?? this.softLavender,
      onSoftLavender: onSoftLavender ?? this.onSoftLavender,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      error: error ?? this.error,
      ctaBackground: ctaBackground ?? this.ctaBackground,
      ctaForeground: ctaForeground ?? this.ctaForeground,
      isDark: isDark ?? this.isDark,
    );
  }

  @override
  NoteeColors lerp(ThemeExtension<NoteeColors>? other, double t) {
    if (other is! NoteeColors) return this;
    return NoteeColors(
      background: Color.lerp(background, other.background, t)!,
      primarySurface: Color.lerp(primarySurface, other.primarySurface, t)!,
      secondarySurface: Color.lerp(secondarySurface, other.secondarySurface, t)!,
      elevatedSurface: Color.lerp(elevatedSurface, other.elevatedSurface, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      secondaryText: Color.lerp(secondaryText, other.secondaryText, t)!,
      border: Color.lerp(border, other.border, t)!,
      primaryAccent: Color.lerp(primaryAccent, other.primaryAccent, t)!,
      onPrimaryAccent: Color.lerp(onPrimaryAccent, other.onPrimaryAccent, t)!,
      secondaryAccent: Color.lerp(secondaryAccent, other.secondaryAccent, t)!,
      softLavender: Color.lerp(softLavender, other.softLavender, t)!,
      onSoftLavender: Color.lerp(onSoftLavender, other.onSoftLavender, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      error: Color.lerp(error, other.error, t)!,
      ctaBackground: Color.lerp(ctaBackground, other.ctaBackground, t)!,
      ctaForeground: Color.lerp(ctaForeground, other.ctaForeground, t)!,
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension NoteeThemeContext on BuildContext {
  NoteeColors get noteeColors =>
      Theme.of(this).extension<NoteeColors>() ?? NoteeColors.light;

  TextTheme get textTheme => Theme.of(this).textTheme;
}
