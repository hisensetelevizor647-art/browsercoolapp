import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../theme/watch_theme.dart';

enum VoiceOrbState {
  idle,
  connecting,
  listening,
  thinking,
  speaking,
  muted,
  error,
}

class VoiceOrb extends StatefulWidget {
  const VoiceOrb({
    super.key,
    required this.state,
    this.level = 0.0,
    this.size = 150,
    this.onTap,
  });

  final VoiceOrbState state;
  final double level;
  final double size;
  final VoidCallback? onTap;

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _smoothedLevel = 0.0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetLevel = widget.level.clamp(0.0, 1.0);

    return GestureDetector(
      onTap: widget.onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            _smoothedLevel += (targetLevel - _smoothedLevel) * 0.24;
            return CustomPaint(
              painter: _VoiceOrbPainter(
                phase: _controller.value * 2 * math.pi,
                level: _smoothedLevel,
                state: widget.state,
              ),
            );
          },
        ),
      ),
    );
  }
}

class _VoiceOrbPainter extends CustomPainter {
  const _VoiceOrbPainter({
    required this.phase,
    required this.level,
    required this.state,
  });

  final double phase;
  final double level;
  final VoiceOrbState state;

  (Color primary, Color secondary, Color highlight) _palette() {
    return switch (state) {
      VoiceOrbState.listening => (
          WatchTheme.cyanPrimary,
          const Color(0xFF0EA5E9),
          const Color(0xFFA5F3FC),
        ),
      VoiceOrbState.speaking => (
          WatchTheme.emeraldAccent,
          WatchTheme.cyanPrimary,
          const Color(0xFFA7F3D0),
        ),
      VoiceOrbState.thinking || VoiceOrbState.connecting => (
          WatchTheme.violetSecondary,
          WatchTheme.cyanPrimary,
          const Color(0xFFDDD6FE),
        ),
      VoiceOrbState.muted => (
          const Color(0xFF475569),
          const Color(0xFF334155),
          const Color(0xFF94A3B8),
        ),
      VoiceOrbState.error => (
          WatchTheme.coralAccent,
          const Color(0xFFF97316),
          const Color(0xFFFECDD3),
        ),
      VoiceOrbState.idle => (
          WatchTheme.cyanPrimary,
          WatchTheme.violetSecondary,
          const Color(0xFFE0F2FE),
        ),
    };
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final minDim = math.min(size.width, size.height);
    final (c1, c2, cHi) = _palette();

    final energy = switch (state) {
      VoiceOrbState.speaking => math.max(0.22, level),
      VoiceOrbState.listening => math.max(0.10, level),
      VoiceOrbState.thinking || VoiceOrbState.connecting => 0.18,
      VoiceOrbState.muted || VoiceOrbState.error => 0.04,
      VoiceOrbState.idle => 0.06,
    };

    final speedMul = switch (state) {
      VoiceOrbState.speaking => 2.8,
      VoiceOrbState.thinking || VoiceOrbState.connecting => 2.2,
      VoiceOrbState.listening => 1.5 + level * 1.8,
      VoiceOrbState.muted => 0.35,
      _ => 1.0,
    };

    final spin = phase * speedMul;
    final breathe = 1.0 + math.sin(phase * 3) * 0.025 + energy * 0.14;
    final radius = minDim * 0.31 * breathe;

    // 1. Atmospheric outer glow
    final haloPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          c1.withValues(alpha: 0.32 + energy * 0.25),
          c2.withValues(alpha: 0.14 + energy * 0.12),
          Colors.transparent,
        ],
        stops: const [0.25, 0.62, 1.0],
      ).createShader(
        Rect.fromCircle(center: center, radius: radius * 1.75),
      );
    canvas.drawCircle(center, radius * 1.75, haloPaint);

    // 2. Reactive pulse waves
    if (state == VoiceOrbState.listening ||
        state == VoiceOrbState.speaking ||
        state == VoiceOrbState.connecting) {
      for (var i = 0; i < 2; i++) {
        final waveT = ((phase / (2 * math.pi)) * 1.6 + i * 0.5) % 1.0;
        final waveRadius = radius * (1.06 + waveT * (0.48 + energy * 0.32));
        final waveAlpha = (1.0 - waveT) * (0.34 + energy * 0.28);
        canvas.drawCircle(
          center,
          waveRadius,
          Paint()
            ..color = (i == 0 ? c1 : c2).withValues(alpha: waveAlpha)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6,
        );
      }
    }

    // 3. 3D Core Sphere base
    final sphereRect = Rect.fromCircle(center: center, radius: radius);
    final coreShader = RadialGradient(
      center: const Alignment(-0.32, -0.36),
      radius: 1.05,
      colors: [
        cHi.withValues(alpha: 0.92),
        c1.withValues(alpha: 0.85),
        c2.withValues(alpha: 0.82),
        const Color(0xFF050814),
      ],
      stops: const [0.0, 0.35, 0.72, 1.0],
    ).createShader(sphereRect);
    canvas.drawCircle(center, radius, Paint()..shader = coreShader);

    // Clip interior plasma & rotating meridians to sphere
    canvas.save();
    canvas.clipPath(Path()..addOval(sphereRect));

    // Rotating inner plasma crescent
    final plasmaOffset = Offset(
      center.dx + math.cos(spin * 0.8) * radius * 0.28,
      center.dy + math.sin(spin * 0.8) * radius * 0.24,
    );
    canvas.drawCircle(
      plasmaOffset,
      radius * 0.72,
      Paint()
        ..shader = RadialGradient(
          colors: [
            cHi.withValues(alpha: 0.36 + energy * 0.22),
            c2.withValues(alpha: 0.14),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: plasmaOffset, radius: radius * 0.72),
        ),
    );

    // 4. Pseudo-3D rotating orbital meridians inside/around sphere
    final ringCount = 5;
    for (var i = 0; i < ringCount; i++) {
      final angle = spin + (i * math.pi / ringCount);
      final tilt = 0.45 * math.sin(spin * 0.45 + i * 1.1);
      final depth = math.cos(angle);
      final widthFactor = depth.abs().clamp(0.14, 1.0);
      final isFront = math.sin(angle) >= 0;

      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(tilt + i * 0.38);
      final ovalRect = Rect.fromCenter(
        center: Offset.zero,
        width: radius * 1.92 * widthFactor,
        height: radius * 1.92,
      );
      final ringColor = (i.isEven ? cHi : c1).withValues(
        alpha: (isFront ? 0.52 : 0.18) + energy * 0.22,
      );
      canvas.drawOval(
        ovalRect,
        Paint()
          ..color = ringColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isFront ? 1.9 : 1.0) + energy * 0.8,
      );
      canvas.restore();
    }

    // Specular glass highlight
    canvas.drawCircle(
      Offset(center.dx - radius * 0.34, center.dy - radius * 0.34),
      radius * 0.24,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.55),
            Colors.white.withValues(alpha: 0.0),
          ],
        ).createShader(
          Rect.fromCircle(
            center: Offset(center.dx - radius * 0.34, center.dy - radius * 0.34),
            radius: radius * 0.24,
          ),
        ),
    );
    canvas.restore();

    // 5. Outer tilted orbital ring (3D gyroscope ring)
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.sin(spin * 0.5) * 0.45 - 0.35);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: radius * 2.48,
        height: radius * (0.76 + energy * 0.25),
      ),
      Paint()
        ..color = c1.withValues(alpha: 0.45 + energy * 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    canvas.restore();

    // 6. Crisp Fresnel edge rim
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = cHi.withValues(alpha: 0.38 + energy * 0.22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3,
    );
  }

  @override
  bool shouldRepaint(covariant _VoiceOrbPainter oldDelegate) {
    return oldDelegate.phase != phase ||
        oldDelegate.level != level ||
        oldDelegate.state != state;
  }
}
