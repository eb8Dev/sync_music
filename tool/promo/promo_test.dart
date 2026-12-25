// Draws the social videos and pictures with the app's own characters, type and tune.
//   tool/promo/make.sh [name]
// writes to ~/Documents/sync-music-launch. Needs ffmpeg.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/core/beat.dart';

const w = 360.0, h = 640.0;
late ui.Image icon;

double _in(double t, double at, [double length = 0.45]) => Motion.enter.transform(((t - at) / length).clamp(0, 1));
double _pop(double t, double at, [double length = 0.5]) => t < at ? 0 : Curves.easeOutBack.transform(((t - at) / length).clamp(0, 1));

/// Nudges things on every beat. The tune is 120 beats a minute.
double _beat(double t) => math.pow(1 - (t * 2) % 1, 3).toDouble();

final _texts = <String, TextPainter>{};
TextPainter _text(String s, TextStyle style, double width, TextAlign align) => _texts.putIfAbsent(
  '$s|${style.fontSize}|${style.color}|${style.fontVariations}|$width|$align',
  () => TextPainter(
    text: TextSpan(text: s, style: style),
    textDirection: TextDirection.ltr,
    textAlign: align,
  )..layout(minWidth: width, maxWidth: width),
);

/// The size at which none of our own lines has to wrap.
final _fits = <String, double>{};
double _fit(String s, double size, double wide, double width) => _fits.putIfAbsent('$s|$size|$wide|$width', () {
  final natural = TextPainter(
    text: TextSpan(
      text: s,
      style: T.display(size, width: wide),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  return natural.width <= width ? size : size * width / natural.width * 0.995;
});

/// Words slide up into place at [at] and, if told, leave at [until].
void say(
  Canvas c,
  double t,
  String s,
  double y, {
  double at = 0,
  double until = 999,
  double size = 38,
  double wide = 108,
  Color color = C.ink,
  bool body = false,
  TextAlign align = TextAlign.left,
  double x = 26,
  double width = 312,
}) {
  final p = _in(t, at) * (1 - _in(t, until, 0.25));
  if (p <= 0) return;
  final text = _text(
    s,
    body ? T.body(size, weight: 700, color: color, height: 1.25) : T.display(_fit(s, size, wide, width), width: wide, color: color),
    width,
    align,
  );
  c
    ..save()
    ..clipRect(Rect.fromLTWH(0, y - 8, w, text.height + 16));
  text.paint(c, Offset(x, y + (1 - p) * (text.height + 16)));
  c.restore();
}

void who(Canvas c, String name, double x, double y, double size, double t, {String clip = 'Dancing', double jump = 9, double scale = 1}) {
  if (scale <= 0) return;
  final duo = name == 'Duo';
  final s = size * scale;
  c
    ..save()
    ..translate(x - s / 2, y - s * (duo ? 310 / 480 : 196 / 240));
  Cast.draw(c, name, width: s, clip: clip, at: t, sinceJump: jump);
  c.restore();
}

/// A new colour floods in from [from].
void flood(Canvas c, double t, double at, Color color, Offset from, void Function() draw) {
  if (t < at) return;
  final r = _in(t, at, 0.5) * 860;
  c
    ..save()
    ..clipPath(Path()..addOval(Rect.fromCircle(center: from, radius: r)))
    ..drawColor(color, BlendMode.src);
  draw();
  c.restore();
}

void box(Canvas c, Rect r, Color color, [double radius = 24]) =>
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), Paint()..color = color);

void ring(Canvas c, Offset at, double radius, double stroke, double t, {Color a = C.ink, Color b = C.text, double close = 0}) {
  final head = stroke * 2.1 * (1 - close), gap = (stroke * 1.9 / radius) * (1 - close), reach = head * 0.9 / radius;
  for (final (start, color) in [(t * 0.8 - 0.6, a), (t * 0.8 - 0.6 + math.pi, b)]) {
    final paint = Paint()
      ..color = Color.lerp(color, a, close)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;
    final sweep = math.pi - gap - reach + (close == 1 ? 0.03 : 0);
    c.drawArc(Rect.fromCircle(center: at, radius: radius), start, sweep, false, paint);
    if (head < 0.5) continue;
    final end = start + sweep - 0.01, o = Offset(math.cos(end), math.sin(end)), base = at + o * radius;
    c.drawPath(
      Path()..addPolygon([base + o * (head / 2), base + Offset(-o.dy, o.dx) * (head * 0.95), base - o * (head / 2)], true),
      Paint()..color = paint.color,
    );
  }
}

void confetti(Canvas c, double t, Color behind, {double at = 0, int count = 60}) {
  if (t < at) return;
  final colors = [...C.paints, C.text]..remove(behind);
  for (var i = 0; i < count; i++) {
    final speed = 90 + (i * 23.7) % 80;
    final y = -40 - (i * 97.3) % 500 + (t - at) * speed * 2.2;
    if (y > h + 20) continue;
    c
      ..save()
      ..translate((i * 83.0) % 360 + math.sin(t * 2 + i) * 14, y)
      ..rotate(t * (1 + i % 3) + i)
      ..scale(1, math.cos(t * 5 + i).abs() * 0.8 + 0.2);
    box(c, const Rect.fromLTWH(-5, -7, 10, 14), colors[i % colors.length], 3);
    c.restore();
  }
}

/// The moving song line from the app.
void string(Canvas c, double x, double y, double width, double at, double t, Color color) {
  final path = Path()..moveTo(x, y);
  final end = width * at;
  for (var i = 0.0; i <= end; i += 2) {
    path.lineTo(x + i, y + math.sin(i / 11 + t * 7) * 4 * math.sin(math.pi * i / math.max(end, 1)));
  }
  final p = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4
    ..strokeCap = StrokeCap.round;
  c
    ..drawLine(
      Offset(x + end, y),
      Offset(x + width, y),
      Paint()
        ..color = color.withValues(alpha: 0.25)
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round,
    )
    ..drawPath(path, p)
    ..drawCircle(Offset(x + end, y), 8, Paint()..color = color);
}

/// How every video ends.
void outro(
  Canvas c,
  double t,
  double at,
  Color color, {
  String line = 'Same song.\nSame second.',
  List<String> crowd = const ['Tiger', 'Mango', 'Disco', 'Beat'],
}) {
  flood(c, t, at, color, const Offset(180, 620), () {
    say(c, t, line, 118, at: at + 0.15, size: 40);
    final p = _pop(t, at + 0.55);
    if (p > 0)
      paintImage(
        canvas: c,
        rect: Rect.fromCenter(center: const Offset(52, 246), width: 52 * p, height: 52 * p),
        image: icon,
      );
    say(c, t, 'Sync Music', 229, at: at + 0.6, size: 27, x: 88, width: 250);
    say(c, t, 'Free. On Android and in any browser.', 284, at: at + 0.8, size: 17, body: true);
    for (final (i, n) in crowd.indexed) {
      who(c, n, 180 + (i - (crowd.length - 1) / 2) * 82, 508 + (1 - _pop(t, at + 0.2 + i * 0.07)) * 220, 172, t, jump: (t - i * 0.5) % 2);
    }
  });
}

typedef Clip = ({double seconds, void Function(Canvas, double) draw});

final clips = <String, Clip>{
  // Two people, two cities, one song.
  '1_two_cities': (
    seconds: 12,
    draw: (c, t) {
      c.drawColor(C.ink, BlendMode.src);
      final drop = t >= 4 ? 1.0 : 0.0; // music starts on the third bar
      for (final (i, (name, city, color, face)) in [('Meera', 'Hyderabad', C.pink, 'Beat'), ('Dev', 'Dubai', C.blue, 'Mango')].indexed) {
        final y = i * 320.0, slide = (1 - _in(t, 0.1 + i * 0.25, 0.6)) * (i == 0 ? -400 : 400);
        c
          ..save()
          ..translate(slide, 0)
          ..clipRect(Rect.fromLTWH(0, y, w, 320))
          ..drawColor(color, BlendMode.src);
        who(c, face, 262, y + 262, 230, drop == 1 ? t : t + i, clip: drop == 1 ? 'Dancing' : 'Idle', jump: t - 4);
        say(c, t, city, y + (i == 0 ? 82 : 118), at: 0.5 + i * 0.25, size: 33, wide: 104);
        say(c, t, name, y + (i == 0 ? 122 : 158), at: 0.6 + i * 0.25, size: 18, body: true);
        if (drop == 1) string(c, 28, y + (i == 0 ? 232 : 268), i == 0 ? 130 : 150, 0.12 + (t - 4) * 0.05, t, C.ink);
        c.restore();
      }
      if (t > 2 && t < 4) {
        final left = 3 - ((t - 2) * 1.5).floor(), into = (t - 2) * 1.5 % 1;
        final s = 0.5 + 0.5 * Curves.easeOutBack.transform((into * 2.4).clamp(0, 1));
        c
          ..drawCircle(const Offset(180, 320), 74 * _pop(t, 2, 0.3), Paint()..color = C.ink)
          ..save()
          ..translate(180, 320)
          ..scale(s);
        final n = _text('$left', T.display(88, width: 130, weight: 900, color: C.gold), 120, TextAlign.center);
        n.paint(c, Offset(-60, -n.height / 2));
        c.restore();
      } else if (drop == 1) {
        c.drawCircle(const Offset(180, 320), 60 + 7 * _beat(t), Paint()..color = C.ink);
        ring(c, const Offset(180, 320), 38, 12, t, a: C.lime, b: C.lime, close: _in(t, 4, 0.4));
        box(c, const Rect.fromLTWH(98, 392, 164, 34), C.ink, 17);
        say(c, t, 'Same second', 398, at: 4.2, size: 16, body: true, color: C.lime, x: 98, width: 164, align: TextAlign.center);
      }
      outro(c, t, 8, C.gold);
    },
  ),

  // The last ten seconds of the year.
  '2_midnight': (
    seconds: 16,
    draw: (c, t) {
      const names = ['Tiger', 'Disco', 'Mango', 'Frog', 'Uni', 'Beat'];
      c.drawColor(C.violet, BlendMode.src);
      say(c, t, 'Four cities.\nOne group chat.', 92, at: 0.1, until: 2.3, size: 38);
      say(c, t, 'One first song\nof 2027.', 92, at: 2.5, until: 5.0, size: 38);
      const centre = Offset(180, 340);
      final last = t >= 5;
      ring(c, centre, 128, 22, last ? t * 3 : t);
      for (final (i, n) in names.indexed) {
        final a = -math.pi / 2 + i * math.pi / 3;
        final p = centre + Offset(math.cos(a), math.sin(a)) * 128;
        final s = _pop(t, 0.3 + i * 0.12);
        c.drawCircle(p, 31 * s, Paint()..color = C.plum);
        who(c, n, p.dx, p.dy + 24, 96, t, clip: last ? 'Dancing' : 'Idle', scale: s, jump: last ? (t - i * 0.25) % 1 : 9);
      }
      if (t < 10) {
        // Five seconds, the last ones, each a full second long.
        final text = last ? '${10 - t.floor()}' : '0:${(10 - t.floor()).toString().padLeft(2, '0')}';
        final into = t % 1, s = last ? 0.45 + 0.55 * Curves.easeOutBack.transform((into * 3).clamp(0, 1)) : 1.0;
        final n = _text(text, T.display(last ? 104 : 46, width: 125, weight: 900, color: C.ink), 220, TextAlign.center);
        c
          ..save()
          ..translate(180, 340)
          ..scale(s);
        n.paint(c, Offset(-110, -n.height / 2));
        c.restore();
      }
      flood(c, t, 10, C.gold, centre, () {
        confetti(c, t, C.gold, at: 10, count: 110);
        say(c, t, 'Hello 2027.', 104, at: 10.1, size: 49, wide: 106);
        say(c, t, 'Together.', 158, at: 10.5, size: 49, wide: 106);
        for (final (i, n) in ['Tiger', 'Spark', 'Mango'].indexed) {
          who(c, n, 180 + (i - 1) * 108, 480 - (i == 1 ? 0 : 6), i == 1 ? 250 : 196, t, jump: (t - i * 0.25) % 1);
        }
      });
      outro(c, t, 13, C.pink, line: 'Set your\nmidnight party.', crowd: const ['Frog', 'Spark', 'Uni', 'Disco']);
    },
  ),

  // Who queued this?
  '3_mystery_dj': (
    seconds: 13,
    draw: (c, t) {
      c.drawColor(C.blue, BlendMode.src);
      say(c, t, 'Someone in this\nroom queued', 92, at: 0.1, until: 5.8, size: 36);
      final card = _pop(t, 0.9);
      c
        ..save()
        ..translate(180, 236)
        ..rotate(-0.04 + 0.015 * math.sin(t * 5))
        ..scale(card);
      box(c, const Rect.fromLTWH(-150, -42, 300, 84), C.ink, 26);
      box(c, const Rect.fromLTWH(-138, -30, 88, 60), C.violet, 16);
      _text('?', T.display(40, color: C.ink), 88, TextAlign.center).paint(c, const Offset(-138, -21));
      _text('Whale Sounds\n(10 hour mix)', T.body(18, weight: 750, height: 1.25), 176, TextAlign.left).paint(c, const Offset(-36, -23));
      c.restore();
      const people = [('Ben', 'Tiger'), ('Ela', 'Frog'), ('Dev', 'Mango'), ('Chioma', 'Disco')];
      final caught = t >= 6;
      for (final (i, (name, face)) in people.indexed) {
        final x = 100 + (i % 2) * 160.0, y = 394 + (i ~/ 2) * 126.0, s = _pop(t, 1.6 + i * 0.12);
        // Suspicion moves along the row, then lands.
        final looked = !caught && t > 2.4 && ((t - 2.4) * 2).floor() % 4 == [0, 2, 3, 1][i];
        c.drawCircle(Offset(x, y - 22), (looked ? 53 : 47) * s, Paint()..color = looked ? C.gold : C.ink);
        who(c, face, x, y + 14, looked ? 158 : 142, t + i, clip: 'Idle', scale: s, jump: looked ? (t * 2 % 1) / 2 : 9);
        say(c, t, name, y + 27, at: 1.8 + i * 0.12, until: 5.8, size: 15, body: true, x: x - 70, width: 140, align: TextAlign.center);
      }
      flood(c, t, 6, C.gold, const Offset(100, 500), () {
        confetti(c, t, C.gold, at: 6.2);
        say(c, t, 'It was Dev.', 96, at: 6.15, size: 46, wide: 106);
        say(c, t, 'It is always Dev.', 154, at: 7.2, size: 22, body: true);
        who(c, 'Mango', 180, 500, 380, t, jump: (t - 6) % 1);
      });
      outro(c, t, 9, C.lime, line: 'Mystery DJ.\nTrust no one.', crowd: const ['Tiger', 'Frog', 'Mango', 'Disco']);
    },
  ),

  // The room skips a song.
  '4_aux_fight': (
    seconds: 12,
    draw: (c, t) {
      c.drawColor(C.pink, BlendMode.src);
      say(c, t, 'POV: you got\nthe aux.', 92, at: 0.1, until: 3.8, size: 42);
      who(c, 'Slay', 180, 348, 232, t, clip: t < 4 ? 'Dancing' : 'Idle', scale: _pop(t, 0.3));
      say(c, t, 'The room:', 92, at: 4, until: 5.9, size: 42);
      final votes = t < 4 ? 0 : math.min(4, ((t - 4) * 2).floor() + 1);
      final fill = votes / 4;
      final up = _in(t, 3.9);
      if (up > 0) {
        final r = Rect.fromLTWH(26, 374 + (1 - up) * 300, 308, 62);
        c
          ..save()
          ..clipRRect(RRect.fromRectAndRadius(r, const Radius.circular(31)));
        box(c, r, C.ink, 0);
        box(c, Rect.fromLTWH(r.left, r.top, r.width * fill, r.height), const Color(0xFF6A3FB0), 0);
        c.restore();
        _text('Vote to skip $votes/4', T.body(20, weight: 750), 308, TextAlign.center).paint(c, Offset(26, r.top + 18));
        for (final (i, n) in ['Tiger', 'Frog', 'Boo', 'Bolt'].indexed) {
          who(c, n, 66 + i * 76, 534, 134, t, clip: 'Idle', scale: _pop(t, 4 + i * 0.5, 0.35), jump: t - 4 - i * 0.5);
        }
      }
      flood(c, t, 6, C.ink, const Offset(180, 390), () {
        say(c, t, 'Skipped.', 100, at: 6.1, size: 58, wide: 112, color: C.lime);
        say(c, t, 'The people have spoken.', 170, at: 6.5, size: 20, body: true, color: C.text);
        who(c, 'Slay', 180, 470, 330, t, clip: 'Asleep');
      });
      outro(c, t, 8.5, C.violet, line: 'Everyone gets\na turn on aux.', crowd: const ['Tiger', 'Frog', 'Boo', 'Bolt']);
    },
  ),

  // Three steps.
  '5_how_it_works': (
    seconds: 12,
    draw: (c, t) {
      c.drawColor(C.lime, BlendMode.src);
      say(c, t, '1', 84, at: 0.05, size: 84, wide: 130);
      say(c, t, 'Start a party.', 176, at: 0.15, size: 37, wide: 104);
      who(c, 'Beat', 180, 500, 330, t, scale: _pop(t, 0.2));
      flood(c, t, 2.5, C.blue, const Offset(180, 460), () {
        say(c, t, '2', 84, at: 2.55, size: 84, wide: 130);
        say(c, t, 'Send the link.', 176, at: 2.65, size: 37, wide: 104);
        box(c, Rect.fromLTWH(96 + (1 - _in(t, 2.9)) * 300, 262, 238, 58), C.ink, 24);
        _text('come listen with me', T.body(18, weight: 650), 220, TextAlign.center).paint(c, Offset(105 + (1 - _in(t, 2.9)) * 300, 279));
        for (final (i, n) in ['Tiger', 'Disco', 'Frog'].indexed) {
          final p = _in(t, 3.3 + i * 0.3, 0.6);
          who(c, n, 72 + i * 108 - (1 - p) * 300, 508, 176, t, jump: t - 3.8 - i * 0.3);
        }
      });
      flood(c, t, 5.5, C.gold, const Offset(180, 460), () {
        say(c, t, '3', 84, at: 5.55, size: 84, wide: 130);
        say(c, t, 'Everyone hears it\nat the same second.', 176, at: 5.65, size: 30, wide: 104);
        string(c, 30, 288, 300, 0.1 + (t - 5.5) * 0.12, t, C.ink);
        for (final (i, n) in ['Tiger', 'Beat', 'Disco', 'Frog'].indexed) {
          who(c, n, 57 + i * 82, 508, 172, t, jump: (t - 5.5) % 1);
        }
      });
      outro(c, t, 8.5, C.pink, line: 'No sign-up.\nNo install needed.', crowd: const ['Tiger', 'Beat', 'Disco', 'Frog']);
    },
  ),

  // The one you can only get at midnight.
  '6_spark': (
    seconds: 11,
    draw: (c, t) {
      c.drawColor(C.ink, BlendMode.src);
      say(c, t, 'This one\nshows up once.', 92, at: 0.1, until: 3.8, size: 39, color: C.text);
      // Only its shape, until the drums say so.
      final hide = Paint()..colorFilter = const ColorFilter.mode(C.plumUp, BlendMode.srcIn);
      c.saveLayer(null, hide);
      who(c, 'Spark', 180, 500, 340, t, clip: 'Idle', scale: _pop(t, 0.3));
      c.restore();
      flood(c, t, 4, C.violet, const Offset(180, 400), () {
        confetti(c, t, C.violet, at: 4, count: 90);
        say(c, t, 'Meet Spark.', 92, at: 4.1, size: 45, wide: 106);
        say(
          c,
          t,
          'Hear a song with friends as 2027 begins, and Spark is yours. After that, gone for good.',
          150,
          at: 4.8,
          size: 18,
          body: true,
        );
        who(c, 'Spark', 180, 506, 360, t, jump: (t - 4) % 2);
      });
      outro(c, t, 8, C.gold, line: 'Dec 31.\n12:00:00.', crowd: const ['Beat', 'Spark', 'Mango', 'Tiger']);
    },
  ),
};

// ---- Pictures for the feed, 4 by 5 ----

final pictures = <String, void Function(Canvas)>{
  'a_same_second': (c) {
    c.drawColor(C.pink, BlendMode.src);
    say(c, 9, 'Same song.\nSame second.\nDifferent cities.', 34, size: 40, wide: 104);
    for (final (i, n) in ['Frog', 'Uni', 'Disco'].indexed) {
      who(c, n, 72 + i * 108, 318, 176, 0.3 + i * 0.02);
    }
    for (final (i, n) in ['Tiger', 'Mango', 'Beat'].indexed) {
      who(c, n, 72 + i * 108, 424, 196, 0.3 + i * 0.02);
    }
  },
  'b_first_song': (c) {
    c.drawColor(C.blue, BlendMode.src);
    say(c, 9, 'Pick the first\nsong of 2027.', 34, size: 44, wide: 106);
    say(c, 9, 'Wrong answers only.', 136, size: 21, body: true);
    who(c, 'Spark', 180, 428, 318, 0.3);
  },
  'c_midnight': (c) {
    c.drawColor(C.violet, BlendMode.src);
    say(c, 9, '12:00:00', 34, size: 66, wide: 104);
    say(c, 9, 'One song. All of you. Wherever you are. Set your midnight party now.', 112, size: 19, body: true);
    ring(c, const Offset(180, 312), 104, 18, 0.4);
    for (final (i, n) in ['Tiger', 'Disco', 'Mango', 'Frog', 'Uni'].indexed) {
      final a = -math.pi / 2 + i * math.pi * 2 / 5, p = const Offset(180, 312) + Offset(math.cos(a), math.sin(a)) * 104;
      c.drawCircle(p, 30, Paint()..color = C.plum);
      who(c, n, p.dx, p.dy + 23, 92, 0.3);
    }
    who(c, 'Duo', 180, 348, 150, 0.3);
  },
  'd_cast': (c) {
    c.drawColor(C.ink, BlendMode.src);
    say(c, 9, 'Which one\nare you?', 28, size: 42, color: C.text);
    const all = ['Beat', 'Frog', 'Glitch', 'Tiger', 'Mango', 'Cherry', 'Blaze', 'Chill', 'Disco', 'Boo', 'Bolt', 'Slay'];
    for (final (i, n) in all.indexed) {
      final x = 58 + (i % 4) * 81.0, y = 204 + (i ~/ 4) * 98.0;
      who(c, n, x, y, 104, 0.1 + i * 0.13);
      _text(n, T.body(13, weight: 700, color: C.soft), 80, TextAlign.center).paint(c, Offset(x - 40, y + 3));
    }
  },
  'e_no_install': (c) {
    c.drawColor(C.lime, BlendMode.src);
    say(c, 9, 'Your friend with\nthe iPhone?\nAlso in.', 34, size: 38, wide: 104);
    say(c, 9, 'The link opens in any browser. Nobody has to install anything.', 164, size: 18, body: true);
    who(c, 'Tiger', 100, 420, 236, 0.3);
    who(c, 'Boo', 260, 420, 236, 0.32);
  },
};

// ---- The first post: slides to swipe through ----

final intro = <void Function(Canvas)>[
  (c) {
    c.drawColor(C.ink, BlendMode.src);
    say(c, 9, 'Hi, we are\nSync Music.', 34, size: 48, wide: 106, color: C.text);
    say(c, 9, 'We play one song on all your phones, at the same second.', 142, size: 20, body: true, color: C.gold);
    who(c, 'Duo', 180, 412, 372, 0.3);
  },
  (c) {
    c.drawColor(C.blue, BlendMode.src);
    say(c, 9, 'You press play.\nThey hear it.', 34, size: 40, wide: 106);
    say(c, 9, 'Next to you, or in another country.', 130, size: 20, body: true);
    string(c, 30, 216, 300, 0.45, 0.3, C.ink);
    for (final (i, n) in ['Tiger', 'Mango', 'Disco', 'Frog'].indexed) {
      who(c, n, 57 + i * 82, 398, 178, 0.3 + i * 0.02);
    }
  },
  (c) {
    c.drawColor(C.lime, BlendMode.src);
    say(c, 9, 'One link.\nEveryone is in.', 34, size: 42, wide: 106);
    say(c, 9, 'Android, iPhone, laptop. It opens in the browser, with no sign-up.', 132, size: 20, body: true);
    box(c, const Rect.fromLTWH(96, 222, 238, 54), C.ink, 24);
    _text('come listen with me', T.body(18, weight: 650), 238, TextAlign.center).paint(c, const Offset(96, 237));
    for (final (i, n) in ['Bolt', 'Boo', 'Slay'].indexed) {
      who(c, n, 72 + i * 108, 424, 180, 0.3 + i * 0.02);
    }
  },
  (c) {
    c.drawColor(C.violet, BlendMode.src);
    say(c, 9, 'Then it gets fun.', 34, size: 42, wide: 106);
    for (final (i, (face, title, line)) in [
      ('Frog', 'Pass the aux', 'Everyone gets a turn'),
      ('Chill', 'Mystery DJ', 'Guess who queued that'),
      ('Cherry', 'Skip votes', 'The room decides'),
      ('Uni', 'Your night as a video', 'Ready to post'),
    ].indexed) {
      final y = 106 + i * 82.0;
      box(c, Rect.fromLTWH(26, y, 308, 72), C.ink, 26);
      who(c, face, 70, y + 61, 92, 0.3);
      _text(title, T.body(19, weight: 750), 220, TextAlign.left).paint(c, Offset(116, y + 11));
      _text(line, T.body(15, color: C.soft), 220, TextAlign.left).paint(c, Offset(116, y + 38));
    }
  },
  (c) {
    c.drawColor(C.gold, BlendMode.src);
    say(c, 9, 'Who are you\nbringing?', 34, size: 46, wide: 106);
    say(c, 9, 'Free. Link in bio.', 138, size: 21, body: true);
    for (final (i, n) in ['Glitch', 'Blaze', 'Tiger'].indexed) {
      who(c, n, 72 + i * 108, 316, 170, 0.3 + i * 0.02);
    }
    for (final (i, n) in ['Beat', 'Mango', 'Disco'].indexed) {
      who(c, n, 72 + i * 108, 422, 192, 0.3 + i * 0.02);
    }
  },
];

// ---- Covers for the pages: name, width, height, and the part every screen shows ----

const covers = [
  ('youtube_banner', 2560.0, 1440.0, 1546.0, 423.0),
  ('x_header', 1500.0, 500.0, 1300.0, 330.0),
  ('facebook_cover', 1640.0, 624.0, 1200.0, 560.0),
  ('linkedin_cover', 1128.0, 191.0, 1000.0, 170.0),
];

/// Words on the left, the crowd on the right, all inside the part that is never cut off.
void cover(Canvas c, double width, double height, double safeW, double safeH) {
  c.drawColor(C.pink, BlendMode.src);
  final x = (width - safeW) / 2, y = (height - safeH) / 2;
  const line = 'Same song.\nSame second.';
  final words = _text(line, T.display(_fit(line, safeH * 0.36, 108, safeW * 0.46), width: 108, color: C.ink), safeW * 0.47, TextAlign.left);
  words.paint(c, Offset(x + safeW * 0.02, height / 2 - words.height / 2));
  const crowd = ['Tiger', 'Mango', 'Disco', 'Frog', 'Beat'];
  final size = math.min(safeH * 0.95, safeW * 0.17);
  for (final (i, n) in crowd.indexed) {
    who(c, n, x + safeW * 0.98 - size * 0.32 - (crowd.length - 1 - i) * size * 0.5, y + safeH * 0.5 + size * 0.3, size, 0.3 + i * 0.03);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final home = '${Platform.environment['HOME']}/Documents/sync-music-launch';
  final only = Platform.environment['PROMO'] ?? '';
  final quick = Platform.environment['QUICK'] == '1';

  setUpAll(() async {
    Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());
    for (final f in ['Anybody', 'Onest']) {
      await (FontLoader(f)..addFont(read('assets/fonts/$f.ttf'))).load();
    }
    Cast.read(await File('assets/characters.json').readAsString());
    icon = (await (await ui.instantiateImageCodec(await File('assets/new_sync_music_foreground.png').readAsBytes())).getNextFrame()).image;
    for (final d in ['videos', 'pictures', 'stories']) {
      Directory('$home/$d').createSync(recursive: true);
    }
  });

  Future<ui.Image> shoot(double width, double height, double scale, void Function(Canvas) draw) {
    final r = ui.PictureRecorder();
    draw(
      Canvas(r)
        ..scale(scale)
        ..clipRect(Rect.fromLTWH(0, 0, width, height)),
    );
    return r.endRecording().toImage((width * scale).round(), (height * scale).round());
  }

  if (quick) {
    // Eight moments of every video on one sheet, to look at before filming.
    test('sheets', () async {
      for (final MapEntry(:key, value: clip) in clips.entries.where((e) => e.key.contains(only))) {
        final image = await shoot(w * 8, h, 0.6, (c) {
          for (var i = 0; i < 8; i++) {
            c
              ..save()
              ..translate(i * w, 0)
              ..clipRect(const Rect.fromLTWH(0, 0, w, h));
            clip.draw(c, clip.seconds * (i + 0.75) / 8);
            c.restore();
          }
        });
        File(
          '${Platform.environment['SHEETS']}/$key.png',
        ).writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      }
    });
    test('pictures sheet', () async {
      final image = await shoot(w * pictures.length, 450, 1, (c) {
        for (final (i, draw) in pictures.values.indexed) {
          c
            ..save()
            ..translate(i * w, 0)
            ..clipRect(const Rect.fromLTWH(0, 0, w, 450));
          draw(c);
          c.restore();
        }
      });
      File(
        '${Platform.environment['SHEETS']}/pictures.png',
      ).writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
    return;
  }

  for (final MapEntry(:key, value: clip) in clips.entries.where((e) => e.key.contains(only))) {
    test(key, () async {
      final tune = File('${Directory.systemTemp.path}/$key.pcm')..writeAsBytesSync(makeBeat(clip.seconds).buffer.asUint8List());
      final ffmpeg = await Process.start('ffmpeg', [
        ...['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '1080x1920', '-r', '30', '-i', '-'],
        ...['-f', 's16le', '-ar', '$beatRate', '-ac', '1', '-i', tune.path],
        ...[
          '-c:v',
          'libx264',
          '-preset',
          'medium',
          '-crf',
          '17',
          '-pix_fmt',
          'yuv420p',
          '-color_primaries',
          'bt709',
          '-color_trc',
          'bt709',
        ],
        ...[
          '-colorspace',
          'bt709',
          '-vf',
          'scale=out_color_matrix=bt709:out_range=tv',
          '-c:a',
          'aac',
          '-b:a',
          '192k',
          '-ac',
          '2',
          '-shortest',
        ],
        ...['-movflags', '+faststart', '$home/videos/$key.mp4'],
      ]);
      ffmpeg.stderr.listen(stderr.add);
      for (var i = 0; i < clip.seconds * 30; i++) {
        final image = await shoot(w, h, 3, (c) => clip.draw(c, i / 30));
        final Uint8List bytes = (await image.toByteData())!.buffer.asUint8List();
        image.dispose();
        ffmpeg.stdin.add(bytes);
        if (i % 4 == 0) await ffmpeg.stdin.flush();
      }
      await ffmpeg.stdin.close();
      expect(await ffmpeg.exitCode, 0);
      tune.deleteSync();
    }, timeout: const Timeout(Duration(minutes: 5)));
  }

  test('intro', () async {
    Directory('$home/pictures/0_intro').createSync(recursive: true);
    for (final (i, draw) in intro.indexed) {
      final image = await shoot(w, 450, 3, draw);
      File(
        '$home/pictures/0_intro/${i + 1}.png',
      ).writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    }
  });

  test('covers', () async {
    Directory('$home/pages').createSync(recursive: true);
    for (final (name, width, height, safeW, safeH) in covers) {
      final image = await shoot(width, height, 1, (c) => cover(c, width, height, safeW, safeH));
      File('$home/pages/$name.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    }
  });

  test('pictures', () async {
    for (final MapEntry(:key, value: draw) in pictures.entries) {
      final post = await shoot(w, 450, 3, draw);
      File('$home/pictures/$key.png').writeAsBytesSync((await post.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
      // The same picture as a story, with room for the app's own buttons above and below.
      final corner = await post.toByteData();
      final color = Color.fromARGB(255, corner!.getUint8(0), corner.getUint8(1), corner.getUint8(2));
      final story = await shoot(w, h, 3, (c) {
        c
          ..drawColor(color, BlendMode.src)
          ..translate(0, 84);
        draw(c);
      });
      File('$home/stories/$key.png').writeAsBytesSync((await story.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    }
  });
}
