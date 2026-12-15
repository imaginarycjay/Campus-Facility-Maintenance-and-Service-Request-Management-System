import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/theme.dart';

/// Monochrome 4-segment circular calibration ring mark + crisp `Diortho` wordmark
/// matching `backend/web_portal/static/web_portal/img/diortho-logo.svg`.
class DiorthoLogo extends StatelessWidget {
  final double size;
  final bool showWordmark;
  final Color color;

  const DiorthoLogo({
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
          painter: _DiorthoMarkPainter(color: color),
        ),
        if (showWordmark) ...[
          SizedBox(width: size * 0.34),
          Text(
            'Diortho',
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

class _DiorthoMarkPainter extends CustomPainter {
  final Color color;

  const _DiorthoMarkPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide / 32.0;
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;

    // Exact SVG path translated around center (16, 16):
    // M17.50 9.98 L19.34 2.61 A13.8 13.8 0 0 1 29.39 12.66 L22.02 14.50 A6.2 6.2 0 0 0 17.50 9.98 Z
    final segment = Path()
      ..moveTo(1.50 * s, -6.02 * s)
      ..lineTo(3.34 * s, -13.39 * s)
      ..arcToPoint(
        Offset(13.39 * s, -3.34 * s),
        radius: Radius.circular(13.8 * s),
        clockwise: true,
      )
      ..lineTo(6.02 * s, -1.50 * s)
      ..arcToPoint(
        Offset(1.50 * s, -6.02 * s),
        radius: Radius.circular(6.2 * s),
        clockwise: false,
      )
      ..close();

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    for (var i = 0; i < 4; i++) {
      canvas.drawPath(segment, paint);
      canvas.rotate(math.pi / 2);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DiorthoMarkPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
