import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Mint canvas with subtle geometric dots/triangles — no characters.
class LoginCanvas extends StatelessWidget {
  const LoginCanvas({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppTokens.loginCanvas,
      child: CustomPaint(
        painter: _GeometryPatternPainter(),
        child: child,
      ),
    );
  }
}

class _GeometryPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppTokens.primary.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    const step = 48.0;
    for (var y = 0.0; y < size.height + step; y += step) {
      for (var x = 0.0; x < size.width + step; x += step) {
        final parity = ((x / step).floor() + (y / step).floor()) % 2 == 0;
        if (parity) {
          canvas.drawCircle(Offset(x + 8, y + 8), 2.2, paint);
        } else {
          final path = Path()
            ..moveTo(x + 8, y)
            ..lineTo(x + 16, y + 14)
            ..lineTo(x, y + 14)
            ..close();
          canvas.drawPath(path, paint);
        }
      }
    }

    // Soft corner arcs for atmosphere (still non-figurative).
    final arc = Paint()
      ..color = AppTokens.secondary.withValues(alpha: 0.08)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 18;
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width * 0.08, size.height * 0.05), radius: 90),
      math.pi * 0.1,
      math.pi * 0.9,
      false,
      arc,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width * 0.95, size.height * 0.92), radius: 110),
      -math.pi * 0.2,
      math.pi,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
