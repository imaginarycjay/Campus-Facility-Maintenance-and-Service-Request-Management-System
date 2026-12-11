import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Vector brand mark + tight-tracked `campusfix` wordmark matching the Web SVG emblem.
class CampusFixLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final Color color;

  const CampusFixLogo({
    super.key,
    this.size = 28,
    this.showWordmark = true,
    this.color = AppTheme.inkPrimary,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        CustomPaint(
          size: Size.square(size),
          painter: _CampusFixMarkPainter(color: color),
        ),
        if (showWordmark) ...[
          SizedBox(width: size * 0.34),
          Text(
            'campusfix',
            style: TextStyle(
              fontSize: size * 0.74,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.65,
              height: 1.0,
              color: color,
            ),
          ),
        ],
      ],
    );
  }
}

class _CampusFixMarkPainter extends CustomPainter {
  final Color color;

  const _CampusFixMarkPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 32.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    final blade = Path()
      ..moveTo(-1.1 * s, -5.49 * s)
      ..lineTo(-2.72 * s, -13.73 * s)
      ..arcToPoint(
        Offset(2.72 * s, -13.73 * s),
        radius: Radius.circular(14.0 * s),
        clockwise: true,
      )
      ..lineTo(1.1 * s, -5.49 * s)
      ..arcToPoint(
        Offset(-1.1 * s, -5.49 * s),
        radius: Radius.circular(5.6 * s),
        clockwise: false,
      )
      ..close();

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    for (var i = 0; i < 8; i++) {
      canvas.drawPath(blade, paint);
      canvas.rotate(math.pi / 4);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _CampusFixMarkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
