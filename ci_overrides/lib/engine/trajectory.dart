import 'dart:math' as math;

/// Clean-room 2D ray/table model for a local billiards practice visualizer.
/// Coordinates are normalized to [0, 1]. This is geometry, not a live-game hook.
class Vec2 {
  const Vec2(this.x, this.y);
  final double x;
  final double y;
  Vec2 operator +(Vec2 other) => Vec2(x + other.x, y + other.y);
  Vec2 operator *(double scale) => Vec2(x * scale, y * scale);
  double get length => math.sqrt(x * x + y * y);
  Vec2 normalized() {
    final l = length;
    if (l == 0) throw ArgumentError('Direction cannot be zero');
    return Vec2(x / l, y / l);
  }
}

class TableBounds {
  const TableBounds({this.left = 0, this.top = 0, this.right = 1, this.bottom = 1})
      : assert(right > left), assert(bottom > top);
  final double left, top, right, bottom;
}

class TrajectoryResult {
  const TrajectoryResult(this.points, this.rebounds);
  final List<Vec2> points;
  final int rebounds;
}

/// Traces a centerline and reflects it from rectangular cushion boundaries.
/// [maxRebounds] is clamped to 0..12 to prevent runaway paths.
TrajectoryResult traceRectangularTable({
  required Vec2 origin,
  required Vec2 direction,
  TableBounds bounds = const TableBounds(),
  double ballRadius = 0.012,
  int maxRebounds = 4,
}) {
  if (ballRadius < 0) throw ArgumentError.value(ballRadius, 'ballRadius');
  final minX = bounds.left + ballRadius;
  final maxX = bounds.right - ballRadius;
  final minY = bounds.top + ballRadius;
  final maxY = bounds.bottom - ballRadius;
  if (minX >= maxX || minY >= maxY) throw ArgumentError('Ball does not fit table');
  if (origin.x < minX || origin.x > maxX || origin.y < minY || origin.y > maxY) {
    throw ArgumentError('Origin must be inside playable table bounds');
  }
  var d = direction.normalized();
  var p = origin;
  final points = <Vec2>[origin];
  final limit = maxRebounds.clamp(0, 12);
  var rebounds = 0;
  for (var step = 0; step <= limit; step++) {
    var tx = double.infinity;
    var ty = double.infinity;
    if (d.x > 1e-10) tx = (maxX - p.x) / d.x;
    if (d.x < -1e-10) tx = (minX - p.x) / d.x;
    if (d.y > 1e-10) ty = (maxY - p.y) / d.y;
    if (d.y < -1e-10) ty = (minY - p.y) / d.y;
    final t = tx < ty ? tx : ty;
    if (!t.isFinite || t < 0) break;
    p = p + d * t;
    points.add(p);
    if (step == limit) break;
    const epsilon = 1e-8;
    if ((tx - ty).abs() < epsilon) {
      d = Vec2(-d.x, -d.y);
    } else if (tx < ty) {
      d = Vec2(-d.x, d.y);
    } else {
      d = Vec2(d.x, -d.y);
    }
    rebounds++;
  }
  return TrajectoryResult(List.unmodifiable(points), rebounds);
}
