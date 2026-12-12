import 'dart:math' as math;
import 'dart:ui';

/// Decoded WGS84 geographic coordinate pair from an encoded polyline.
class RoutePoint {
  const RoutePoint(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is RoutePoint &&
      (latitude - other.latitude).abs() < 1e-6 &&
      (longitude - other.longitude).abs() < 1e-6;

  @override
  int get hashCode =>
      Object.hash((latitude * 1e5).round(), (longitude * 1e5).round());
}

/// Decodes a Google Encoded Polyline string (precision 1e5) produced by
/// `intervals-sync` into latitude/longitude points.
///
/// Returns an empty list for null, empty, or malformed inputs rather than
/// throwing, so UI widgets degrade gracefully for indoor or corrupt runs.
List<RoutePoint> decodePolyline(String? encoded) {
  if (encoded == null || encoded.isEmpty) {
    return const [];
  }

  final points = <RoutePoint>[];
  var index = 0;
  final length = encoded.length;
  var lat = 0;
  var lng = 0;

  while (index < length) {
    final dLat = _decodeChunk(encoded, index);
    if (dLat == null) {
      break;
    }
    lat += dLat.delta;
    index = dLat.nextIndex;

    if (index >= length) {
      break;
    }

    final dLng = _decodeChunk(encoded, index);
    if (dLng == null) {
      break;
    }
    lng += dLng.delta;
    index = dLng.nextIndex;

    points.add(RoutePoint(lat / 1e5, lng / 1e5));
  }

  return points;
}

({int delta, int nextIndex})? _decodeChunk(String encoded, int startIndex) {
  var index = startIndex;
  var shift = 0;
  var result = 0;

  while (index < encoded.length) {
    final byte = encoded.codeUnitAt(index++) - 63;
    if (byte < 0) {
      return null;
    }
    result |= (byte & 0x1f) << shift;
    shift += 5;
    if (byte < 0x20) {
      final delta = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      return (delta: delta, nextIndex: index);
    }
    if (shift > 35) {
      return null;
    }
  }
  return null;
}

/// Projects geographic [points] into canvas [Offset]s within [size] using
/// equirectangular longitude cosine correction and uniform aspect-ratio scaling.
List<Offset> projectRouteToCanvas(
  List<RoutePoint> points,
  Size size, {
  double padding = 16,
}) {
  if (points.length < 2 || size.width <= 0 || size.height <= 0) {
    return const [];
  }

  var avgLat = 0.0;
  for (final pt in points) {
    avgLat += pt.latitude;
  }
  avgLat /= points.length;
  final cosLat = math.cos(avgLat * math.pi / 180).clamp(0.1, 1.0);

  var minX = double.infinity;
  var maxX = double.negativeInfinity;
  var minY = double.infinity;
  var maxY = double.negativeInfinity;

  final projected = <Offset>[];
  for (final pt in points) {
    final x = pt.longitude * cosLat;
    final y = -pt.latitude; // North is upward (-Y in screen coordinates).
    if (x < minX) minX = x;
    if (x > maxX) maxX = x;
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
    projected.add(Offset(x, y));
  }

  final usableWidth = math.max(1.0, size.width - padding * 2);
  final usableHeight = math.max(1.0, size.height - padding * 2);
  final spanX = maxX - minX;
  final spanY = maxY - minY;

  if (spanX < 1e-9 && spanY < 1e-9) {
    final center = Offset(size.width / 2, size.height / 2);
    return List<Offset>.filled(points.length, center, growable: false);
  }

  final scaleX = spanX > 1e-9 ? usableWidth / spanX : double.infinity;
  final scaleY = spanY > 1e-9 ? usableHeight / spanY : double.infinity;
  final scale = math.min(scaleX, scaleY);

  final drawnWidth = spanX * scale;
  final drawnHeight = spanY * scale;
  final offsetX = (size.width - drawnWidth) / 2;
  final offsetY = (size.height - drawnHeight) / 2;

  return projected
      .map(
        (pt) => Offset(
          offsetX + (pt.dx - minX) * scale,
          offsetY + (pt.dy - minY) * scale,
        ),
      )
      .toList(growable: false);
}
