import 'package:flutter/material.dart';

enum AppLayoutKind { mobilePortrait, mobileLandscape, desktop }

/// Viewport classification for responsive HUD (desktop / portrait / landscape).
///
/// Portrait and landscape are **separate layout branches** in screens that call
/// [AppBreakpoints.of] / [ofContext] (e.g. AI itinerary Step 4 uses stacked map
/// + list in portrait, side-by-side in landscape/desktop).
abstract final class AppBreakpoints {
  /// Aligned with aiAssistant desktop shell threshold.
  static const double desktopMinWidth = 1024;

  /// Soft floor so tiny square-ish windows stay portrait; phones in landscape
  /// (often ~640–900 logical px wide) must still classify as landscape.
  static const double landscapeMinWidth = 480;

  static AppLayoutKind of(Size size) {
    if (size.width >= desktopMinWidth) return AppLayoutKind.desktop;
    // Prefer orientation over a high width gate so phone landscape is not
    // misclassified as portrait (previous 600px floor hid landscape UX).
    if (size.width > size.height && size.width >= landscapeMinWidth) {
      return AppLayoutKind.mobileLandscape;
    }
    return AppLayoutKind.mobilePortrait;
  }

  static AppLayoutKind ofContext(BuildContext context) {
    return of(MediaQuery.sizeOf(context));
  }
}
