import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/polyline_decoder.dart';

/// Vector GPS route renderer backed by [CustomPainter].
///
/// Designed for reuse across Run Detail (`C1`), Runs Feed thumbnails (`B3`),
/// and Run Share Studio (`C3` / `C4` transparent PNG sticker mode).
class RoutePolylineCanvas extends StatelessWidget {
  const RoutePolylineCanvas({
    super.key,
    required this.encodedPolyline,
    this.strokeColor = AppColors.brandPrimaryDark,
    this.strokeWidth = 3.5,
    this.padding = 18,
    this.showEndpoints = true,
    this.showGlow = true,
    this.startColor = AppColors.statusSuccess,
    this.endColor = AppColors.brandPrimaryDark,
  });

  final String? encodedPolyline;
  final Color strokeColor;
  final double strokeWidth;
  final double padding;
  final bool showEndpoints;
  final bool showGlow;
  final Color startColor;
  final Color endColor;

  @override
  Widget build(BuildContext context) {
    final points = decodePolyline(encodedPolyline);
    if (points.length < 2) {
      return const SizedBox.shrink();
    }

    return CustomPaint(
      painter: _RoutePolylinePainter(
        points: points,
        strokeColor: strokeColor,
        strokeWidth: strokeWidth,
        padding: padding,
        showEndpoints: showEndpoints,
        showGlow: showGlow,
        startColor: startColor,
        endColor: endColor,
      ),
      size: Size.infinite,
    );
  }
}

class _RoutePolylinePainter extends CustomPainter {
  const _RoutePolylinePainter({
    required this.points,
    required this.strokeColor,
    required this.strokeWidth,
    required this.padding,
    required this.showEndpoints,
    required this.showGlow,
    required this.startColor,
    required this.endColor,
  });

  final List<RoutePoint> points;
  final Color strokeColor;
  final double strokeWidth;
  final double padding;
  final bool showEndpoints;
  final bool showGlow;
  final Color startColor;
  final Color endColor;

  @override
  void paint(Canvas canvas, Size size) {
    final offsets = projectRouteToCanvas(points, size, padding: padding);
    if (offsets.length < 2) {
      return;
    }

    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (var i = 1; i < offsets.length; i++) {
      path.lineTo(offsets[i].dx, offsets[i].dy);
    }

    if (showGlow) {
      final glowPaint = Paint()
        ..color = strokeColor.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth * 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      canvas.drawPath(path, glowPaint);
    }

    final routePaint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, routePaint);

    if (showEndpoints) {
      final ringPaint = Paint()
        ..color = Colors.white
        ..style = PaintingStyle.fill;
      final startPaint = Paint()
        ..color = startColor
        ..style = PaintingStyle.fill;
      final endPaint = Paint()
        ..color = endColor
        ..style = PaintingStyle.fill;

      final dotRadius = (strokeWidth * 1.15).clamp(3.0, 5.5);
      canvas.drawCircle(offsets.first, dotRadius + 1.5, ringPaint);
      canvas.drawCircle(offsets.first, dotRadius, startPaint);

      canvas.drawCircle(offsets.last, dotRadius + 1.5, ringPaint);
      canvas.drawCircle(offsets.last, dotRadius, endPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _RoutePolylinePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.padding != padding ||
        oldDelegate.showEndpoints != showEndpoints ||
        oldDelegate.showGlow != showGlow;
  }
}
