import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Rolling ring-buffer of recent integer paise prices for a sparkline.
///
/// Seeded deterministically from [seedKey] and [initialValue] so the chart
/// renders a realistic baseline curve on launch, then shifts as live ticks
/// arrive.
class SparklineHistory {
  SparklineHistory({
    required String seedKey,
    required int initialValue,
    this.capacity = 24,
  }) : _points = _seed(seedKey, initialValue, capacity);

  final int capacity;
  final List<int> _points;

  List<int> get points => List.unmodifiable(_points);

  void push(int value) {
    if (_points.isNotEmpty && _points.last == value) return;
    _points.add(value);
    if (_points.length > capacity) {
      _points.removeAt(0);
    }
  }

  void replaceAll(List<int> values) {
    if (values.isEmpty) return;
    _points
      ..clear()
      ..addAll(values.length > capacity
          ? values.sublist(values.length - capacity)
          : values);
  }

  static List<int> _seed(String seedKey, int base, int count) {
    var hash = 0x811C9DC5;
    for (final code in seedKey.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7FFFFFFF;
    }
    final rng = math.Random(hash);
    final step = math.max(5, (base.abs() * 0.0018).round());
    final values = List<int>.filled(count, base, growable: true);
    var current = base;
    for (var i = count - 2; i >= 0; i--) {
      final delta = ((rng.nextDouble() - 0.48) * step * 2).round();
      current = math.max(5, current - delta);
      values[i] = current;
    }
    values[count - 1] = base;
    return values;
  }
}

/// Lightweight area sparkline rendered with a [CustomPainter].
class SparklineChart extends StatelessWidget {
  const SparklineChart({
    super.key,
    required this.points,
    required this.color,
    this.strokeWidth = 1.5,
    this.showEndpointGlow = false,
  });

  final List<int> points;
  final Color color;
  final double strokeWidth;
  final bool showEndpointGlow;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _SparklinePainter(
        points: points,
        color: color,
        strokeWidth: strokeWidth,
        showEndpointGlow: showEndpointGlow,
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  _SparklinePainter({
    required this.points,
    required this.color,
    required this.strokeWidth,
    required this.showEndpointGlow,
  });

  final List<int> points;
  final Color color;
  final double strokeWidth;
  final bool showEndpointGlow;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2 || size.isEmpty) return;

    var minVal = points.first;
    var maxVal = points.first;
    for (final p in points) {
      if (p < minVal) minVal = p;
      if (p > maxVal) maxVal = p;
    }
    final span = maxVal - minVal;
    final dxStep = size.width / (points.length - 1);
    final topPad = strokeWidth;
    final usableHeight = math.max(1.0, size.height - topPad * 2);

    final line = Path();
    Offset? lastPt;
    for (var i = 0; i < points.length; i++) {
      final x = i * dxStep;
      final normalized = span == 0 ? 0.5 : (points[i] - minVal) / span;
      final y = topPad + usableHeight * (1 - normalized);
      lastPt = Offset(x, y);
      if (i == 0) {
        line.moveTo(x, y);
      } else {
        line.lineTo(x, y);
      }
    }

    final fill = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          color.withValues(alpha: 0.28),
          color.withValues(alpha: 0.0),
        ],
      ).createShader(Offset.zero & size);

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(fill, fillPaint);
    canvas.drawPath(line, strokePaint);

    if (showEndpointGlow && lastPt != null) {
      canvas.drawCircle(
        lastPt,
        6,
        Paint()..color = color.withValues(alpha: 0.28),
      );
      canvas.drawCircle(
        lastPt,
        3,
        Paint()..color = Colors.white.withValues(alpha: 0.9),
      );
    }
  }

  @override
  bool shouldRepaint(_SparklinePainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.showEndpointGlow != showEndpointGlow ||
      !_listEquals(oldDelegate.points, points);

  static bool _listEquals(List<int> a, List<int> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
