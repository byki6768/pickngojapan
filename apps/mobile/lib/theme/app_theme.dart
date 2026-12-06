import 'package:flutter/material.dart';

/// Compact Tokyo-night inspired theme for the Flutter MVP.
class AppTheme {
  static const Color _ink = Color(0xFF1B2A41);
  static const Color _accent = Color(0xFFC45C26);
  static const Color _surface = Color(0xFFF7F4EF);

  static ThemeData light() {
    final base = ColorScheme.fromSeed(
      seedColor: _ink,
      primary: _ink,
      secondary: _accent,
      surface: _surface,
      brightness: Brightness.light,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: base,
      scaffoldBackgroundColor: _surface,
      appBarTheme: const AppBarTheme(
        backgroundColor: _ink,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: _accent,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      chipTheme: ChipThemeData(
        selectedColor: _accent.withValues(alpha: 0.18),
        checkmarkColor: _accent,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        filled: true,
        fillColor: Colors.white,
      ),
    );
  }
}
