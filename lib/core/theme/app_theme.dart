import 'package:flutter/material.dart';

/// Crisp financial trading palette and typography helpers.
abstract final class AppTheme {
  static const Color bgPrimary = Color(0xFF0B0F14);
  static const Color bgCard = Color(0xFF131922);
  static const Color bgElevated = Color(0xFF1A2230);
  static const Color borderSubtle = Color(0xFF253042);

  static const Color accentBlue = Color(0xFF3B82F6);
  static const Color gainGreen = Color(0xFF22C55E);
  static const Color lossRed = Color(0xFFEF4444);
  static const Color textPrimary = Color(0xFFF3F6FA);
  static const Color textMuted = Color(0xFF8B99AE);

  /// Enforces fixed-width numerals so live price/P&L updates never jitter.
  static const List<FontFeature> tabularNumbers = [
    FontFeature.tabularFigures(),
  ];

  static ThemeData darkTheme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: bgPrimary,
      colorScheme: const ColorScheme.dark(
        primary: accentBlue,
        secondary: gainGreen,
        error: lossRed,
        surface: bgCard,
        onSurface: textPrimary,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgPrimary,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: borderSubtle, width: 1),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: borderSubtle,
        thickness: 1,
        space: 1,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: bgElevated,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: borderSubtle),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: accentBlue, width: 1.5),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: bgCard,
        indicatorColor: accentBlue.withValues(alpha: 0.18),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final isSelected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            color: isSelected ? textPrimary : textMuted,
          );
        }),
      ),
    );
  }
}

