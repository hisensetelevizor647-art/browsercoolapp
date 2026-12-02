import 'dart:math' as math;
import 'package:flutter/material.dart';

enum AppIconType {
  voiceOrb,
  micWave,
  keyboard,
  historyPanel,
  newChat,
  settings,
  send,
  speaker,
  stop,
  modelSpark,
}

class AppIcon extends StatelessWidget {
  const AppIcon(
    this.type, {
    super.key,
    this.size = 20,
    this.color,
    this.secondaryColor,
  });

  final AppIconType type;
  final double size;
  final Color? color;
  final Color? secondaryColor;

  @override
  Widget build(BuildContext context) {
    final primary = color ?? Theme.of(context).colorScheme.onSurface;
    final secondary =
        secondaryColor ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _AppIconPainter(
          type: type,
          color: primary,
          secondary: secondary,
        ),
      ),
    );
  }
}

class _AppIconPainter extends CustomPainter {
  const _AppIconPainter({
    required this.type,
    required this.color,
    required this.secondary,
  });

  final AppIconType type;
  final Color color;
  final Color secondary;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height);
    final cx = size.width / 2;
    final cy = size.height / 2;
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.5, s * 0.095)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (type) {
      case AppIconType.voiceOrb:
        // Outer tilted orbital ring
        canvas.save();
        canvas.translate(cx, cy);
        canvas.rotate(-0.45);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: s * 0.88, height: s * 0.44),
          stroke..color = color.withValues(alpha: 0.9),
        );
        canvas.rotate(0.95);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: s * 0.84, height: s * 0.42),
          stroke..color = secondary.withValues(alpha: 0.9),
        );
        canvas.restore();
        // Glowing center core
        canvas.drawCircle(Offset(cx, cy), s * 0.16, fill);
        break;

      case AppIconType.micWave:
        // Sculpted mic capsule
        final capRect = RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(cx, cy - s * 0.09),
            width: s * 0.30,
            height: s * 0.44,
          ),
          Radius.circular(s * 0.15),
        );
        canvas.drawRRect(capRect, stroke);
        // Cradle arc
        canvas.drawArc(
          Rect.fromCenter(
            center: Offset(cx, cy - s * 0.03),
            width: s * 0.56,
            height: s * 0.52,
          ),
          0.15,
          math.pi - 0.30,
          false,
          stroke,
        );
        // Stem + base
        canvas.drawLine(
          Offset(cx, cy + s * 0.23),
          Offset(cx, cy + s * 0.37),
          stroke,
        );
        canvas.drawLine(
          Offset(cx - s * 0.15, cy + s * 0.37),
          Offset(cx + s * 0.15, cy + s * 0.37),
          stroke,
        );
        // Acoustic side ticks
        final wavePaint = Paint()
          ..color = color.withValues(alpha: 0.72)
          ..style = PaintingStyle.stroke
          ..strokeWidth = math.max(1.3, s * 0.08)
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(cx - s * 0.39, cy - s * 0.14),
          Offset(cx - s * 0.39, cy - s * 0.02),
          wavePaint,
        );
        canvas.drawLine(
          Offset(cx + s * 0.39, cy - s * 0.14),
          Offset(cx + s * 0.39, cy - s * 0.02),
          wavePaint,
        );
        break;

      case AppIconType.keyboard:
        final outer = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.84, height: s * 0.62),
          Radius.circular(s * 0.14),
        );
        canvas.drawRRect(outer, stroke);
        final dotR = s * 0.055;
        for (final dx in [-0.22, 0.0, 0.22]) {
          canvas.drawCircle(Offset(cx + s * dx, cy - s * 0.11), dotR, fill);
        }
        canvas.drawLine(
          Offset(cx - s * 0.20, cy + s * 0.12),
          Offset(cx + s * 0.20, cy + s * 0.12),
          stroke,
        );
        break;

      case AppIconType.historyPanel:
        // Right sidebar panel glyph
        final panel = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.80, height: s * 0.72),
          Radius.circular(s * 0.14),
        );
        canvas.drawRRect(panel, stroke);
        canvas.drawLine(
          Offset(cx + s * 0.10, cy - s * 0.34),
          Offset(cx + s * 0.10, cy + s * 0.34),
          stroke,
        );
        canvas.drawLine(
          Offset(cx - s * 0.24, cy - s * 0.11),
          Offset(cx - s * 0.04, cy - s * 0.11),
          stroke,
        );
        canvas.drawLine(
          Offset(cx - s * 0.24, cy + s * 0.10),
          Offset(cx - s * 0.04, cy + s * 0.10),
          stroke,
        );
        break;

      case AppIconType.newChat:
        final r = s * 0.28;
        canvas.drawLine(Offset(cx - r, cy), Offset(cx + r, cy), stroke);
        canvas.drawLine(Offset(cx, cy - r), Offset(cx, cy + r), stroke);
        break;

      case AppIconType.settings:
        // Dual minimal sliders
        canvas.drawLine(
          Offset(cx - s * 0.36, cy - s * 0.18),
          Offset(cx + s * 0.36, cy - s * 0.18),
          stroke,
        );
        canvas.drawCircle(Offset(cx - s * 0.12, cy - s * 0.18), s * 0.10, fill);
        canvas.drawLine(
          Offset(cx - s * 0.36, cy + s * 0.18),
          Offset(cx + s * 0.36, cy + s * 0.18),
          stroke,
        );
        canvas.drawCircle(Offset(cx + s * 0.14, cy + s * 0.18), s * 0.10, fill);
        break;

      case AppIconType.send:
        final path = Path()
          ..moveTo(cx - s * 0.30, cy - s * 0.05)
          ..lineTo(cx + s * 0.34, cy - s * 0.30)
          ..lineTo(cx + s * 0.08, cy + s * 0.34)
          ..lineTo(cx - s * 0.03, cy + s * 0.05)
          ..close();
        canvas.drawPath(path, fill);
        break;

      case AppIconType.speaker:
        final body = Path()
          ..moveTo(cx - s * 0.32, cy - s * 0.12)
          ..lineTo(cx - s * 0.14, cy - s * 0.12)
          ..lineTo(cx + s * 0.06, cy - s * 0.28)
          ..lineTo(cx + s * 0.06, cy + s * 0.28)
          ..lineTo(cx - s * 0.14, cy + s * 0.12)
          ..lineTo(cx - s * 0.32, cy + s * 0.12)
          ..close();
        canvas.drawPath(body, fill);
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx + s * 0.06, cy), width: s * 0.38, height: s * 0.44),
          -0.75,
          1.5,
          false,
          stroke,
        );
        canvas.drawArc(
          Rect.fromCenter(center: Offset(cx + s * 0.06, cy), width: s * 0.62, height: s * 0.72),
          -0.75,
          1.5,
          false,
          stroke,
        );
        break;

      case AppIconType.stop:
        final box = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(cx, cy), width: s * 0.56, height: s * 0.56),
          Radius.circular(s * 0.14),
        );
        canvas.drawRRect(box, fill);
        break;

      case AppIconType.modelSpark:
        final path = Path()
          ..moveTo(cx, cy - s * 0.40)
          ..quadraticBezierTo(cx, cy, cx + s * 0.40, cy)
          ..quadraticBezierTo(cx, cy, cx, cy + s * 0.40)
          ..quadraticBezierTo(cx, cy, cx - s * 0.40, cy)
          ..quadraticBezierTo(cx, cy, cx, cy - s * 0.40)
          ..close();
        canvas.drawPath(path, fill);
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _AppIconPainter oldDelegate) {
    return oldDelegate.type != type ||
        oldDelegate.color != color ||
        oldDelegate.secondary != secondary;
  }
}
