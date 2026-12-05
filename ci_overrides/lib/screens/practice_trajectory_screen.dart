import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../engine/trajectory.dart';

class PracticeTrajectoryScreen extends StatefulWidget {
  const PracticeTrajectoryScreen({super.key});
  @override
  State<PracticeTrajectoryScreen> createState() => _PracticeTrajectoryScreenState();
}

class _PracticeTrajectoryScreenState extends State<PracticeTrajectoryScreen> {
  double angle = 34, x = .28, y = .64, power = .72;
  int rebounds = 2;

  static const _objectBall = PracticeBall(id: 'Object ball 1', center: Vec2(.67, .38));

  @override
  Widget build(BuildContext context) {
    final radians = angle * math.pi / 180;
    final prediction = predictPracticeShot(
      cueCenter: Vec2(x, y),
      direction: Vec2(math.cos(radians), -math.sin(radians)),
      objectBalls: const [_objectBall],
      maxRebounds: rebounds,
    );
    final hitLabel = prediction.hitObjectBall
        ? 'First contact: ' + prediction.targetBallId!
        : 'No object-ball contact before the cushion';
    var summary = 'Cue path segments: ' + (prediction.cuePath.length - 1).toString() +
        '  ·  Cue rebounds: ' + prediction.cueRebounds.toString();
    if (prediction.hitObjectBall) {
      summary += '\nObject-ball path segments: ' + (prediction.objectPath.length - 1).toString() +
          '  ·  Object rebounds: ' + prediction.objectRebounds.toString();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Trajectory Practice')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('OFFLINE PRACTICE TABLE',
              style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
          const SizedBox(height: 10),
          AspectRatio(
            aspectRatio: 1.72,
            child: LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                onTapDown: (details) => setState(() {
                  x = (details.localPosition.dx / constraints.maxWidth).clamp(.04, .96);
                  y = (details.localPosition.dy / constraints.maxHeight).clamp(.04, .96);
                }),
                child: CustomPaint(
                  painter: _TablePainter(
                    cueCenter: Vec2(x, y),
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
          _slider('Power preview', power * 100, 10, 100, (v) => setState(() => power = v / 100), suffix: '%'),
          _slider('Cushion rebounds', rebounds.toDouble(), 0, 6,
              (v) => setState(() => rebounds = v.round()), divisions: 6),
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
            'Clean-room practice prediction using circle contact and ideal equal-mass collision geometry. It does not model spin, throw, cloth friction, pockets, or game-specific rules, and it does not read or control another app.',
            style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    );
  }

  Widget _slider(String label, double value, double min, double max,
      ValueChanged<double> changed, {int? divisions, String suffix = ''}) {
    return Card(
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
        child: Column(
          children: [
            Row(children: [
              Expanded(child: Text(label)),
              Text(value.round().toString() + suffix,
                  style: const TextStyle(color: Color(0xFF9BEA55))),
            ]),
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

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(18)),
      Paint()..shader = const LinearGradient(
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
    for (final p in [
      const Offset(.035, .06), const Offset(.5, .06), const Offset(.965, .06),
      const Offset(.035, .94), const Offset(.5, .94), const Offset(.965, .94),
    ]) {
      canvas.drawCircle(
        Offset(p.dx * size.width, p.dy * size.height),
        size.shortestSide * .035,
        pocketPaint,
      );
    }

    void drawPolyline(List<Vec2> points, Color color, double width) {
      if (points.length < 2) return;
      final offsets = points.map((p) => Offset(p.x * size.width, p.y * size.height)).toList();
      final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
      for (var i = 1; i < offsets.length; i++) {
        path.lineTo(offsets[i].dx, offsets[i].dy);
      }
      canvas.drawPath(path, Paint()
        ..color = color
        ..strokeWidth = width
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round);
    }

    drawPolyline(cuePath, const Color(0xFFB7FF62), 2.4);
    drawPolyline(objectPath, const Color(0xFF63D8FF), 2.4);

    if (cuePath.length > 1) {
      final first = Offset(cuePath.first.x * size.width, cuePath.first.y * size.height);
      final last = Offset(cuePath.last.x * size.width, cuePath.last.y * size.height);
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
        Offset(ghostBall!.x * size.width, ghostBall!.y * size.height),
        size.shortestSide * .027,
        Paint()
          ..color = const Color(0xFFFFE16B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }

    final objectOffset = Offset(objectBall.center.x * size.width, objectBall.center.y * size.height);
    final objectRadius = size.shortestSide * objectBall.radius * 2.25;
    canvas.drawCircle(objectOffset, objectRadius, Paint()..color = const Color(0xFFEF9C43));
    canvas.drawCircle(objectOffset, objectRadius,
        Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 1);

    final cueOffset = Offset(cueCenter.x * size.width, cueCenter.y * size.height);
    canvas.drawCircle(cueOffset, size.shortestSide * .027,
        Paint()..color = const Color(0xFFF4F4E8));
    canvas.drawCircle(cueOffset, size.shortestSide * .027,
        Paint()..color = Colors.black..style = PaintingStyle.stroke..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant _TablePainter oldDelegate) => true;
}
