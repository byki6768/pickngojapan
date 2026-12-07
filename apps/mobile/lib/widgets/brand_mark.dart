import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Abstract brand mark: teal square + route/pin glyph. No characters/mascots.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 36,
    this.showWordmark = true,
    this.compact = false,
  });

  final double size;
  final bool showWordmark;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final mark = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTokens.brandMark,
        borderRadius: BorderRadius.circular(size * 0.22),
        border: Border.all(color: AppTokens.ink, width: 1.5),
      ),
      child: CustomPaint(painter: _RoutePinPainter()),
    );

    if (!showWordmark) return mark;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 10 : 14,
        vertical: compact ? 6 : 8,
      ),
      decoration: BoxDecoration(
        color: AppTokens.brandPill,
        borderRadius: BorderRadius.circular(AppTokens.radiusXl),
        border: Border.all(color: AppTokens.ink, width: AppTokens.inkBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          mark,
          SizedBox(width: compact ? 8 : 10),
          Text(
            'Pick-N-Go Tokyo',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppTokens.ink,
                  fontSize: compact ? 14 : 16,
                ),
          ),
        ],
      ),
    );
  }
}

class _RoutePinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pale = Paint()..color = AppTokens.brandBubble;
    final ink = Paint()
      ..color = AppTokens.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final pin = Path()
      ..moveTo(size.width * 0.5, size.height * 0.18)
      ..cubicTo(
        size.width * 0.72,
        size.height * 0.18,
        size.width * 0.78,
        size.height * 0.42,
        size.width * 0.5,
        size.height * 0.72,
      )
      ..cubicTo(
        size.width * 0.22,
        size.height * 0.42,
        size.width * 0.28,
        size.height * 0.18,
        size.width * 0.5,
        size.height * 0.18,
      );
    canvas.drawPath(pin, pale);
    canvas.drawPath(pin, ink);

    canvas.drawCircle(
      Offset(size.width * 0.5, size.height * 0.38),
      size.width * 0.09,
      ink,
    );

    final route = Path()
      ..moveTo(size.width * 0.22, size.height * 0.78)
      ..quadraticBezierTo(
        size.width * 0.4,
        size.height * 0.62,
        size.width * 0.55,
        size.height * 0.74,
      )
      ..quadraticBezierTo(
        size.width * 0.7,
        size.height * 0.86,
        size.width * 0.82,
        size.height * 0.7,
      );
    canvas.drawPath(route, ink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
