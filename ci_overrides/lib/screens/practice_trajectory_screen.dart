import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/trajectory.dart';

const double _tableAspect = 1.72;

class PracticeTrajectoryScreen extends StatefulWidget {
  const PracticeTrajectoryScreen({super.key});

  @override
  State<PracticeTrajectoryScreen> createState() => _PracticeTrajectoryScreenState();
}

class _PracticeTrajectoryScreenState extends State<PracticeTrajectoryScreen> {
  double angle = 34, x = .28, y = .64, power = .72;
  int rebounds = 2;

  static const _bounds = TableBounds(right: _tableAspect, bottom: 1);
  static const _ballRadius = .027;
  static const _objectBall = PracticeBall(
    id: 'Object ball 1',
    center: Vec2(.67 * _tableAspect, .38),
    radius: _ballRadius,
  );
  static const _pockets = <PracticePocket>[
    PracticePocket(id: 'top-left', center: Vec2(.06, .06), radius: .062),
    PracticePocket(id: 'top-middle', center: Vec2(.86, .06), radius: .062),
    PracticePocket(id: 'top-right', center: Vec2(1.66, .06), radius: .062),
    PracticePocket(id: 'bottom-left', center: Vec2(.06, .94), radius: .062),
    PracticePocket(id: 'bottom-middle', center: Vec2(.86, .94), radius: .062),
    PracticePocket(id: 'bottom-right', center: Vec2(1.66, .94), radius: .062),
  ];

  @override
  Widget build(BuildContext context) {
    final radians = angle * math.pi / 180;
    final prediction = predictPracticeShot(
      cueCenter: Vec2(x * _tableAspect, y),
      direction: Vec2(math.cos(radians), -math.sin(radians)),
      objectBalls: const [_objectBall],
      bounds: _bounds,
      cueRadius: _ballRadius,
      maxRebounds: rebounds,
      pockets: _pockets,
    );

    final hitLabel = prediction.hitObjectBall
        ? 'First contact: ${prediction.targetBallId!}'
        : 'No object-ball contact before the cushion';
    var summary = 'Cue path segments: ${prediction.cuePath.length - 1}'
        '  ·  Cue rebounds: ${prediction.cueRebounds}';
    if (prediction.hitObjectBall) {
      summary += '\\nObject-ball path segments: ${prediction.objectPath.length - 1}'
          '  ·  Object rebounds: ${prediction.objectRebounds}';
      if (prediction.objectPocketed) summary += '  ·  Pocketed';
    }
    if (prediction.cuePocketed) summary += '\\nCue ball enters a pocket';

    return Scaffold(
      appBar: AppBar(title: const Text('Trajectory Practice')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'OFFLINE PRACTICE TABLE',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1),
          ),
          const SizedBox(height: 10),
          AspectRatio(
            aspectRatio: _tableAspect,
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                onTapDown: (details) => setState(() {
                  x = (details.localPosition.dx / constraints.maxWidth).clamp(.04, .96);
                  y = (details.localPosition.dy / constraints.maxHeight).clamp(.04, .96);
                }),
                child: CustomPaint(
                  painter: _TablePainter(
                    cueCenter: Vec2(x * _tableAspect, y),
                    objectBall: _objectBall,
                    cuePath: prediction.cuePath,
                    objectPath: prediction.objectPath,
                    ghostBall: prediction.ghostBallCenter,
                    power: power,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ),
          _slider('Shot angle', angle, 0, 359, (v) => setState(() => angle = v), suffix: '°'),
          _slider(
            'Power preview',
            power * 100,
            10,
            100,
            (v) => setState(() => power = v / 100),
            suffix: '%',
          ),
          _slider(
            'Cushion rebounds',
            rebounds.toDouble(),
            0,
            6,
            (v) => setState(() => rebounds = v.round()),
            divisions: 6,
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(hitLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  Text(summary),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Clean-room offline billiards geometry with first-contact prediction, '
            'cushion reflections, and six pocket openings. Spin, throw, cloth friction, '
            'game-specific rules, live-game recognition, and in-game control are not included.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> changed, {
    int? divisions,
    String suffix = '',
  }) {
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(child: Text(label)),
                Text(
                  value.round().toString() + suffix,
                  style: const TextStyle(color: Color(0xFF9BEA55)),
                ),
              ],
            ),
            Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              divisions: divisions,
              onChanged: changed,
              activeColor: const Color(0xFF7CF000),
            ),
          ],
        ),
      ),
    );
  }
}

class _TablePainter extends CustomPainter {
  const _TablePainter({
    required this.cueCenter,
    required this.objectBall,
    required this.cuePath,
    required this.objectPath,
    required this.ghostBall,
    required this.power,
  });

  final Vec2 cueCenter;
  final PracticeBall objectBall;
  final List<Vec2> cuePath;
  final List<Vec2> objectPath;
  final Vec2? ghostBall;
  final double power;

  Offset _screen(Vec2 point, Size size) =>
      Offset((point.x / _tableAspect) * size.width, point.y * size.height);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFF176044), Color(0xFF0B382D)],
        ).createShader(rect),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect.deflate(5), const Radius.circular(14)),
      Paint()
        ..color = const Color(0xFF795333)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12,
    );

    final pocketPaint = Paint()..color = const Color(0xFF06110F);
    for (final p in const [
      Offset(.035, .06), Offset(.5, .06), Offset(.965, .06),
      Offset(.035, .94), Offset(.5, .94), Offset(.965, .94),
    ]) {
      canvas.drawCircle(
        Offset(p.dx * size.width, p.dy * size.height),
        size.shortestSide * .035,
        pocketPaint,
      );
    }

    void drawPolyline(List<Vec2> points, Color color, double width) {
      if (points.length < 2) return;
      final offsets = points.map((point) => _screen(point, size)).toList();
      final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (var i = 1; i < offsets.length; i++) {
        path.lineTo(offsets[i].dx, offsets[i].dy);
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..strokeWidth = width
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
    }

    drawPolyline(cuePath, const Color(0xFFB7FF62), 2.4);
    drawPolyline(objectPath, const Color(0xFF63D8FF), 2.4);

    if (cuePath.length > 1) {
      final first = _screen(cuePath.first, size);
      final last = _screen(cuePath.last, size);
      canvas.drawLine(
        first,
        Offset.lerp(first, last, power)!,
        Paint()
          ..color = Colors.white.withValues(alpha: .72)
          ..strokeWidth = 1.1,
      );
    }

    if (ghostBall != null) {
      canvas.drawCircle(
        _screen(ghostBall!, size),
        size.shortestSide * _ballRadius,
        Paint()
          ..color = const Color(0xFFFFE16B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    final objectOffset = _screen(objectBall.center, size);
    final objectRadius = size.shortestSide * objectBall.radius;
    canvas.drawCircle(objectOffset, objectRadius, Paint()..color = const Color(0xFFEF9C43));
    canvas.drawCircle(
      objectOffset,
      objectRadius,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );

    final cueOffset = _screen(cueCenter, size);
    canvas.drawCircle(
      cueOffset,
      size.shortestSide * _ballRadius,
      Paint()..color = const Color(0xFFF4F4E8),
    );
    canvas.drawCircle(
      cueOffset,
      size.shortestSide * _ballRadius,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _TablePainter oldDelegate) => true;
}
