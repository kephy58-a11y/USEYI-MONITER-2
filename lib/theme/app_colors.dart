import 'package:flutter/material.dart';

/// Brand colours for USYEI Monitor.
///
/// Colours that appear on cards and screens (blue, orange, green, red and
/// their soft backgrounds) switch automatically to brighter, higher-contrast
/// values when the dark theme is on, so text and icons stay clear.
/// [isDark] is set by the app whenever the theme changes.
class AppColors {
  AppColors._();

  static bool isDark = false;

  // Fixed brand colours (used for fills with white content on top).
  static const Color blueOnLight = Color(0xFF1268B3);
  static const Color blueOnDark = Color(0xFF3F93E6);
  static const Color upshiftBlueDark = Color(0xFF073B69);
  static const Color upshiftOrange = Color(0xFFF58220);
  static const Color background = Color(0xFFF6F8FC);
  static const Color surface = Colors.white;
  static const Color text = Color(0xFF172033);

  // Theme-aware colours.
  static Color get upshiftBlue => isDark ? blueOnDark : blueOnLight;
  static Color get upshiftBlueSoft => isDark ? const Color(0xFF1F3A5C) : const Color(0xFFEAF3FF);
  static Color get upshiftOrangeDark => isDark ? const Color(0xFFF59A4A) : const Color(0xFFD86A0E);
  static Color get orangeSoft => isDark ? const Color(0xFF402D1B) : const Color(0xFFFFF0E5);
  static Color get muted => isDark ? const Color(0xFFB6C2D2) : const Color(0xFF667085);
  static Color get border => isDark ? const Color(0xFF2B3B52) : const Color(0xFFE2E7F0);
  static Color get present => isDark ? const Color(0xFF3DD68C) : const Color(0xFF16A05D);
  static Color get presentSoft => isDark ? const Color(0xFF173A2C) : const Color(0xFFE8F8EF);
  static Color get absent => isDark ? const Color(0xFFFF7A72) : const Color(0xFFE0473F);
  static Color get absentSoft => isDark ? const Color(0xFF402326) : const Color(0xFFFFECEB);
  static Color get late => isDark ? const Color(0xFFFFB946) : const Color(0xFFE99B18);
  static Color get lateSoft => isDark ? const Color(0xFF3A2F14) : const Color(0xFFFFF5DE);
}
