import 'package:flutter/material.dart';

enum AppLayoutKind { mobilePortrait, mobileLandscape, desktop }

/// Viewport classification for responsive HUD (desktop / portrait / landscape).
abstract final class AppBreakpoints {
  /// Aligned with aiAssistant desktop shell threshold.
  static const double desktopMinWidth = 1024;
  static const double landscapeMinWidth = 600;

  static AppLayoutKind of(Size size) {
    if (size.width >= desktopMinWidth) return AppLayoutKind.desktop;
    if (size.width >= landscapeMinWidth && size.width > size.height) {
      return AppLayoutKind.mobileLandscape;
    }
    return AppLayoutKind.mobilePortrait;
  }

  static AppLayoutKind ofContext(BuildContext context) {
    return of(MediaQuery.sizeOf(context));
  }
}
