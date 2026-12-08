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

  static AppLayoutKind of(Size size) {
    if (size.width >= desktopMinWidth) return AppLayoutKind.desktop;
    // Any wider-than-tall viewport under desktop is phone/tablet landscape.
    if (size.width > size.height) {
      return AppLayoutKind.mobileLandscape;
    }
    return AppLayoutKind.mobilePortrait;
  }

  static AppLayoutKind ofContext(BuildContext context) {
    return of(MediaQuery.sizeOf(context));
  }
}
