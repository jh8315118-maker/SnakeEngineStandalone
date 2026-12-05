import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../engine/trajectory.dart';

class PracticeTrajectoryScreen extends StatefulWidget {
  const PracticeTrajectoryScreen({super.key});
  @override State<PracticeTrajectoryScreen> createState() => _PracticeTrajectoryScreenState();
}
class _PracticeTrajectoryScreenState extends State<PracticeTrajectoryScreen> {
  double angle = 28, x = .28, y = .64, power = .72;
  int rebounds = 2;
  @override Widget build(BuildContext context) {
    final a = angle * math.pi / 180;
    final result = traceRectangularTable(origin: Vec2(x,y), direction: Vec2(math.cos(a),-math.sin(a)), maxRebounds: rebounds);
    return Scaffold(appBar: AppBar(title: const Text('Trajectory Practice')), body: ListView(padding: const EdgeInsets.all(16), children: [
      const Text('OFFLINE PRACTICE TABLE', style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: 1)),
      const SizedBox(height: 10),
      AspectRatio(aspectRatio: 1.72, child: LayoutBuilder(builder: (context, c) => GestureDetector(onTapDown: (d) => setState(() { x=(d.localPosition.dx/c.maxWidth).clamp(.04,.96); y=(d.localPosition.dy/c.maxHeight).clamp(.04,.96); }), child: CustomPaint(painter: _TablePainter(origin: Vec2(x,y), points: result.points, power: power), child: const SizedBox.expand())))),
      _slider('Shot angle', angle, 0, 359, (v)=>setState(()=>angle=v), suffix:'°'),
      _slider('Power preview', power*100, 10, 100, (v)=>setState(()=>power=v/100), suffix:'%'),
      _slider('Cushion rebounds', rebounds.toDouble(), 0, 6, (v)=>setState(()=>rebounds=v.round()), divisions:6),
      Card(child: Padding(padding: const EdgeInsets.all(14), child: Text('Path segments: '+(result.points.length-1).toString()+'     Cushion contacts: '+result.rebounds.toString()))),
      const SizedBox(height: 10),
      const Text('Offline geometry preview. Ball collisions, spin, pockets, and live-game integration are not implemented.', style: TextStyle(color: Colors.white60, fontSize: 12, height: 1.4)),
    ]));
  }
  Widget _slider(String label,double value,double min,double max,ValueChanged<double> changed,{int? divisions,String suffix=''}) => Card(margin: const EdgeInsets.only(top:10),child:Padding(padding: const EdgeInsets.fromLTRB(14,8,14,4),child:Column(children:[Row(children:[Expanded(child:Text(label)),Text(value.round().toString()+suffix,style: const TextStyle(color: Color(0xFF9BEA55)))]),Slider(value:value.clamp(min,max),min:min,max:max,divisions:divisions,onChanged:changed,activeColor:const Color(0xFF7CF000))])));
}
class _TablePainter extends CustomPainter {
  const _TablePainter({required this.origin,required this.points,required this.power});
  final Vec2 origin; final List<Vec2> points; final double power;
  @override void paint(Canvas canvas,Size size) {
    final r=Offset.zero & size;
    canvas.drawRRect(RRect.fromRectAndRadius(r,const Radius.circular(18)),Paint()..shader=const LinearGradient(colors:[Color(0xFF176044),Color(0xFF0B382D)]).createShader(r));
    canvas.drawRRect(RRect.fromRectAndRadius(r.deflate(5),const Radius.circular(14)),Paint()..color=const Color(0xFF795333)..style=PaintingStyle.stroke..strokeWidth=12);
    final hole=Paint()..color=const Color(0xFF06110F);
    for(final p in [const Offset(.035,.06),const Offset(.5,.06),const Offset(.965,.06),const Offset(.035,.94),const Offset(.5,.94),const Offset(.965,.94)]) canvas.drawCircle(Offset(p.dx*size.width,p.dy*size.height),size.shortestSide*.035,hole);
    final pts=points.map((p)=>Offset(p.x*size.width,p.y*size.height)).toList();
    if(pts.length>1){final path=Path()..moveTo(pts.first.dx,pts.first.dy); for(var i=1;i<pts.length;i++) path.lineTo(pts[i].dx,pts[i].dy); canvas.drawPath(path,Paint()..color=const Color(0xFFB7FF62)..strokeWidth=2.2..style=PaintingStyle.stroke); canvas.drawLine(pts.first,Offset.lerp(pts.first,pts.last,power)!,Paint()..color=Colors.white.withValues(alpha:.65)..strokeWidth=1);}
    final b=Offset(origin.x*size.width,origin.y*size.height); canvas.drawCircle(b,size.shortestSide*.027,Paint()..color=const Color(0xFFF4F4E8)); canvas.drawCircle(b,size.shortestSide*.027,Paint()..color=Colors.black..style=PaintingStyle.stroke);
  }
  @override bool shouldRepaint(covariant _TablePainter old)=>true;
}
