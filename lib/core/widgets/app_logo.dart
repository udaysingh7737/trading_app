import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Vector brand mark for the app: dark glass squircle with ascending bars
/// and a glowing emerald trendline.
///
/// Pass [drawProgress] in `0.0..1.0` to animate the trendline & bars drawing
/// on the splash screen.
class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.size = 88,
    this.drawProgress = 1.0,
  });

  final double size;
  final double drawProgress;

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.26;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF172230),
            Color(0xFF0E141D),
          ],
        ),
        border: Border.all(
          color: AppColors.accent.withValues(alpha: 0.35),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.accentGlow.withValues(alpha: 0.26),
            blurRadius: size * 0.38,
            spreadRadius: 1,
          ),
        ],
      ),
      child: CustomPaint(
        painter: _AppLogoPainter(progress: drawProgress.clamp(0.0, 1.0)),
      ),
    );
  }
}

class _AppLogoPainter extends CustomPainter {
  _AppLogoPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // 3 subtle background volume bars
    final barHeights = [0.22, 0.34, 0.48];
    final barWidth = w * 0.11;
    final barGap = w * 0.08;
    final startX = w * 0.24;
    final bottomY = h * 0.74;

    for (var i = 0; i < barHeights.length; i++) {
      final barAppear = ((progress - i * 0.12) / 0.5).clamp(0.0, 1.0);
      if (barAppear <= 0) continue;
      final bh = h * barHeights[i] * barAppear;
      final x = startX + i * (barWidth + barGap);
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, bottomY - bh, barWidth, bh),
        Radius.circular(barWidth * 0.35),
      );
      final barPaint = Paint()
        ..color = AppColors.accentGlow.withValues(alpha: 0.18 + i * 0.07);
      canvas.drawRRect(rect, barPaint);
    }

    // Ascending zig-zag pulse trendline
    final path = Path()
      ..moveTo(w * 0.21, h * 0.63)
      ..lineTo(w * 0.39, h * 0.48)
      ..lineTo(w * 0.53, h * 0.55)
      ..lineTo(w * 0.77, h * 0.28);

    final metrics = path.computeMetrics().toList();
    if (metrics.isEmpty || progress <= 0) return;
    final metric = metrics.first;
    final extracted = metric.extractPath(0, metric.length * progress);

    final glowPaint = Paint()
      ..color = AppColors.accentGlow.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);

    final linePaint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(w * 0.21, h * 0.63),
        Offset(w * 0.77, h * 0.28),
        const [
          Color(0xFF10B981),
          Color(0xFF6EE7B7),
        ],
      )
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.068
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(extracted, glowPaint);
    canvas.drawPath(extracted, linePaint);

    final tangent = metric.getTangentForOffset(metric.length * progress);
    if (tangent != null) {
      canvas.drawCircle(
        tangent.position,
        w * 0.075,
        Paint()..color = AppColors.accent.withValues(alpha: 0.32),
      );
      canvas.drawCircle(
        tangent.position,
        w * 0.042,
        Paint()..color = const Color(0xFFA7F3D0),
      );
    }
  }

  @override
  bool shouldRepaint(_AppLogoPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
