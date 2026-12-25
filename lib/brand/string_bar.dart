import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sync_music/brand/brand.dart';

/// The progress bar is a guitar string. It hums while music plays, goes still on pause, and every
/// reaction in the party plucks it.
class StringBar extends StatefulWidget {
  const StringBar({
    super.key,
    required this.position,
    required this.duration,
    required this.playing,
    required this.plucks,
    this.onSeek,
    this.color = C.ink,
  });

  /// Read on every frame, so the string moves smoothly between player updates.
  final Duration Function() position;
  final Duration? duration;
  final bool playing;
  final Stream<Object?> plucks;
  final ValueChanged<Duration>? onSeek;
  final Color color;

  @override
  State<StringBar> createState() => _StringBarState();
}

class _StringModel extends ChangeNotifier {
  double hum = 0, time = 0, progress = 0;
  final List<double> plucks = []; // when each one started
  void changed() => notifyListeners();
}

class _StringBarState extends State<StringBar> with SingleTickerProviderStateMixin {
  final _model = _StringModel();
  late final Ticker _ticker;
  late StreamSubscription<Object?> _sub;
  Duration _last = Duration.zero;
  double? _drag;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _sub = widget.plucks.listen(_pluck);
    _start();
  }

  @override
  void didUpdateWidget(StringBar old) {
    super.didUpdateWidget(old);
    if (old.plucks != widget.plucks) {
      _sub.cancel();
      _sub = widget.plucks.listen(_pluck);
    }
    _start();
  }

  void _pluck(Object? _) {
    if (_model.plucks.length < 6) _model.plucks.add(_model.time);
    _start();
  }

  void _start() {
    if (_ticker.isActive) return;
    _last = Duration.zero;
    _ticker.start();
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 1 / 30);
    _last = now;
    final still = Motion.reduced(context);
    _model.time += dt;
    final target = widget.playing && !still && _drag == null ? 1.0 : 0.0;
    _model.hum += (target - _model.hum) * (1 - math.exp(-dt * 6));
    _model.plucks.removeWhere((t) => still || _model.time - t > 1.4);
    final total = widget.duration?.inMilliseconds ?? 0;
    _model.progress = _drag ?? (total == 0 ? 0 : (widget.position().inMilliseconds / total).clamp(0, 1));
    _model.changed();
    if (!widget.playing && _drag == null && _model.hum < 0.005 && _model.plucks.isEmpty) _ticker.stop();
  }

  void _dragTo(double x, double width) {
    _drag = (x / width).clamp(0, 1);
    _start();
  }

  void _drop() {
    final total = widget.duration;
    if (_drag != null && total != null) {
      HapticFeedback.selectionClick();
      widget.onSeek?.call(total * _drag!);
    }
    // Hold the new spot briefly, until the server confirms it.
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      _drag = null;
      if (mounted) _start();
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    _ticker.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.duration;
    final canSeek = widget.onSeek != null && total != null;
    void step(int seconds) {
      final next = widget.position() + Duration(seconds: seconds);
      widget.onSeek!(next < Duration.zero ? Duration.zero : (next > total! ? total : next));
    }

    return LayoutBuilder(
      builder: (context, box) => Semantics(
        slider: canSeek,
        label: 'Song position',
        value: '${widget.position().inSeconds} seconds',
        increasedValue: canSeek ? 'Forward 10 seconds' : null,
        decreasedValue: canSeek ? 'Back 10 seconds' : null,
        onIncrease: canSeek ? () => step(10) : null,
        onDecrease: canSeek ? () => step(-10) : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: canSeek ? (d) => _dragTo(d.localPosition.dx, box.maxWidth) : null,
          onTapUp: canSeek ? (_) => _drop() : null,
          onHorizontalDragUpdate: canSeek ? (d) => _dragTo(d.localPosition.dx, box.maxWidth) : null,
          onHorizontalDragEnd: canSeek ? (_) => _drop() : null,
          child: RepaintBoundary(
            child: CustomPaint(size: Size(box.maxWidth, 40), painter: _StringPainter(_model, widget.color, canSeek)),
          ),
        ),
      ),
    );
  }
}

class _StringPainter extends CustomPainter {
  _StringPainter(this.m, this.color, this.canSeek) : super(repaint: m);
  final _StringModel m;
  final Color color;
  final bool canSeek;

  @override
  void paint(Canvas canvas, Size size) {
    final mid = size.height / 2;
    final head = size.width * m.progress;
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;
    canvas.drawLine(
      Offset(head, mid),
      Offset(size.width - 2, mid),
      Paint()
        ..color = color.withValues(alpha: 0.28)
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 3.5,
    );

    double y(double x) {
      // Both ends are tied down, so the swing fades out near them.
      final tied = math.min(1.0, math.min(x, head - x) / 26);
      if (tied <= 0) return mid;
      var swing = math.sin(x * 0.11 - m.time * 5) * 3.2 * m.hum;
      for (final start in m.plucks) {
        final age = m.time - start;
        final front = head - age * 420; // the wave runs back from the playhead
        final near = math.exp(-math.pow((x - front) / 46, 2).toDouble());
        swing += math.sin((x - front) * 0.16) * 11 * near * math.exp(-age * 1.8);
      }
      return mid + swing * tied;
    }

    final path = Path()..moveTo(2, mid);
    for (var x = 2.0; x < head; x += 3) {
      path.lineTo(x, y(x));
    }
    path.lineTo(math.max(2, head), mid);
    canvas.drawPath(path, line);
    canvas.drawOval(
      Rect.fromCenter(center: Offset(head.clamp(7, size.width - 7), mid), width: canSeek ? 20 : 12, height: canSeek ? 15 : 12),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_StringPainter old) => old.color != color || old.canSeek != canSeek;
}
