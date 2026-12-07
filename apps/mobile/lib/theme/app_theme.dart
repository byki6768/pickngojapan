import 'package:flutter/material.dart';

import '../widgets/yellow_outline_field.dart';
import 'app_tokens.dart';

/// Teal HUD theme. CJK via system font fallbacks (no runtime Google Fonts fetch).
class AppTheme {
  static const _fontFallbacks = <String>[
    'Noto Sans JP',
    'Yu Gothic UI',
    'Yu Gothic',
    'Meiryo',
    'Malgun Gothic',
    'Apple SD Gothic Neo',
    'Noto Sans KR',
    'Segoe UI',
    'sans-serif',
  ];

  static ThemeData light({String localeCode = 'ja'}) {
    final seed = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppTokens.primary,
        primary: AppTokens.primary,
        secondary: AppTokens.secondary,
        surface: AppTokens.surface,
        error: AppTokens.error,
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: AppTokens.background,
    );

    final textTheme = seed.textTheme.apply(
      bodyColor: AppTokens.text,
      displayColor: AppTokens.text,
      fontFamilyFallback: _fontFallbacks,
    );

    return seed.copyWith(
      textTheme: textTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: AppTokens.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: AppTokens.hudBarHeight,
        titleTextStyle: textTheme.titleMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontFamilyFallback: _fontFallbacks,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppTokens.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(48, AppTokens.buttonMinHeight),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppTokens.radiusMd),
            side: const BorderSide(color: AppTokens.ink, width: AppTokens.inkBorder),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: YellowOutlineField.dateButtonStyle().copyWith(
          foregroundColor: WidgetStateProperty.all(AppTokens.primary),
          minimumSize: WidgetStateProperty.all(
            const Size(48, AppTokens.buttonMinHeight),
          ),
        ),
      ),
      chipTheme: ChipThemeData(
        selectedColor: AppTokens.langSelected.withValues(alpha: 0.85),
        checkmarkColor: AppTokens.ink,
        backgroundColor: Colors.white,
        side: const BorderSide(color: AppTokens.ink, width: 1.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusSm),
        ),
        labelStyle: textTheme.labelLarge,
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: YellowOutlineField.outline(),
        enabledBorder: YellowOutlineField.outline(),
        focusedBorder: YellowOutlineField.outline(width: 3),
        disabledBorder: YellowOutlineField.outline().copyWith(
          borderSide: BorderSide(
            color: YellowOutlineField.borderColor.withValues(alpha: 0.55),
            width: YellowOutlineField.borderWidth,
          ),
        ),
        filled: true,
        fillColor: Colors.white,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      cardTheme: CardThemeData(
        color: AppTokens.surface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusLg),
          side: const BorderSide(color: AppTokens.ink, width: AppTokens.inkBorder),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? AppTokens.primary : Colors.white,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppTokens.secondary.withValues(alpha: 0.45)
              : AppTokens.muted.withValues(alpha: 0.3),
        ),
      ),
    );
  }
}
