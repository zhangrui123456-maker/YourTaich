import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The YourTaich mark: a learning loop — an open ring crossed by a rising
/// stroke. Drawn, not imported, so it inherits every accent and theme.
class BrandMark extends StatelessWidget {
  final double size;
  final Color? color;
  const BrandMark({super.key, this.size = 44, this.color});

  @override
  Widget build(BuildContext context) {
    final accent = color ?? Theme.of(context).colorScheme.primary;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _MarkPainter(accent)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  final Color color;
  _MarkPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.095
      ..strokeCap = StrokeCap.round
      ..shader = LinearGradient(
        colors: [color.withValues(alpha: 0.55), color],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromCircle(center: center, radius: s / 2));

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: s * 0.36),
      -math.pi * 0.15,
      math.pi * 1.62,
      false,
      ring,
    );

    final dot = Paint()..color = color;
    canvas.drawCircle(
      Offset(size.width / 2 + s * 0.30, size.height / 2 - s * 0.18),
      s * 0.055,
      dot,
    );

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.11
      ..strokeCap = StrokeCap.round
      ..color = color;
    final path = Path()
      ..moveTo(size.width * 0.34, size.height * 0.68)
      ..quadraticBezierTo(size.width * 0.46, size.height * 0.46, size.width * 0.64, size.height * 0.40)
      ..quadraticBezierTo(size.width * 0.74, size.height * 0.37, size.width * 0.76, size.height * 0.28);
    canvas.drawPath(path, stroke);
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}

/// A soft rotating progress ring with the percentage in the middle.
class ProgressHalo extends StatelessWidget {
  final double value; // 0..1
  final double size;
  final String? label;
  const ProgressHalo({super.key, required this.value, this.size = 132, this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = theme.colorScheme.primary;
    final pct = (value.clamp(0, 1) * 100).round();
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _HaloPainter(value.clamp(0, 1), accent, theme.colorScheme.outline.withValues(alpha: 0.35)),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '$pct%',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontSize: size * 0.22,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (label != null)
                Text(
                  label!,
                  style: theme.textTheme.bodyMedium?.copyWith(fontSize: 11.5),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HaloPainter extends CustomPainter {
  final double value;
  final Color accent;
  final Color track;
  _HaloPainter(this.value, this.accent, this.track);

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.shortestSide * 0.075;
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = (size.shortestSide - stroke) / 2;
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = track;
    canvas.drawCircle(center, radius, base);

    if (value > 0) {
      final sweep = math.pi * 2 * value.clamp(0.02, 1);
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [accent.withValues(alpha: 0.35), accent],
          startAngle: -math.pi / 2,
          endAngle: math.pi * 1.5,
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        sweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_HaloPainter old) =>
      old.value != value || old.accent != accent || old.track != track;
}
