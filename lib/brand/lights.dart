import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';

/// The room as a dance floor: beams swing, the paint changes every bar and a soft flash marks the
/// first beat. The web site draws the same in src/ui/Lights.jsx.
///
/// Fast flashing can cause seizures, so there is one flash every two seconds and it stays faint.
/// Keep it well under three a second. With reduced motion nothing moves at all.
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

  @override
  void paint(Canvas canvas, Size size) {
    // The characters dance to the same clock, 120 beats a minute.
    final beats = moves ? Cast.clock().microsecondsSinceEpoch / 5e5 : 1.0;
    final beat = beats % 1, inBar = beats % 4;
    final bar = moves ? beats ~/ 4 % 5 : 0;
    Color paintAt(int i) => C.paints[(theme + i) % 5];
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(moves ? Color.lerp(paintAt(bar + 4), paintAt(bar), (inBar / 0.6).clamp(0, 1))! : paintAt(0), BlendMode.src);

    final reach = size.height * 1.15, glow = moves ? 0.42 + 0.16 * math.exp(-beat * 4) : 0.42;
    for (var i = 0; i < 5; i++) {
      final angle = math.sin(beats * math.pi / 4 + i * 1.3) * 0.55;
      final path = Path()
        ..moveTo(-5, 0)
        ..lineTo(5, 0)
        ..lineTo(size.shortestSide * 0.17, reach)
        ..lineTo(-size.shortestSide * 0.17, reach)
        ..close();
      canvas
        ..save()
        ..translate(size.width * (0.1 + 0.2 * i), -12)
        ..rotate(angle)
        ..drawPath(
          path,
          Paint()..color = (i.isEven ? C.text : paintAt(bar + 1 + i ~/ 2 * 2)).withValues(alpha: i.isEven ? glow * 0.6 : glow),
        )
        ..restore();
    }
    // Spots from the mirror ball, drifting around the room.
    final spot = Paint()..color = C.text.withValues(alpha: 0.4);
    for (var i = 0; i < 26; i++) {
      final x = (i * 0.381966 + beats * (0.012 + 0.004 * (i % 3))) % 1.1 - 0.05;
      final y = (i * 0.618034 + 0.03 * math.sin(beats * 0.4 + i)) % 1;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x * size.width, y * size.height), width: 9.0 + i % 4 * 3, height: 7.0 + i % 4 * 2),
        spot,
      );
    }
    if (moves) canvas.drawColor(Colors.white.withValues(alpha: 0.32 * math.exp(-inBar * 3.2)), BlendMode.srcOver);
  }

  @override
  bool shouldRepaint(_LightsPainter old) => old.theme != theme || old.moves != moves;
}
