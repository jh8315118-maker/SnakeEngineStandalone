import 'package:flutter_test/flutter_test.dart';
import 'package:snake_engine_standalone/engine/trajectory.dart';

void main() {
  test('traces a straight path to the cushion', () {
    final result = traceRectangularTable(origin: const Vec2(0.5, 0.5), direction: const Vec2(1, 0), maxRebounds: 0);
    expect(result.points, hasLength(2));
    expect(result.points.last.x, closeTo(0.988, 1e-8));
    expect(result.points.last.y, closeTo(0.5, 1e-8));
    expect(result.rebounds, 0);
  });
  test('reflects from a side cushion', () {
    final result = traceRectangularTable(origin: const Vec2(0.5, 0.5), direction: const Vec2(1, 0), maxRebounds: 1);
    expect(result.points, hasLength(3));
    expect(result.points.last.x, closeTo(0.012, 1e-8));
    expect(result.points.last.y, closeTo(0.5, 1e-8));
    expect(result.rebounds, 1);
  });
  test('rejects a zero direction', () {
    expect(() => traceRectangularTable(origin: const Vec2(0.5, 0.5), direction: const Vec2(0, 0)), throwsArgumentError);
  });
}
