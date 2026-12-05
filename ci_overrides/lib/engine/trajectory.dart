import 'dart:math' as math;

/// Clean-room 2D billiards geometry for an offline practice visualizer.
/// Coordinates use caller-defined world units. No game memory or input is accessed.
class Vec2 {
  const Vec2(this.x, this.y);
  final double x;
  final double y;
  Vec2 operator +(Vec2 other) => Vec2(x + other.x, y + other.y);
  Vec2 operator -(Vec2 other) => Vec2(x - other.x, y - other.y);
  Vec2 operator *(double scale) => Vec2(x * scale, y * scale);
  double dot(Vec2 other) => x * other.x + y * other.y;
  double get length => math.sqrt(x * x + y * y);
  Vec2 normalized() {
    final l = length;
    if (l <= 1e-12) throw ArgumentError('Direction cannot be zero');
    return Vec2(x / l, y / l);
  }
}

class TableBounds {
  const TableBounds({this.left = 0, this.top = 0, this.right = 1, this.bottom = 1})
      : assert(right > left), assert(bottom > top);
  final double left, top, right, bottom;
}

class PracticeBall {
  const PracticeBall({
    required this.id,
    required this.center,
    this.radius = 0.012,
  });
  final String id;
  final Vec2 center;
  final double radius;
}

class PracticePocket {
  const PracticePocket({required this.id, required this.center, this.radius = 0.07});
  final String id;
  final Vec2 center;
  final double radius;
}

class TrajectoryResult {
  const TrajectoryResult(this.points, this.rebounds, {this.pocketed = false, this.pocketId});
  final List<Vec2> points;
  final int rebounds;
  final bool pocketed;
  final String? pocketId;
}

class ShotPrediction {
  const ShotPrediction({
    required this.cuePath,
    required this.cueRebounds,
    this.targetBallId,
    this.ghostBallCenter,
    this.objectPath = const [],
    this.objectRebounds = 0,
    this.cuePocketed = false,
    this.objectPocketed = false,
  });

  final List<Vec2> cuePath;
  final int cueRebounds;
  final String? targetBallId;
  final Vec2? ghostBallCenter;
  final List<Vec2> objectPath;
  final int objectRebounds;
  final bool cuePocketed;
  final bool objectPocketed;

  bool get hitObjectBall => targetBallId != null;
}

double _firstPocketDistance({
  required Vec2 origin,
  required Vec2 direction,
  required List<PracticePocket> pockets,
  required double ballRadius,
}) {
  var nearest = double.infinity;
  for (final pocket in pockets) {
    final usableRadius = pocket.radius - ballRadius;
    if (usableRadius <= 0) continue;
    final relative = origin - pocket.center;
    final c = relative.dot(relative) - usableRadius * usableRadius;
    if (c <= 0) return 0;
    final b = 2 * relative.dot(direction);
    final discriminant = b * b - 4 * c;
    if (discriminant < 0) continue;
    final distance = (-b - math.sqrt(discriminant)) / 2;
    if (distance >= 0 && distance < nearest) nearest = distance;
  }
  return nearest;
}

String? _firstPocketId({
  required Vec2 origin,
  required Vec2 direction,
  required List<PracticePocket> pockets,
  required double ballRadius,
  required double maxDistance,
}) {
  var nearest = double.infinity;
  String? id;
  for (final pocket in pockets) {
    final usableRadius = pocket.radius - ballRadius;
    if (usableRadius <= 0) continue;
    final relative = origin - pocket.center;
    final c = relative.dot(relative) - usableRadius * usableRadius;
    if (c <= 0) return pocket.id;
    final b = 2 * relative.dot(direction);
    final discriminant = b * b - 4 * c;
    if (discriminant < 0) continue;
    final distance = (-b - math.sqrt(discriminant)) / 2;
    if (distance >= 0 && distance < nearest && distance < maxDistance) {
      nearest = distance;
      id = pocket.id;
    }
  }
  return id;
}

double _firstRailDistance({
  required Vec2 origin,
  required Vec2 direction,
  required TableBounds bounds,
  required double ballRadius,
}) {
  final minX = bounds.left + ballRadius;
  final maxX = bounds.right - ballRadius;
  final minY = bounds.top + ballRadius;
  final maxY = bounds.bottom - ballRadius;
  var tx = double.infinity;
  var ty = double.infinity;
  if (direction.x > 1e-10) tx = (maxX - origin.x) / direction.x;
  if (direction.x < -1e-10) tx = (minX - origin.x) / direction.x;
  if (direction.y > 1e-10) ty = (maxY - origin.y) / direction.y;
  if (direction.y < -1e-10) ty = (minY - origin.y) / direction.y;
  return math.min(tx, ty);
}

/// Traces a ball centerline and reflects it from rectangular cushion boundaries.
/// [maxRebounds] is clamped to 0..12 to prevent runaway paths.
TrajectoryResult traceRectangularTable({
  required Vec2 origin,
  required Vec2 direction,
  TableBounds bounds = const TableBounds(),
  double ballRadius = 0.012,
  int maxRebounds = 4,
  List<PracticePocket> pockets = const [],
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
    final tx = d.x > 1e-10
        ? (maxX - p.x) / d.x
        : d.x < -1e-10
            ? (minX - p.x) / d.x
            : double.infinity;
    final ty = d.y > 1e-10
        ? (maxY - p.y) / d.y
        : d.y < -1e-10
            ? (minY - p.y) / d.y
            : double.infinity;
    final railDistance = math.min(tx, ty);
    if (!railDistance.isFinite || railDistance < 0) break;
    final pocketDistance = _firstPocketDistance(
      origin: p,
      direction: d,
      pockets: pockets,
      ballRadius: ballRadius,
    );
    if (pocketDistance < railDistance) {
      p = p + d * pocketDistance;
      points.add(p);
      final pocketId = _firstPocketId(
        origin: points[points.length - 2],
        direction: d,
        pockets: pockets,
        ballRadius: ballRadius,
        maxDistance: railDistance,
      );
      return TrajectoryResult(
        List.unmodifiable(points),
        rebounds,
        pocketed: true,
        pocketId: pocketId,
      );
    }
    p = p + d * railDistance;
    points.add(p);
    if (step == limit) break;
    if ((tx - ty).abs() < 1e-8) {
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

/// Predicts a first object-ball collision and both post-impact directions.
///
/// It uses circle contact geometry and an ideal equal-mass, frictionless
/// collision: the target receives the cue ball's normal velocity component,
/// while the cue ball retains the tangential component. Cushions are modeled
/// as perfectly elastic rectangular reflections. Optional circular pockets
/// stop a path when a ball center enters the usable pocket opening. Spin,
/// throw, cloth friction and game-specific rules are not included.
ShotPrediction predictPracticeShot({
  required Vec2 cueCenter,
  required Vec2 direction,
  required List<PracticeBall> objectBalls,
  TableBounds bounds = const TableBounds(),
  double cueRadius = 0.012,
  int maxRebounds = 4,
  List<PracticePocket> pockets = const [],
}) {
  if (cueRadius <= 0) throw ArgumentError.value(cueRadius, 'cueRadius');
  final d = direction.normalized();
  final minCueX = bounds.left + cueRadius;
  final maxCueX = bounds.right - cueRadius;
  final minCueY = bounds.top + cueRadius;
  final maxCueY = bounds.bottom - cueRadius;
  if (minCueX >= maxCueX || minCueY >= maxCueY ||
      cueCenter.x < minCueX || cueCenter.x > maxCueX ||
      cueCenter.y < minCueY || cueCenter.y > maxCueY) {
    throw ArgumentError('Cue ball must be inside the playable table bounds');
  }
  final railDistance = _firstRailDistance(
    origin: cueCenter,
    direction: d,
    bounds: bounds,
    ballRadius: cueRadius,
  );
  final pocketDistance = _firstPocketDistance(
    origin: cueCenter,
    direction: d,
    pockets: pockets,
    ballRadius: cueRadius,
  );
  final pathLimit = math.min(railDistance, pocketDistance);

  PracticeBall? hit;
  var hitDistance = double.infinity;
  for (final ball in objectBalls) {
    if (ball.radius <= 0) throw ArgumentError.value(ball.radius, 'ball.radius');
    final minBallX = bounds.left + ball.radius;
    final maxBallX = bounds.right - ball.radius;
    final minBallY = bounds.top + ball.radius;
    final maxBallY = bounds.bottom - ball.radius;
    if (ball.center.x < minBallX || ball.center.x > maxBallX ||
        ball.center.y < minBallY || ball.center.y > maxBallY) {
      continue;
    }
    final relative = ball.center - cueCenter;
    final projection = relative.dot(d);
    if (projection <= 0) continue;
    final perpendicularSquared = relative.dot(relative) - projection * projection;
    final combinedRadius = cueRadius + ball.radius;
    final discriminant = combinedRadius * combinedRadius - perpendicularSquared;
    if (discriminant < 0) continue;
    final nearContact = projection - math.sqrt(math.max(0, discriminant));
    if (nearContact > 1e-8 && nearContact < hitDistance && nearContact < pathLimit) {
      hit = ball;
      hitDistance = nearContact;
    }
  }

  if (hit == null) {
    final cuePath = traceRectangularTable(
      origin: cueCenter,
      direction: d,
      bounds: bounds,
      ballRadius: cueRadius,
      maxRebounds: maxRebounds,
      pockets: pockets,
    );
    return ShotPrediction(
      cuePath: cuePath.points,
      cueRebounds: cuePath.rebounds,
      cuePocketed: cuePath.pocketed,
    );
  }

  final ghostCenter = cueCenter + d * hitDistance;
  final normal = (hit.center - ghostCenter).normalized();
  final normalSpeed = d.dot(normal);
  if (normalSpeed <= 1e-8) {
    final cuePath = traceRectangularTable(
      origin: cueCenter,
      direction: d,
      bounds: bounds,
      ballRadius: cueRadius,
      maxRebounds: maxRebounds,
      pockets: pockets,
    );
    return ShotPrediction(
      cuePath: cuePath.points,
      cueRebounds: cuePath.rebounds,
      cuePocketed: cuePath.pocketed,
    );
  }
  final objectVelocity = normal * normalSpeed;
  final cueVelocity = d - objectVelocity;

  final cuePath = cueVelocity.length <= 1e-8
      ? TrajectoryResult([ghostCenter], 0)
      : traceRectangularTable(
          origin: ghostCenter,
          direction: cueVelocity,
          bounds: bounds,
          ballRadius: cueRadius,
          maxRebounds: maxRebounds,
          pockets: pockets,
        );
  final objectPath = traceRectangularTable(
    origin: hit.center,
    direction: objectVelocity,
    bounds: bounds,
    ballRadius: hit.radius,
    maxRebounds: maxRebounds,
    pockets: pockets,
  );

  return ShotPrediction(
    cuePath: cuePath.points,
    cueRebounds: cuePath.rebounds,
    targetBallId: hit.id,
    ghostBallCenter: ghostCenter,
    objectPath: objectPath.points,
    objectRebounds: objectPath.rebounds,
    cuePocketed: cuePath.pocketed,
    objectPocketed: objectPath.pocketed,
  );
}
