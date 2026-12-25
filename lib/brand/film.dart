import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/core/beat.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/services/native.dart';

/// The party as a ten-second clip for stories: its name, the count, the song of the night, and
/// everyone who was there, dancing. Cuts land on the beat.
class RecapFilm {
  RecapFilm(this.recap, int theme, {this.logo})
    : paint1 = C.paints[theme % 5],
      paint2 = C.paints[(theme + 3) % 5],
      crowd = [
        for (final f in recap.crowd.isEmpty ? [?recap.topDj?.avatar, ?recap.bestGuesser?.avatar, '🎧'] : recap.crowd) Cast.nameFor(f),
      ];

  final Recap recap;
  final Color paint1, paint2;
  final List<String> crowd;
  final ui.Image? logo;

  static const seconds = 10.0, size = Size(360, 640), fps = 30;
  static const _cuts = [0.0, 2.0, 5.0, 7.0];

  static Future<RecapFilm> make(Recap recap, int theme) async {
    final data = await rootBundle.load('assets/new_sync_music_foreground.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List(), targetWidth: 160);
    return RecapFilm(recap, theme, logo: (await codec.getNextFrame()).image);
  }

  final _texts = <String, TextPainter>{};
  TextPainter _text(String s, TextStyle style, {double width = 312, int lines = 3}) => _texts.putIfAbsent(
    '$s|${style.fontSize}|${style.color}|$width',
    () => TextPainter(
      text: TextSpan(text: s, style: style),
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: width),
  );

  /// Slides up into place, [after] seconds into the scene.
  void _say(Canvas c, double t, double after, String s, TextStyle style, double y, {double width = 312, int lines = 3}) {
    final p = Motion.enter.transform(((t - after) / 0.45).clamp(0, 1));
    if (p == 0) return;
    final text = _text(s, style, width: width, lines: lines);
    c
      ..save()
      ..clipRect(Rect.fromLTWH(0, y - 6, size.width, text.height + 14));
    text.paint(c, Offset(24, y + (1 - p) * (text.height + 14)));
    c.restore();
  }

  void paint(Canvas canvas, double t) {
    var scene = _cuts.lastIndexWhere((c) => t >= c);
    if (scene < 0) scene = 0;
    canvas
      ..save()
      ..clipRect(Offset.zero & size);
    final since = t - _cuts[scene];
    if (scene > 0 && since < 0.5) {
      _scene(canvas, scene - 1, t);
      // The next colour floods out from the crowd.
      final r = Motion.enter.transform(since / 0.5) * 760;
      canvas.clipPath(Path()..addOval(Rect.fromCircle(center: Offset(size.width * (0.3 + 0.2 * scene), size.height - 40), radius: r)));
    }
    _scene(canvas, scene, t);
    canvas.restore();
  }

  void _scene(Canvas c, int scene, double t) {
    final at = t - _cuts[scene];
    c.drawColor([paint1, C.plum, paint2, paint1][scene], BlendMode.src);
    if (recap.newYear != null) _confetti(c, t, [paint1, C.plum, paint2, paint1][scene]);
    switch (scene) {
      case 0:
        // A dark stage, so both notes show on every colour.
        c.drawCircle(const Offset(180, 210), 92 * Motion.enter.transform((t / 0.5).clamp(0, 1)), Paint()..color = C.ink);
        _loop(c, const Offset(180, 210), 118, 26, t);
        _character(c, 'Duo', const Offset(180, 276), 230, t < 0.45 ? 'Waiting' : 'Synced', t < 0.45 ? t : t - 0.45);
        _say(
          c,
          at,
          0.15,
          recap.newYear == null ? recap.name : 'Hello ${recap.newYear},\nfrom ${recap.name}',
          T.display(38, color: C.ink),
          372,
        );
      case 1:
        final p = Curves.easeOutCubic.transform((at / 1.3).clamp(0, 1));
        final n = '${(recap.songs * p).round()}';
        final beat = at < 1.3 ? 0.0 : math.pow(1 - (at * 2) % 1, 3) * 0.05;
        final size = n.length > 2 ? 116.0 : 156.0;
        final count = _text(n, T.display(size, width: 140, weight: 900, color: paint1), width: 400, lines: 1);
        c
          ..save()
          ..translate(24, 88 + count.height)
          ..scale(1 + beat);
        count.paint(c, Offset(0, -count.height));
        c.restore();
        _say(c, at, 0.35, recap.songs == 1 ? 'song,\nsame second' : 'songs,\nsame second', T.display(36), 284);
        _say(
          c,
          at,
          0.75,
          '${recap.people} ${recap.people == 1 ? 'person' : 'people'}${recap.minutes > 0 ? ', ${recap.minutes} min' : ''}${recap.reactions > 0 ? ', ${recap.reactions} ${recap.topEmoji ?? 'reactions'}' : ''}',
          T.body(19, weight: 650, color: C.soft),
          374,
          lines: 1,
        );
      case 2:
        final title = recap.topTitle;
        _say(c, at, 0.1, title == null ? 'Best company' : 'Song of the night', T.body(19, weight: 700, color: C.ink), 60);
        _say(c, at, 0.2, title ?? recap.name, T.display(34, color: C.ink), 92);
        final dj = recap.topDj;
        _character(c, dj == null ? crowd.first : Cast.nameFor(dj.avatar), const Offset(180, 470), 330, 'Dancing', t, jump: (at - 0.5) % 1);
        if (dj != null) _say(c, at, 0.5, '${dj.name} had the aux', T.display(25, width: 104, color: C.ink), 520, lines: 2);
      case 3:
        final year = recap.newYear;
        _say(
          c,
          at,
          0.1,
          year == null ? 'Same song.\nSame second.' : 'Same second.\nHappy $year!',
          T.display(37, width: 104, color: C.ink),
          64,
        );
        final p = Motion.enter.transform(((at - 0.6) / 0.45).clamp(0, 1));
        if (logo case final image? when p > 0) {
          paintImage(
            canvas: c,
            rect: Rect.fromCenter(center: const Offset(46, 178), width: 46 * p, height: 46 * p),
            image: image,
          );
        }
        final name = _text('Sync Music', T.display(24, color: C.ink), lines: 1);
        if (p > 0.6) name.paint(c, Offset(78, 178 - name.height / 2));
        _say(c, at, 0.9, 'Free, on Android and in any browser', T.body(16, weight: 650, color: C.ink), 214, lines: 1);
    }
    if (scene != 2) _people(c, t, scene == 3 ? Curves.easeOutBack.transform((at / 0.6).clamp(0, 1)) : 0);
  }

  /// Paper falling in every colour but the one behind it.
  void _confetti(Canvas c, double t, Color behind) {
    final colors = [...C.paints, C.text]..remove(behind);
    for (var i = 0; i < 46; i++) {
      final speed = 70 + (i * 23.7) % 60, x = (i * 83.0) % 360 + math.sin(t * 2 + i) * 14;
      final y = ((i * 131.3) % 700 + t * speed) % 700 - 30;
      c
        ..save()
        ..translate(x, y)
        ..rotate(t * (1 + i % 3) + i)
        ..scale(1, math.cos(t * 5 + i).abs() * 0.8 + 0.2)
        ..drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -7, 10, 14), const Radius.circular(3)),
          Paint()..color = colors[i % colors.length],
        )
        ..restore();
    }
  }

  /// The crowd peeks over the bottom edge, and stands up for the finale.
  void _people(Canvas c, double t, double up) {
    final big = crowd.length < 3 ? 1.5 : 1.0; // two people fill the stage too
    final front = crowd.take(4).toList(), back = crowd.skip(4).take(4).toList();
    void row(List<String> who, double y, double width, double step, double shift) {
      for (final (i, name) in who.indexed) {
        final x = 180 + (i - (who.length - 1) / 2) * step;
        _character(c, name, Offset(x, y), width, 'Dancing', t, jump: up > 0 ? (t - i * 0.5 - shift) % 2 : 9);
      }
    }

    if (up > 0 && back.isNotEmpty) row(back, 700 - 240 * up, 146, 80, 0.25);
    row(front, 660 - 52 * up, 118 + (162 * big - 118) * up, 80 + 80 * (big - 1) * up, 0);
  }

  /// Characters stand with their feet at [feet].
  void _character(Canvas c, String name, Offset feet, double width, String clip, double at, {double jump = 9}) {
    final duo = name == 'Duo';
    var play = clip;
    var from = at;
    if (duo && clip == 'Synced' && at * 60 > 92) (play, from) = ('Dancing', at + 0.45);
    c
      ..save()
      ..translate(feet.dx - width / 2, feet.dy - width * (duo ? 310 / 480 : 196 / 240));
    Cast.draw(c, name, width: width, clip: play, at: from, sinceJump: jump);
    c.restore();
  }

  /// Two arrows chase each other and close into a ring as the notes land together.
  void _loop(Canvas c, Offset center, double radius, double stroke, double t) {
    final close = Curves.easeInOutCubic.transform(((t - 1.0) / 0.4).clamp(0, 1));
    final head = stroke * 2.1 * (1 - close);
    final gap = (stroke * 1.9 / radius) * (1 - close), reach = head * 0.9 / radius;
    final angle = 5.2 * math.min(t, 1.4) - 0.6;
    for (final (start, color) in [(angle, C.text), (angle + math.pi, C.ink)]) {
      final paint = Paint()
        ..color = Color.lerp(color, C.ink, close)!
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      final sweep = math.pi - gap - reach + (close == 1 ? 0.03 : 0);
      c.drawArc(Rect.fromCircle(center: center, radius: radius), start, sweep, false, paint);
      if (head < 0.5) continue;
      final end = start + sweep - 0.01;
      final out = Offset(math.cos(end), math.sin(end));
      final base = center + out * radius, tip = base + Offset(-out.dy, out.dx) * (head * 0.95);
      c.drawPath(Path()..addPolygon([base + out * (head / 2), tip, base - out * (head / 2)], true), Paint()..color = paint.color);
    }
  }

  /// Writes the clip as an MP4 and returns the file.
  Future<File> save({ValueChanged<double>? onProgress, bool Function()? cancelled}) async {
    const scale = 2.0;
    final (w, h) = ((size.width * scale).round(), (size.height * scale).round());
    final file = File('${(await getTemporaryDirectory()).path}/sync-music-recap.mp4');
    final sound = await compute(makeBeat, seconds);
    await Native.videoStart(path: file.path, width: w, height: h, fps: fps, sound: sound.buffer.asUint8List(), rate: beatRate);
    try {
      const total = seconds * fps;
      Future<void> writing = Future.value();
      for (var i = 0; i < total; i++) {
        if (cancelled?.call() ?? false) throw const FilmCancelled();
        final recorder = ui.PictureRecorder();
        paint(Canvas(recorder)..scale(scale), i / fps);
        final picture = recorder.endRecording();
        final image = await picture.toImage(w, h);
        final bytes = await image.toByteData(); // RGBA
        picture.dispose();
        image.dispose();
        // Draw the next frame while this one is being encoded.
        await writing;
        writing = Native.videoFrame(bytes!.buffer.asUint8List());
        onProgress?.call(i / total);
      }
      await writing;
      await Native.videoFinish();
      return file;
    } catch (_) {
      await Native.videoCancel();
      rethrow;
    }
  }
}

class FilmCancelled implements Exception {
  const FilmCancelled();
}

/// Plays the clip on screen, silently and forever.
class FilmView extends StatefulWidget {
  const FilmView(this.film, {super.key});
  final RecapFilm film;

  @override
  State<FilmView> createState() => _FilmViewState();
}

class _FilmViewState extends State<FilmView> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier(0.0);
  late final Ticker _ticker = createTicker((d) => _time.value = d.inMicroseconds / 1e6 % RecapFilm.seconds);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Motion.reduced(context)) {
      _ticker.stop();
      _time.value = 8.5;
    } else if (!_ticker.isActive) {
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'A ten second clip of ${widget.film.recap.name}',
    image: true,
    child: RepaintBoundary(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: CustomPaint(size: RecapFilm.size, painter: _FilmPainter(widget.film, _time)),
      ),
    ),
  );
}

class _FilmPainter extends CustomPainter {
  _FilmPainter(this.film, this.time) : super(repaint: time);
  final RecapFilm film;
  final ValueNotifier<double> time;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / RecapFilm.size.width);
    film.paint(canvas, time.value);
  }

  @override
  bool shouldRepaint(_FilmPainter old) => old.film != film;
}
