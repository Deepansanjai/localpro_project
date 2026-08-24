import 'package:flutter/material.dart';

class LocalProLogo extends StatelessWidget {
  final double size;
  final Color color;
  final bool showText;
  final double fontSize;

  const LocalProLogo({
    super.key,
    this.size = 40,
    this.color = const Color(0xFF1A237E), // Deep Royal Navy
    this.showText = true,
    this.fontSize = 24,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _LocalProMascotPainter(color: color),
          ),
        ),
        if (showText) ...[
          const SizedBox(width: 10),
          Text(
            'LocalPro',
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w800,
              color: color,
              letterSpacing: -0.5,
              fontFamily: 'Roboto',
            ),
          ),
        ],
      ],
    );
  }
}

class _LocalProMascotPainter extends CustomPainter {
  final Color color;

  _LocalProMascotPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.fill
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final width = size.width;
    final height = size.height;
    final center = Offset(width / 2, height / 2);

    // 1. Draw Crossed Wrenches in background
    final wrenchPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width * 0.14
      ..strokeCap = StrokeCap.round;

    // Wrench 1 (Top-Left to Bottom-Right)
    canvas.drawLine(
      Offset(width * 0.15, height * 0.15),
      Offset(width * 0.85, height * 0.85),
      wrenchPaint,
    );

    // Wrench 2 (Top-Right to Bottom-Left)
    canvas.drawLine(
      Offset(width * 0.85, height * 0.15),
      Offset(width * 0.15, height * 0.85),
      wrenchPaint,
    );

    // Wrench heads (open jaws)
    _drawWrenchHead(canvas, Offset(width * 0.15, height * 0.15), -0.785, width * 0.16, paint);
    _drawWrenchHead(canvas, Offset(width * 0.85, height * 0.15), 0.785, width * 0.16, paint);
    _drawWrenchHead(canvas, Offset(width * 0.15, height * 0.85), 0.785, width * 0.16, paint);
    _drawWrenchHead(canvas, Offset(width * 0.85, height * 0.85), -0.785, width * 0.16, paint);

    // 2. Draw Location Pin (Foreground)
    final pinPath = Path();
    final radius = width * 0.32;
    final pinCenter = Offset(center.dx, height * 0.4);

    // Circle top of pin
    pinPath.addArc(
      Rect.fromCircle(center: pinCenter, radius: radius),
      -3.14159 * 0.8,
      3.14159 * 1.6,
    );

    // Pointy tip at bottom of pin
    pinPath.lineTo(center.dx, height * 0.92);
    pinPath.close();

    // Fill Pin with solid background color
    canvas.drawPath(pinPath, paint);

    // 3. Draw Eyes and Smile inside Pin (White face features)
    final facePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    // Left Eye
    canvas.drawCircle(Offset(center.dx - radius * 0.4, pinCenter.dy - radius * 0.1), radius * 0.28, facePaint);
    // Right Eye
    canvas.drawCircle(Offset(center.dx + radius * 0.4, pinCenter.dy - radius * 0.1), radius * 0.28, facePaint);

    // Pupils (Navy)
    final pupilPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(Offset(center.dx - radius * 0.36, pinCenter.dy - radius * 0.1), radius * 0.15, pupilPaint);
    canvas.drawCircle(Offset(center.dx + radius * 0.44, pinCenter.dy - radius * 0.1), radius * 0.15, pupilPaint);

    // Pupil Highlights (White)
    canvas.drawCircle(Offset(center.dx - radius * 0.32, pinCenter.dy - radius * 0.16), radius * 0.05, facePaint);
    canvas.drawCircle(Offset(center.dx + radius * 0.48, pinCenter.dy - radius * 0.16), radius * 0.05, facePaint);

    // Smile (Navy arc)
    final smilePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = radius * 0.14
      ..strokeCap = StrokeCap.round;

    final smileRect = Rect.fromCircle(center: Offset(center.dx, pinCenter.dy + radius * 0.25), radius: radius * 0.35);
    canvas.drawArc(smileRect, 0.2, 2.74, false, smilePaint);
  }

  void _drawWrenchHead(Canvas canvas, Offset pos, double angle, double size, Paint paint) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.rotate(angle);
    canvas.drawCircle(Offset.zero, size, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
