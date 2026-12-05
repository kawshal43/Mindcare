import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../app/admin_theme.dart';

/// MindCare heart-smile mark and wordmark used across the admin screens.
class MindCareLogo extends StatelessWidget {
  const MindCareLogo({
    super.key,
    this.iconSize = 36,
    this.fontSize = 22,
  });

  final double iconSize;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: Alignment.centerLeft,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          CustomPaint(
            size: Size(iconSize, iconSize),
            painter: _MindCareHeartPainter(),
          ),
          const SizedBox(width: 10),
          RichText(
            text: TextSpan(
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
              children: const [
                TextSpan(
                  text: 'Mind',
                  style: TextStyle(color: AdminTheme.textPrimary),
                ),
                TextSpan(
                  text: 'Care',
                  style: TextStyle(color: AdminTheme.primaryBlue),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MindCareHeartPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final width = size.width;
    final height = size.height;

    final heartPath = Path()
      ..moveTo(width * 0.50, height * 0.88)
      ..cubicTo(
        width * 0.12,
        height * 0.64,
        width * 0.04,
        height * 0.34,
        width * 0.24,
        height * 0.18,
      )
      ..cubicTo(
        width * 0.36,
        height * 0.08,
        width * 0.48,
        height * 0.16,
        width * 0.50,
        height * 0.28,
      )
      ..cubicTo(
        width * 0.52,
        height * 0.16,
        width * 0.64,
        height * 0.08,
        width * 0.76,
        height * 0.18,
      )
      ..cubicTo(
        width * 0.96,
        height * 0.34,
        width * 0.88,
        height * 0.64,
        width * 0.50,
        height * 0.88,
      )
      ..close();

    // Base blue heart.
    final bluePaint = Paint()..color = AdminTheme.primaryBlue;
    canvas.drawPath(heartPath, bluePaint);

    // Clip to heart shape so the soft pink right lobe aligns cleanly.
    canvas.save();
    canvas.clipPath(heartPath);
    final pinkPaint = Paint()..color = AdminTheme.logoPink;
    canvas.drawCircle(
      Offset(width * 0.74, height * 0.32),
      width * 0.28,
      pinkPaint,
    );
    canvas.restore();

    // White smile arc inside the heart.
    final smilePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.085
      ..strokeCap = StrokeCap.round;

    final smileRect = Rect.fromCenter(
      center: Offset(width * 0.50, height * 0.54),
      width: width * 0.36,
      height: height * 0.28,
    );
    canvas.drawArc(
        smileRect, math.pi * 0.15, math.pi * 0.70, false, smilePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
