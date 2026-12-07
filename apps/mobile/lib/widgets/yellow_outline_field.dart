import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Shared yellow outline so date / search / interest fields stay visible.
abstract final class YellowOutlineField {
  static const Color borderColor = AppTokens.inputBorder;
  static const double borderWidth = 2.5;

  static OutlineInputBorder outline({double width = borderWidth}) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppTokens.radiusMd),
      borderSide: BorderSide(color: borderColor, width: width),
    );
  }

  static InputDecoration decoration({
    required String labelText,
    bool enabled = true,
  }) {
    return InputDecoration(
      labelText: labelText,
      filled: true,
      fillColor: Colors.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: outline(),
      enabledBorder: outline(),
      focusedBorder: outline(width: 3),
      disabledBorder: outline().copyWith(
        borderSide: BorderSide(
          color: borderColor.withValues(alpha: enabled ? 1 : 0.55),
          width: borderWidth,
        ),
      ),
    );
  }

  static ButtonStyle dateButtonStyle() {
    return ButtonStyle(
      backgroundColor: WidgetStateProperty.all(Colors.white),
      foregroundColor: WidgetStateProperty.all(AppTokens.text),
      minimumSize: WidgetStateProperty.all(const Size(48, 48)),
      padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      ),
      side: WidgetStateProperty.all(
        const BorderSide(color: borderColor, width: borderWidth),
      ),
      shape: WidgetStateProperty.all(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        ),
      ),
      alignment: Alignment.centerLeft,
    );
  }

  /// Guaranteed yellow frame (does not rely on Material button side quirks).
  static Widget framed({required Widget child}) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      child: child,
    );
  }
}
