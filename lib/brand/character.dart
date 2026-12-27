import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:sync_music/brand/brand.dart';

/// Our characters, drawn and animated from assets/characters.json. That file is made by
/// characters/build.py, and the web site plays the same one.
abstract final class Cast {
  /// Replaced in tests, so a picture of a dancing crowd comes out the same twice.
  static DateTime Function() clock = DateTime.now;
  static math.Random random = math.Random();

  static final Map<String, _Art> _art = {};

  /// Name by emoji. People are sent as an emoji, which older versions of the app still show as is.
  static final Map<String, String> _names = {};

  /// Our own drawing for an emoji people throw as a reaction, by emoji.
  static final Map<String, String> stickers = {};

  static List<String> get faces => _names.keys.toList();

  /// Faces you have to earn, by bringing friends, partying weeks in a row, or being there as a year began.
  static final Map<String, ({String by, int count})> earned = {};

  static Future<void> load() async => read(await rootBundle.loadString('assets/characters.json'));

  static void read(String source) {
    final data = jsonDecode(source) as Map<String, dynamic>;
    (data['emoji'] as Map).forEach((name, emoji) => _names['$emoji'] = '$name');
    (data['earned'] as Map).forEach((name, e) {
      earned['${(data['emoji'] as Map)[name]}'] = (by: '${(e as List)[0]}', count: e[1] as int);
    });
    (data['stickers'] as Map).forEach((emoji, name) => stickers['$emoji'] = '$name');
    (data['art'] as Map).forEach((name, art) => _art['$name'] = _Art(art as Map<String, dynamic>));
  }

  /// Faces from before the characters existed always get the same one of the twelve.
  static String faceFor(String emoji) {
    if (_names.containsKey(emoji) || _names.isEmpty) return emoji;
    final open = faces.where((f) => !earned.containsKey(f)).toList();
    return open[emoji.runes.fold(0, (a, b) => a + b) % open.length];
  }

  /// Draws one moment of a character, for the recap video.
  static void draw(Canvas canvas, String name, {required double width, String clip = 'Dancing', required double at, double sinceJump = 9}) {
    final art = _art[name]!;
    final pose = [...art.rest];
    art.sample(clip, at, pose);
    if (art.clips['Hype'] case final jump?) art.sample('Hype', sinceJump.clamp(0, jump.frames / 60), pose);
    canvas
      ..save()
      ..scale(width / art.size.width);
    for (final n in art.root) {
      n.paint(canvas, pose);
    }
    canvas.restore();
  }

  /// Stickers change ten times a second, like something drawn by hand. Each drawing is made once and
  /// kept, because a whole bar of them redrawn on every frame costs a phone half its frame rate.
  static const stickerStep = Duration(milliseconds: 100);
  static final Map<(String, int), ui.Image> _drawn = {};
  static final Paint _smooth = Paint()..filterQuality = FilterQuality.medium;

  static void drawSticker(Canvas canvas, String name, {required double size, required double at}) {
    final steps = _art[name]!.clips['Loop']!.frames ~/ 6;
    final step = (at * 10).floor() % steps;
    final image = _drawn[(name, step)] ??= () {
      final recorder = ui.PictureRecorder();
      draw(Canvas(recorder), name, width: 200, clip: 'Loop', at: step / 10 + 0.01);
      final picture = recorder.endRecording();
      final image = picture.toImageSync(200, 200);
      picture.dispose();
      return image;
    }();
    canvas.drawImageRect(image, const Rect.fromLTWH(0, 0, 200, 200), Rect.fromLTWH(0, 0, size, size), _smooth);
  }

  static String nameFor(String emoji) => _names[faceFor(emoji)] ?? 'Beat';
}

enum Mood { idle, dancing, asleep, waiting, synced }

const _clips = {Mood.idle: 'Idle', Mood.dancing: 'Dancing', Mood.asleep: 'Asleep', Mood.waiting: 'Waiting', Mood.synced: 'Synced'};

/// One of our animated stickers. Falls back to the phone's own emoji for anything we haven't drawn.
class Sticker extends StatefulWidget {
  const Sticker(this.emoji, {super.key, required this.size}) : drawing = null;

  /// The speaker next to the crowd, for the DJ lights.
  const Sticker.speaker({super.key, required this.size}) : emoji = '', drawing = 'Speaker';
  final String emoji;
  final String? drawing;
  final double size;

  @override
  State<Sticker> createState() => _StickerState();
}

class _StickerState extends State<Sticker> {
  Timer? _timer;
  final _frame = ValueNotifier(0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final moves = !Motion.reduced(context) && (widget.drawing != null || Cast.stickers.containsKey(widget.emoji));
    _timer?.cancel();
    _timer = moves && TickerMode.valuesOf(context).enabled ? Timer.periodic(Cast.stickerStep, (_) => _frame.value++) : null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.drawing ?? Cast.stickers[widget.emoji];
    if (name == null) return Text(widget.emoji, textScaler: TextScaler.noScaling, style: T.emoji(widget.size * 0.75));
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.square(widget.size),
          painter: _StickerPainter(name, _frame, still: Motion.reduced(context)),
        ),
      ),
    );
  }
}

class _StickerPainter extends CustomPainter {
  _StickerPainter(this.name, Listenable frame, {required this.still}) : super(repaint: frame);
  final String name;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) =>
      Cast.drawSticker(canvas, name, size: size.width, at: still ? 0.4 : Cast.clock().millisecondsSinceEpoch / 1000);

  @override
  bool shouldRepaint(_StickerPainter old) => old.name != name || old.still != still;
}

/// Plays one character. Dancing follows the clock, not the moment it appeared, so a whole crowd
/// moves on the same beat, on every phone.
class Character extends StatefulWidget {
  const Character(this.name, {super.key, required this.width, this.mood = Mood.idle, this.hype = 0, this.still = false});

  /// The two notes from the icon, together.
  const Character.duo({Key? key, required double width, Mood mood = Mood.dancing}) : this('Duo', key: key, width: width, mood: mood);

  final String name;
  final double width;
  final Mood mood;

  /// Change this number to make the character jump.
  final int hype;

  /// Draws one frame and stops. For small faces in long lists.
  final bool still;

  @override
  State<Character> createState() => _CharacterState();
}

class _CharacterState extends State<Character> with SingleTickerProviderStateMixin {
  static const _blend = 0.35;
  late final Ticker _ticker;
  final _frame = ValueNotifier(0);
  final _offset = Cast.random.nextDouble() * 5;
  _Art? _art;
  List<double> _pose = const [], _from = const [];
  double _moodAt = -10, _hypeAt = -10;

  double get _now => Cast.clock().microsecondsSinceEpoch / 1e6;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((_) {
      _step();
      _frame.value++;
    });
    _load();
  }

  void _load() {
    _art = Cast._art[widget.name];
    _pose = [...?_art?.rest];
    _from = [..._pose];
    _moodAt = _now - (widget.mood == Mood.synced ? _blend : 10);
    _hypeAt = -10;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _run();
  }

  @override
  void didUpdateWidget(Character old) {
    super.didUpdateWidget(old);
    if (widget.name != old.name) {
      _load();
    } else if (widget.mood != old.mood) {
      _from = [..._pose];
      _moodAt = _now;
    }
    if (widget.hype != old.hype) _hypeAt = _now;
    _run();
  }

  void _run() {
    final still = widget.still || Motion.reduced(context);
    if (still) {
      _ticker.stop();
      _art?.sample(_clips[widget.mood]!, 0, _pose);
      _frame.value++;
    } else {
      if (!_ticker.isActive) _ticker.start();
      _step();
    }
  }

  void _step() {
    final art = _art;
    if (art == null) return;
    final now = _now;
    final since = now - _moodAt;
    var clip = _clips[widget.mood]!;
    var at = widget.mood == Mood.dancing ? now : now + _offset;
    if (widget.mood == Mood.synced) {
      at = since;
      if (since * 60 >= art.clips['Synced']!.frames) (clip, at) = ('Dancing', now);
    }
    art.sample(clip, at, _pose);
    if (since < _blend) {
      final t = Curves.easeInOutCubic.transform((since / _blend).clamp(0, 1));
      for (var i = 0; i < _pose.length; i++) {
        _pose[i] = _from[i] + (_pose[i] - _from[i]) * t;
      }
    }
    final jump = art.clips['Hype'];
    if (jump != null) art.sample('Hype', math.min(now - _hypeAt, jump.frames / 60), _pose);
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
        size: Size(widget.width, _art == null ? widget.width : widget.width * _art!.size.height / _art!.size.width),
        painter: _art == null ? null : _CharacterPainter(_art!, _pose, _frame),
      ),
    ),
  );
}

class _CharacterPainter extends CustomPainter {
  _CharacterPainter(this.art, this.pose, Listenable frame) : super(repaint: frame);
  final _Art art;
  final List<double> pose;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / art.size.width);
    for (final n in art.root) {
      n.paint(canvas, pose);
    }
  }

  @override
  bool shouldRepaint(_CharacterPainter old) => old.art != art || !identical(old.pose, pose);
}

// ---- The drawing data ----

const _props = ['x', 'y', 'r', 'sx', 'sy', 'o', 't0', 't1'];
const _defaults = [0.0, 0.0, 0.0, 1.0, 1.0, 1.0, 0.0, 0.0];

class _Art {
  _Art(Map<String, dynamic> m) : size = Size((m['w'] as num).toDouble(), (m['h'] as num).toDouble()) {
    root = [for (final n in m['root'] as List) _Part(n as Map<String, dynamic>, rest)];
    (m['anims'] as Map).forEach((name, a) => clips['$name'] = _Clip(a as Map<String, dynamic>));
  }

  final Size size;

  /// Eight numbers for every part that moves.
  final List<double> rest = [];
  late final List<_Part> root;
  final Map<String, _Clip> clips = {};

  void sample(String clip, double seconds, List<double> pose) {
    final c = clips[clip];
    if (c == null) return;
    final frame = seconds * 60;
    final at = c.loop ? frame % c.frames : frame.clamp(0.0, c.frames.toDouble());
    for (final t in c.tracks) {
      pose[t.channel] = t.at(at);
    }
  }
}

class _Part {
  _Part(Map<String, dynamic> m, List<double> rest)
    : id = m['id'] as int?,
      values = [for (final (i, p) in _props.indexed) (m[p] as num?)?.toDouble() ?? _defaults[i]] {
    if (id != null) {
      while (rest.length < (id! + 1) * 8) {
        rest.add(0);
      }
      rest.setRange(id! * 8, id! * 8 + 8, values);
    }
    if (m['d'] case final String d) path = _parse(d);
    if (m['rays'] case final List list) {
      rays = [for (final r in list) (Offset(_n(r, 0), _n(r, 1)), Offset(_n(r, 2), _n(r, 3)))];
    }
    if (m['f'] case final String f) fill = Paint()..color = _color(f);
    if (m['s'] case final String s) {
      stroke = Paint()
        ..color = _color(s)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (m['w'] as num).toDouble()
        ..strokeCap = m['cap'] == 'round' ? StrokeCap.round : StrokeCap.butt
        ..strokeJoin = StrokeJoin.round;
    }
    children = [for (final c in m['c'] as List? ?? const []) _Part(c as Map<String, dynamic>, rest)];
  }

  final int? id;
  final List<double> values;
  ui.Path? path;
  List<(Offset, Offset)>? rays;
  Paint? fill, stroke;
  late final List<_Part> children;

  static double _n(Object? r, int i) => ((r! as List)[i] as num).toDouble();
  static Color _color(String hex) => Color(0xFF000000 | int.parse(hex.substring(1), radix: 16));

  void paint(Canvas canvas, List<double> pose) {
    final v = id == null ? values : pose;
    final o = id == null ? 0 : id! * 8;
    final (sx, sy, opacity) = (v[o + 3], v[o + 4], v[o + 5]);
    if (sx == 0 || sy == 0 || opacity <= 0) return;
    canvas
      ..save()
      ..translate(v[o], v[o + 1]);
    if (v[o + 2] != 0) canvas.rotate(v[o + 2]);
    if (sx != 1 || sy != 1) canvas.scale(sx, sy);
    for (final p in [?fill, ?stroke]) {
      p.color = p.color.withValues(alpha: opacity.clamp(0, 1));
      if (path != null) canvas.drawPath(path!, p);
      final (from, to) = (v[o + 6].clamp(0.0, 1.0), v[o + 7].clamp(0.0, 1.0));
      if (rays != null && to > from) {
        for (final (a, b) in rays!) {
          canvas.drawLine(Offset.lerp(a, b, from)!, Offset.lerp(a, b, to)!, p);
        }
      }
    }
    for (final c in children) {
      c.paint(canvas, pose);
    }
    canvas.restore();
  }

  /// Our own files only use M, L, C and Z with absolute numbers.
  static ui.Path _parse(String d) {
    final path = ui.Path();
    final t = d.split(' ');
    var i = 0;
    double n() => double.parse(t[i++]);
    while (i < t.length) {
      switch (t[i++]) {
        case 'M':
          path.moveTo(n(), n());
        case 'L':
          path.lineTo(n(), n());
        case 'C':
          path.cubicTo(n(), n(), n(), n(), n(), n());
        case 'Z':
          path.close();
      }
    }
    return path;
  }
}

class _Clip {
  _Clip(Map<String, dynamic> m)
    : frames = m['frames'] as int,
      loop = m['loop'] as bool,
      tracks = [for (final t in m['tracks'] as List) _Track(t as List)];
  final int frames;
  final bool loop;
  final List<_Track> tracks;
}

class _Track {
  _Track(List<dynamic> t)
    : channel = (t[0] as int) * 8 + _props.indexOf(t[1] as String),
      keys = [
        for (final k in t[2] as List)
          (
            frame: (k[0] as num).toDouble(),
            value: (k[1] as num).toDouble(),
            hold: k.length == 3,
            ease: k.length == 6 ? Cubic(_d(k, 2), _d(k, 3), _d(k, 4), _d(k, 5)) : null,
          ),
      ];

  static double _d(Object? k, int i) => ((k! as List)[i] as num).toDouble();
  final int channel;
  final List<({double frame, double value, bool hold, Cubic? ease})> keys;

  double at(double frame) {
    if (frame <= keys.first.frame) return keys.first.value;
    for (var i = 1; i < keys.length; i++) {
      final b = keys[i];
      if (frame >= b.frame) continue;
      final a = keys[i - 1];
      if (a.hold) return a.value;
      final t = (frame - a.frame) / (b.frame - a.frame);
      return a.value + (b.value - a.value) * (a.ease?.transform(t) ?? t);
    }
    return keys.last.value;
  }
}
