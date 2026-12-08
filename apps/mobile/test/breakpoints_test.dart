import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/layout/breakpoints.dart';

void main() {
  test('classifies desktop portrait and landscape', () {
    expect(AppBreakpoints.of(const Size(1200, 800)), AppLayoutKind.desktop);
    expect(AppBreakpoints.of(const Size(390, 844)), AppLayoutKind.mobilePortrait);
    expect(AppBreakpoints.of(const Size(800, 390)), AppLayoutKind.mobileLandscape);
    // Phone landscape under the old 600px gate must still be landscape.
    expect(AppBreakpoints.of(const Size(640, 360)), AppLayoutKind.mobileLandscape);
    expect(AppBreakpoints.of(const Size(568, 320)), AppLayoutKind.mobileLandscape);
    // Narrow square / portrait-ish stays portrait.
    expect(AppBreakpoints.of(const Size(400, 420)), AppLayoutKind.mobilePortrait);
  });
}
