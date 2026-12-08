import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pickngo_tokyo/layout/breakpoints.dart';

void main() {
  test('classifies desktop portrait and landscape', () {
    expect(AppBreakpoints.of(const Size(1200, 800)), AppLayoutKind.desktop);
    expect(AppBreakpoints.of(const Size(390, 844)), AppLayoutKind.mobilePortrait);
    expect(AppBreakpoints.of(const Size(800, 390)), AppLayoutKind.mobileLandscape);
    expect(AppBreakpoints.of(const Size(640, 360)), AppLayoutKind.mobileLandscape);
    expect(AppBreakpoints.of(const Size(568, 320)), AppLayoutKind.mobileLandscape);
    expect(AppBreakpoints.of(const Size(400, 420)), AppLayoutKind.mobilePortrait);
  });
}
