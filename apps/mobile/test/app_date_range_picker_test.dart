import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/theme/app_tokens.dart';
import 'package:pickngo_tokyo/widgets/app_date_range_picker.dart';

void main() {
  testWidgets('Save is a light-orange FilledButton pill, not calendar primary', (
    tester,
  ) async {
    final first = DateTime(2026, 12, 1);
    final last = DateTime(2026, 12, 31);
    final initial = DateTimeRange(
      start: DateTime(2026, 12, 8),
      end: DateTime(2026, 12, 10),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            return Scaffold(
              body: TextButton(
                onPressed: () {
                  showAppDateRangePicker(
                    context: context,
                    firstDate: first,
                    lastDate: last,
                    initialDateRange: initial,
                    saveText: 'Save',
                  );
                },
                child: const Text('open'),
              ),
            );
          },
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    final saveFinder = find.widgetWithText(FilledButton, 'Save');
    expect(saveFinder, findsOneWidget);

    final button = tester.widget<FilledButton>(saveFinder);
    final bg = button.style?.backgroundColor?.resolve(const {});
    expect(bg, AppTokens.lodgingMarker);

    // Calendar endpoints use brand teal, not the Save orange.
    expect(AppTokens.lodgingMarker, isNot(AppTokens.primary));
  });
}
