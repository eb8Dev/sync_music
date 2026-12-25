import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sync_music/brand/brand.dart';

enum LoopMood {
  /// Turning slowly.
  idle,

  /// Spinning while we work on it.
  busy,

  /// Closed ring, at rest.
  synced,
}

/// The loop from the icon, alive. Two arrows chase each other and close into a ring once everyone
/// is in sync. It has weight: mood changes and [kick]s push it, friction slows it.
///
/// This is the app's one signature animation, kept behind this small interface so a Rive file could
/// replace the painter without touching any screen.
class SyncLoop extends StatefulWidget {
  const SyncLoop({
    super.key,
    required this.size,
    this.mood = LoopMood.idle,
    this.kick = 0,
    this.stroke,
    this.a = C.pink,
    this.b = C.blue,
    this.closed = C.lime,
    this.child,
  });

  final double size;
  final LoopMood mood;

  /// Change this number to give the loop a push, for example when someone joins.
  final int kick;
  final double? stroke;
  final Color a, b, closed;
  final Widget? child;

  @override
  State<SyncLoop> createState() => _SyncLoopState();
}

class LoopPhysics extends ChangeNotifier {
  LoopPhysics({this.closure = 0});
  double angle = -0.5, velocity = 0;

  /// 0 is open arrows, 1 is a closed ring.
  double closure;
  double _closureSpeed = 0;

  static double cruise(LoopMood m) => switch (m) {
    LoopMood.idle => 0.35,
    LoopMood.busy => 5.2,
    LoopMood.synced => 0,
  };

  void push(double amount) => velocity += amount;

  /// Moves one frame forward. Returns false once nothing is moving any more.
  bool step(double dt, LoopMood mood) {
    velocity += (cruise(mood) - velocity) * (1 - math.exp(-dt * 3.2));
    angle = (angle + velocity * dt) % (2 * math.pi);
    final target = mood == LoopMood.synced ? 1.0 : 0.0;
    _closureSpeed += ((target - closure) * 170 - _closureSpeed * 15) * dt;
    closure += _closureSpeed * dt;
    final resting = mood == LoopMood.synced && velocity.abs() < 0.01 && (closure - 1).abs() < 0.002 && _closureSpeed.abs() < 0.01;
    if (resting) closure = 1;
    notifyListeners();
    return !resting;
  }
}

class _SyncLoopState extends State<SyncLoop> with SingleTickerProviderStateMixin {
  late final LoopPhysics _physics = LoopPhysics(closure: widget.mood == LoopMood.synced ? 1 : 0);
  late final Ticker _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  Duration _last = Duration.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(SyncLoop old) {
    super.didUpdateWidget(old);
    if (widget.kick != old.kick) _physics.push(9);
    if (widget.kick != old.kick || widget.mood != old.mood) _run();
  }

  void _run() {
    if (Motion.reduced(context)) {
      _ticker.stop();
      _physics.closure = widget.mood == LoopMood.synced ? 1 : 0;
      return;
    }
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    // Cap the step so a dropped frame can't fling the springs.
    final dt = math.min((now - _last).inMicroseconds / 1e6, 1 / 30);
    _last = now;
    if (!_physics.step(dt, widget.mood)) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _physics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(widget.size),
      painter: LoopPainter(_physics, stroke: widget.stroke ?? widget.size * 0.1, a: widget.a, b: widget.b, closed: widget.closed),
      child: SizedBox.square(
        dimension: widget.size,
        child: Center(child: widget.child),
      ),
    ),
  );
}

class LoopPainter extends CustomPainter {
  LoopPainter(this.physics, {required this.stroke, required this.a, required this.b, required this.closed}) : super(repaint: physics);
  final LoopPhysics physics;
  final double stroke;
  final Color a, b, closed;

  @override
  void paint(Canvas canvas, Size size) {
    final closure = physics.closure.clamp(0.0, 1.15);
    final t = closure.clamp(0.0, 1.0);
    final head = stroke * 2.1 * (1 - t); // arrowheads fold away as the ring closes
    final radius = size.width / 2 - math.max(head, stroke) / 2 - 1;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final gap = (stroke * 1.9 / radius) * (1 - t);
    final reach = head * 0.9 / radius;

    for (final (start, color) in [(physics.angle, a), (physics.angle + math.pi, b)]) {
      final paint = Paint()
        ..color = Color.lerp(color, closed, Curves.easeOut.transform(t))!
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      final sweep = math.pi - gap - reach + (t == 1 ? 0.03 : 0);
      canvas.drawArc(rect, start, sweep, false, paint);
      if (head < 0.5) continue;
      final end = start + sweep;
      // Tucked slightly under the arc so no seam shows between them.
      final tuck = Offset(math.sin(end), -math.cos(end)) * math.min(1.5, stroke * 0.1);
      final base = center + Offset(math.cos(end), math.sin(end)) * radius + tuck;
      final out = Offset(math.cos(end), math.sin(end)) * (head / 2);
      final along = Offset(-math.sin(end), math.cos(end)) * (head * 0.95);
      canvas.drawPath(
        Path()
          ..moveTo(base.dx + out.dx, base.dy + out.dy)
          ..lineTo(base.dx + along.dx, base.dy + along.dy)
          ..lineTo(base.dx - out.dx, base.dy - out.dy)
          ..close(),
        Paint()..color = paint.color,
      );
    }
  }

  @override
  bool shouldRepaint(LoopPainter old) => old.stroke != stroke || old.a != a || old.b != b || old.closed != closed;
}
