import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Material date-range picker with a light-orange pill **Save** confirm button.
Future<DateTimeRange?> showAppDateRangePicker({
  required BuildContext context,
  required DateTime firstDate,
  required DateTime lastDate,
  DateTimeRange? initialDateRange,
  String? helpText,
  String? cancelText,
  String? confirmText,
  Locale? locale,
}) {
  final base = Theme.of(context);
  return showDateRangePicker(
    context: context,
    firstDate: firstDate,
    lastDate: lastDate,
    initialDateRange: initialDateRange,
    helpText: helpText,
    cancelText: cancelText,
    confirmText: confirmText,
    locale: locale,
    builder: (context, child) {
      return Theme(
        data: base.copyWith(
          colorScheme: base.colorScheme.copyWith(
            primary: AppTokens.lodgingMarker,
            onPrimary: AppTokens.ink,
          ),
          datePickerTheme: base.datePickerTheme.copyWith(
            rangeSelectionBackgroundColor: AppTokens.lodgingMarker.withValues(
              alpha: 0.28,
            ),
            confirmButtonStyle: ButtonStyle(
              backgroundColor: WidgetStateProperty.all(AppTokens.lodgingMarker),
              foregroundColor: WidgetStateProperty.all(AppTokens.ink),
              padding: WidgetStateProperty.all(
                const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              ),
              shape: WidgetStateProperty.all(
                const StadiumBorder(
                  side: BorderSide(color: AppTokens.ink, width: 1.2),
                ),
              ),
              textStyle: WidgetStateProperty.all(
                const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
            ),
          ),
        ),
        child: child ?? const SizedBox.shrink(),
      );
    },
  );
}
