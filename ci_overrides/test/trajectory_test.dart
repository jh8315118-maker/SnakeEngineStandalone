import 'package:flutter_test/flutter_test.dart';
import 'package:snake_engine_standalone/engine/trajectory.dart';

void main() {
  test('traces a straight path to the cushion', () {
    final result = traceRectangularTable(
      origin: const Vec2(0.5, 0.5),
      direction: const Vec2(1, 0),
      maxRebounds: 0,
    );
    expect(result.points, hasLength(2));
    expect(result.points.last.x, closeTo(0.988, 1e-8));
    expect(result.points.last.y, closeTo(0.5, 1e-8));
    expect(result.rebounds, 0);
  });

  test('reflects from a side cushion', () {
    final result = traceRectangularTable(
      origin: const Vec2(0.5, 0.5),
      direction: const Vec2(1, 0),
      maxRebounds: 1,
    );
    expect(result.points, hasLength(3));
    expect(result.points.last.x, closeTo(0.012, 1e-8));
    expect(result.points.last.y, closeTo(0.5, 1e-8));
    expect(result.rebounds, 1);
  });

  test('rejects a zero direction', () {
    expect(
      () => traceRectangularTable(
        origin: const Vec2(0.5, 0.5),
        direction: const Vec2(0, 0),
      ),
      throwsArgumentError,
    );
  });

  test('detects the first object ball and computes ghost-ball contact', () {
    final prediction = predictPracticeShot(
      cueCenter: const Vec2(.2, .5),
      direction: const Vec2(1, 0),
      objectBalls: const [
        PracticeBall(id: 'far', center: Vec2(.8, .5)),
        PracticeBall(id: 'near', center: Vec2(.5, .5)),
      ],
      maxRebounds: 0,
    );
    expect(prediction.targetBallId, 'near');
    expect(prediction.ghostBallCenter!.x, closeTo(.476, 1e-8));
    expect(prediction.ghostBallCenter!.y, closeTo(.5, 1e-8));
    expect(prediction.objectPath.first.x, closeTo(.5, 1e-8));
    expect(prediction.objectPath.last.x, greaterThan(.5));
  });

  test('a head-on collision stops the cue ball and sends the object ball forward', () {
    final prediction = predictPracticeShot(
      cueCenter: const Vec2(.2, .5),
      direction: const Vec2(1, 0),
      objectBalls: const [PracticeBall(id: 'target', center: Vec2(.5, .5))],
      maxRebounds: 0,
    );
    expect(prediction.hitObjectBall, isTrue);
    expect(prediction.cuePath, hasLength(1));
    expect(prediction.objectPath.length, 2);
    expect(prediction.objectPath.last.x, greaterThan(.5));
  });

  test('does not count an object ball behind the cushion', () {
    final prediction = predictPracticeShot(
      cueCenter: const Vec2(.2, .5),
      direction: const Vec2(1, 0),
      objectBalls: const [PracticeBall(id: 'behind-cushion', center: Vec2(1.02, .5))],
      maxRebounds: 0,
    );
    expect(prediction.hitObjectBall, isFalse);
  });
}
