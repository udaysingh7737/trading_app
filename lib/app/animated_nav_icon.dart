import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'app_services.dart';

/// Custom stroke-animated vector icon for bottom navigation items.
///
/// Replays a smooth, restrained fintech micro-animation whenever [selected]
/// transitions from `false` to `true`, while matching Lucide's 24×24 geometry
/// and consistent stroke weights.
class AnimatedNavIcon extends StatefulWidget {
  const AnimatedNavIcon({
    super.key,
    required this.tab,
    required this.selected,
    required this.color,
    this.size = 20,
  });

  final HomeTab tab;
  final bool selected;
  final Color color;
  final double size;

  @override
  State<AnimatedNavIcon> createState() => _AnimatedNavIconState();
}

class _AnimatedNavIconState extends State<AnimatedNavIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1.0,
  );

  @override
  void didUpdateWidget(covariant AnimatedNavIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) {
      _controller.forward(from: 0.0);
    } else if (!widget.selected && oldWidget.selected) {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _NavIconPainter(
            tab: widget.tab,
            selected: widget.selected,
            color: widget.color,
            progress: _controller.value,
          ),
        ),
      ),
    );
  }
}

class _NavIconPainter extends CustomPainter {
  const _NavIconPainter({
    required this.tab,
    required this.selected,
    required this.color,
    required this.progress,
  });

  final HomeTab tab;
  final bool selected;
  final Color color;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    switch (tab) {
      case HomeTab.markets:
        _paintMarkets(canvas, strokePaint);
      case HomeTab.holdings:
        _paintPortfolio(canvas, strokePaint);
      case HomeTab.mutualFunds:
        _paintMutualFunds(canvas, strokePaint);
      case HomeTab.watchlist:
        _paintWatchlist(canvas, strokePaint);
    }

    canvas.restore();
  }

  void _paintMarkets(Canvas canvas, Paint strokePaint) {
    final t = selected ? Curves.easeOutCubic.transform(progress) : 1.0;
    final chartPath = Path()
      ..moveTo(2, 17)
      ..lineTo(8.5, 10.5)
      ..lineTo(13.5, 15.5)
      ..lineTo(22, 7);

    final arrowPath = Path()
      ..moveTo(16, 7)
      ..lineTo(22, 7)
      ..lineTo(22, 13);

    if (!selected || t >= 0.999) {
      canvas.drawPath(chartPath, strokePaint);
      canvas.drawPath(arrowPath, strokePaint);
      return;
    }

    // Draw the trend line smoothly left-to-right, then reveal the arrow tip.
    final lineFraction = (t / 0.78).clamp(0.0, 1.0);
    for (final metric in chartPath.computeMetrics()) {
      canvas.drawPath(
        metric.extractPath(0, metric.length * lineFraction),
        strokePaint,
      );
    }

    final arrowFraction = ((t - 0.55) / 0.45).clamp(0.0, 1.0);
    if (arrowFraction > 0) {
      for (final metric in arrowPath.computeMetrics()) {
        canvas.drawPath(
          metric.extractPath(0, metric.length * arrowFraction),
          strokePaint,
        );
      }
    }
  }

  void _paintPortfolio(Canvas canvas, Paint strokePaint) {
    final t = selected ? progress : 1.0;
    // Smooth peak-and-settle curve for the top wallet flap & clasp.
    final lift = selected ? math.sin(t * math.pi) : 0.0;

    // Upper card / wallet fold edge.
    canvas.save();
    canvas.translate(0, -1.6 * lift);
    final flapPath = Path()
      ..moveTo(19, 7)
      ..lineTo(19, 5)
      ..arcToPoint(
        const Offset(17, 3),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..lineTo(5, 3)
      ..arcToPoint(
        const Offset(3, 5),
        radius: const Radius.circular(2),
        clockwise: false,
      )
      ..lineTo(3, 17)
      ..arcToPoint(
        const Offset(5, 19),
        radius: const Radius.circular(2),
        clockwise: false,
      );
    canvas.drawPath(flapPath, strokePaint);
    canvas.restore();

    // Main wallet body.
    final bodyRect = RRect.fromLTRBAndCorners(
      3,
      7,
      20,
      20,
      topLeft: const Radius.circular(1.5),
      topRight: const Radius.circular(2),
      bottomLeft: const Radius.circular(2),
      bottomRight: const Radius.circular(2),
    );
    canvas.drawRRect(bodyRect, strokePaint);

    // Side clasp tab slides gently on tap and settles crisp.
    final claspShift = 1.4 * lift;
    final claspRect = RRect.fromLTRBR(
      16 + claspShift,
      11.5,
      21.5 + claspShift * 0.4,
      15.5,
      const Radius.circular(1.2),
    );
    final claspFill = Paint()
      ..color = color.withValues(alpha: selected ? 0.16 : 0.0)
      ..style = PaintingStyle.fill;
    if (selected) {
      canvas.drawRRect(claspRect, claspFill);
    }
    canvas.drawRRect(claspRect, strokePaint);
  }

  void _paintMutualFunds(Canvas canvas, Paint strokePaint) {
    final t = selected ? Curves.easeOutBack.transform(progress) : 1.0;
    final pop = selected
        ? (math.sin(progress * math.pi) * 1.4 + 0.65 * t.clamp(0.0, 1.0))
        : 0.0;

    // Base 270-degree arc (bottom-right clockwise to top).
    const rect = Rect.fromLTWH(2.5, 2.5, 19, 19);
    canvas.drawArc(rect, 0.0, math.pi * 1.5, false, strokePaint);

    // Detached top-right slice pops gently outward along the 45° diagonal.
    canvas.save();
    canvas.translate(pop, -pop);
    final slicePath = Path()
      ..moveTo(12, 12)
      ..lineTo(12, 2.5)
      ..arcTo(rect, -math.pi / 2, math.pi / 2, false)
      ..close();
    if (selected) {
      canvas.drawPath(
        slicePath,
        Paint()
          ..color = color.withValues(alpha: 0.16 * progress.clamp(0.0, 1.0))
          ..style = PaintingStyle.fill,
      );
    }
    canvas.drawPath(slicePath, strokePaint);
    canvas.restore();
  }

  void _paintWatchlist(Canvas canvas, Paint strokePaint) {
    final t = selected ? progress : 1.0;
    final pull = selected ? math.sin(t * math.pi) * 1.5 : 0.0;

    final ribbonPath = Path()
      ..moveTo(5.5, 20.5 + pull * 0.5)
      ..lineTo(5.5, 5)
      ..arcToPoint(
        const Offset(7.5, 3),
        radius: const Radius.circular(2),
      )
      ..lineTo(16.5, 3)
      ..arcToPoint(
        const Offset(18.5, 5),
        radius: const Radius.circular(2),
      )
      ..lineTo(18.5, 20.5 + pull * 0.5)
      ..lineTo(12, 16.5 + pull)
      ..close();

    if (selected) {
      canvas.drawPath(
        ribbonPath,
        Paint()
          ..color = color.withValues(
            alpha: 0.16 * Curves.easeOut.transform(progress),
          )
          ..style = PaintingStyle.fill,
      );
    }
    canvas.drawPath(ribbonPath, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _NavIconPainter oldDelegate) =>
      oldDelegate.tab != tab ||
      oldDelegate.selected != selected ||
      oldDelegate.color != color ||
      oldDelegate.progress != progress;
}
