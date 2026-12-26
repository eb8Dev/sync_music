import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/brand.dart';

/// Stickers thrown by the crowd. One ticker and one painter for all of them, so fifty at once stay
/// smooth. Place it over the room's lower half only: nothing may cover the YouTube player.
class ReactionField extends StatefulWidget {
  const ReactionField({super.key, required this.stream});
  final Stream<String> stream;

  @override
  State<ReactionField> createState() => _ReactionFieldState();
}

class _Emoji {
  _Emoji(this.sticker, this.painter, this.x, this.sway, this.speed, this.tilt);

  /// Our own drawing, or else the phone's emoji.
  final String? sticker;
  final TextPainter? painter;
  final double x, sway, speed, tilt;
  double age = 0;
}

class _ReactionFieldState extends State<ReactionField> with SingleTickerProviderStateMixin {
  final _random = Cast.random;
  final _live = <_Emoji>[];
  final _cache = <String, TextPainter>{};
  final _repaint = ValueNotifier(0);
  late final Ticker _ticker;
  late final StreamSubscription<String> _sub;
  Duration _last = Duration.zero;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    _sub = widget.stream.listen(_throw);
  }

  void _throw(String emoji) {
    if (!mounted || _live.length >= 50) return;
    if (_cache.length > 30) _cache.clear();
    final sticker = Cast.stickers[emoji];
    final painter = sticker != null
        ? null
        : _cache[emoji] ??= (TextPainter(
            text: TextSpan(text: emoji, style: T.emoji(38)),
            textDirection: TextDirection.ltr,
          )..layout());
    _live.add(
      _Emoji(
        sticker,
        painter,
        0.1 + _random.nextDouble() * 0.8,
        12 + _random.nextDouble() * 22,
        0.75 + _random.nextDouble() * 0.5,
        (_random.nextDouble() - 0.5) * 0.7,
      ),
    );
    if (!_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _tick(Duration now) {
    final dt = math.min((now - _last).inMicroseconds / 1e6, 1 / 30);
    _last = now;
    for (final e in _live) {
      e.age += dt * e.speed / 1.9;
    }
    _live.removeWhere((e) => e.age >= 1);
    if (_live.isEmpty) _ticker.stop();
    _repaint.value++;
  }

  @override
  void dispose() {
    _sub.cancel();
    _ticker.dispose();
    _repaint.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
            size: Size.infinite,
            painter: _FieldPainter(_live, _repaint, still: Motion.reduced(context)),
          ),
        ),
      ),
    ),
  );
}

class _FieldPainter extends CustomPainter {
  static const _size = 80.0;

  _FieldPainter(this.live, Listenable repaint, {required this.still}) : super(repaint: repaint);
  final List<_Emoji> live;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    for (final e in live) {
      final rise = still ? 0.35 : Curves.easeOutQuad.transform(e.age);
      // Pops up past full size and settles, then shrinks away at the top.
      final pop = 1 - math.exp(-e.age * 26) * math.cos(e.age * 34);
      final fade = e.age > 0.75 ? (1 - e.age) / 0.25 : 1.0;
      final scale = pop * (0.55 + 0.45 * fade);
      if (scale <= 0) continue;
      canvas.save();
      canvas.translate(
        size.width * e.x + (still ? 0 : math.sin(e.age * 7 + e.tilt * 9) * e.sway * e.age),
        size.height - 24 - rise * (size.height - 40),
      );
      canvas.rotate(still ? 0 : e.tilt * math.sin(e.age * 6));
      canvas.scale(scale);
      if (e.sticker case final name?) {
        canvas.translate(-_size / 2, -_size / 2);
        Cast.draw(canvas, name, width: _size, clip: 'Loop', at: still ? 0.4 : e.age * 1.9 / e.speed);
      } else if (e.painter case final text?) {
        text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FieldPainter old) => true;
}
