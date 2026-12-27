import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';

/// The room as a dance floor, cut from paper: rays in two shades of one colour that snap round on
/// every beat, and a new colour that bursts out from behind the crowd with every bar. The web site
/// draws the same in src/ui/Lights.jsx.
///
/// Fast flashing can cause seizures, so nothing here flashes: the two shades are close, and the big
/// change comes once every two seconds. Keep it that way. With reduced motion nothing moves at all.
class DjLights extends StatefulWidget {
  const DjLights({super.key, required this.theme, required this.playing});
  final int theme;
  final bool playing;

  @override
  State<DjLights> createState() => _DjLightsState();
}

class _DjLightsState extends State<DjLights> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((_) => _frame.value++);
  final _frame = ValueNotifier(0);

  void _run() {
    final moves = widget.playing && !Motion.reduced(context);
    if (moves != _ticker.isActive) moves ? _ticker.start() : _ticker.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(DjLights old) {
    super.didUpdateWidget(old);
    _run();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _LightsPainter(widget.theme, _frame, moves: widget.playing && !Motion.reduced(context)),
      ),
    ),
  );
}

class _LightsPainter extends CustomPainter {
  _LightsPainter(this.theme, Listenable frame, {required this.moves}) : super(repaint: frame);
  final int theme;
  final bool moves;

  static const _rays = 13;

  /// The same "random" number for the same i, a little like an unsteady hand.
  static double _rough(int i, int drawing) {
    final v = math.sin(i * 12.9898 + drawing * 78.233) * 43758.5453;
    return v - v.floorToDouble() - 0.5;
  }

  void _burst(Canvas canvas, Offset center, double reach, Color paper, double turn, int drawing) {
    canvas.drawPaint(Paint()..color = paper);
    final shade = Paint()..color = Color.lerp(paper, C.ink, 0.13)!;
    const step = math.pi / _rays;
    Offset at(int edge) {
      final a = (turn + edge) * step + _rough(edge % (_rays * 2), drawing) * 0.035;
      return center + Offset(math.cos(a), math.sin(a)) * reach;
    }

    final path = Path();
    for (var i = 0; i < _rays; i++) {
      path.addPolygon([center, at(i * 2), at(i * 2 + 1)], true);
    }
    canvas.drawPath(path, shade);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The characters dance to the same clock, 120 beats a minute.
    final beats = moves ? Cast.clock().microsecondsSinceEpoch / 5e5 : 4.0;
    final inBar = beats % 4;
    final bar = moves ? beats ~/ 4 % 5 : 0;
    final drawing = moves ? (beats * 2).floor() % 3 : 0;
    // Hits the beat fast, then holds still until the next one.
    final turn = (beats.floor() + Curves.easeOutBack.transform(math.min(1, beats % 1 / 0.35))) % (_rays * 2);
    final wide = size.width > size.height && size.width > 640;
    final center = wide
        ? Offset((size.width - math.min(400, size.width * 0.4)) / 2, size.height * 0.9)
        : Offset(size.width / 2, size.height * 0.56);
    final reach = size.longestSide * 1.3;
    canvas.clipRect(Offset.zero & size);

    final grown = moves ? math.min(1.0, inBar / 1.1) : 1.0;
    if (grown < 1) {
      _burst(canvas, center, reach, C.paints[(theme + bar + 4) % 5], turn, drawing);
      final radius = Curves.easeInCubic.transform(grown) * reach * 0.95 + 20;
      final edge = Path()
        ..addPolygon([
          for (var i = 0; i < 36; i++)
            center + Offset(math.cos(i * math.pi / 18), math.sin(i * math.pi / 18)) * radius * (1 + _rough(i, drawing) * 0.07),
        ], true);
      canvas.drawPath(
        edge,
        Paint()
          ..color = C.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 12
          ..strokeJoin = StrokeJoin.round,
      );
      canvas.clipPath(edge);
    }
    _burst(canvas, center, reach, C.paints[(theme + bar) % 5], turn, drawing);
  }

  @override
  bool shouldRepaint(_LightsPainter old) => old.theme != theme || old.moves != moves;
}
