import 'package:flutter/material.dart';

/// Design tokens for Pick-N-Go Tokyo (aiAssistant-referenced, no characters).
abstract final class AppTokens {
  static const Color primary = Color(0xFF0F4C5C);
  static const Color secondary = Color(0xFF1D7A72);
  static const Color accent = Color(0xFF1D7A72);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFF4F7F8);
  static const Color loginCanvas = Color(0xFFE4ECE6);
  static const Color text = Color(0xFF14363F);
  static const Color muted = Color(0xFF6B7280);
  static const Color success = Color(0xFF2F6F4E);
  static const Color warning = Color(0xFFB45309);
  static const Color error = Color(0xFF9F1239);
  static const Color ink = Color(0xFF1A1A1A);

  static const Color emailButton = Color(0xFFB8D4F0);
  static const Color phoneButton = Color(0xFFB8E0C8);
  /// Google button fill — slightly cool gray so it reads as active next to tinted buttons.
  static const Color googleButton = Color(0xFFE8F0FE);
  static const Color guestButton = Color(0xFF14363F);
  static const Color langSelected = Color(0xFFF5D76E);
  static const Color selectedRow = Color(0xFFFFF6D8);
  static const Color brandPill = Color(0xFFF5D76E);
  /// Visible outline for date / search / interest fields.
  static const Color inputBorder = Color(0xFFF5D76E);
  static const Color brandMark = Color(0xFF0F4C5C);
  static const Color brandBubble = Color(0xFFEFFDDE);

  /// Visit / Google Maps directions marker (light green).
  static const Color visitMarker = Color(0xFF9CCC65);
  /// Lodging search marker (light orange).
  static const Color lodgingMarker = Color(0xFFFFB74D);

  /// AI Pick-N-Go path soft-3D accents (concept mockups).
  static const Color aiOrange = Color(0xFFFF8A3D);
  static const Color aiTeal = Color(0xFF2EB7A5);
  static const Color aiCream = Color(0xFFFFF6E8);

  static const double radiusSm = 8;
  static const double radiusMd = 12;
  static const double radiusLg = 20;
  static const double radiusXl = 28;
  static const double inkBorder = 2;

  static const double spaceXs = 4;
  static const double spaceSm = 8;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;

  static const double maxContentWidthDesktop = 1100;
  static const double maxContentWidthTablet = 900;
  static const double maxLoginCardWidth = 440;
  static const double hudBarHeight = 56;
  static const double buttonMinHeight = 52;

  /// First-viewport stop density target for route planner.
  static const int firstViewportStopCount = 10;
}
