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


  test('stops a path when a ball enters a pocket opening', () {
    final result = traceRectangularTable(
      origin: const Vec2(.5, .5),
      direction: const Vec2(1, 0),
      ballRadius: .01,
      maxRebounds: 0,
      pockets: const [
        PracticePocket(id: 'right-middle', center: Vec2(.82, .5), radius: .08),
      ],
    );
    expect(result.pocketed, isTrue);
    expect(result.pocketId, 'right-middle');
    expect(result.points.last.x, closeTo(.75, 1e-8));
    expect(result.points.last.x, lessThan(.988));
  });

  test('does not pocket a ball when the pocket lies behind its direction', () {
    final result = traceRectangularTable(
      origin: const Vec2(.5, .5),
      direction: const Vec2(1, 0),
      ballRadius: .01,
      maxRebounds: 0,
      pockets: const [
        PracticePocket(id: 'left-middle', center: Vec2(.2, .5), radius: .08),
      ],
    );
    expect(result.pocketed, isFalse);
    expect(result.points.last.x, closeTo(.99, 1e-8));
  });


  test('a pocket before an object ball takes precedence', () {
    final prediction = predictPracticeShot(
      cueCenter: const Vec2(.2, .5),
      direction: const Vec2(1, 0),
      cueRadius: .01,
      objectBalls: const [
        PracticeBall(id: 'behind-pocket', center: Vec2(.6, .5), radius: .01),
      ],
      maxRebounds: 0,
      pockets: const [
        PracticePocket(id: 'middle-pocket', center: Vec2(.4, .5), radius: .08),
      ],
    );
    expect(prediction.hitObjectBall, isFalse);
    expect(prediction.cuePocketed, isTrue);
  });

  test('a tangential graze does not create a zero-direction object path', () {
    final prediction = predictPracticeShot(
      cueCenter: const Vec2(.2, .5),
      direction: const Vec2(1, 0),
      objectBalls: const [
        PracticeBall(id: 'grazed', center: Vec2(.5, .524)),
      ],
      maxRebounds: 0,
    );
    expect(prediction.hitObjectBall, isFalse);
    expect(prediction.cuePath.last.x, closeTo(.988, 1e-8));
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
