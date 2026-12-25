// ignore_for_file: invalid_use_of_visible_for_testing_member

// Draws the Play listing from the real screens, with our own cover art and made-up songs.
//   tool/store/make.sh
// writes android/fastlane/metadata/android/en-US/images. Look at them before uploading.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/main.dart';
import 'package:sync_music/screens/video_stage.dart';
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/player.dart';
import 'package:sync_music/state/user.dart';
import '../../test/fake_socket.dart';

const out = 'android/fastlane/metadata/android/en-US/images';

final crowd = [
  member('me', 'Meera', '🎧', host: true),
  member('b', 'Ben', '🐯'),
  member('c', 'Chioma', '🪩'),
  member('d', 'Dev', '🥭'),
  member('e', 'Ela', '🐸'),
  member('f', 'Farah', '🦄'),
];
final songs = [
  track(0, 'Terrace Lights', '🥭 Dev', uid: 'd'),
  track(1, 'Last Local Train', '🐯 Ben', uid: 'b', voters: ['me', 'd', 'e', 'c'], ms: 201000),
  track(2, '2 AM Chai', '🪩 Chioma', uid: 'c', voters: ['b', 'me'], ms: 187000),
  track(3, 'Monsoon Static', '🐸 Ela', uid: 'e', voters: ['d'], ms: 224000),
  track(4, 'Loud in the Kitchen', '🦄 Farah', uid: 'f', ms: 176000),
];
const _covers = [
  (C.violet, C.gold, 'Duo'),
  (C.gold, C.pink, 'Tiger'),
  (C.pink, C.text, 'Disco'),
  (C.blue, C.lime, 'Frog'),
  (C.lime, C.violet, 'Uni'),
];

Future<Uint8List> _png(Size size, double scale, void Function(Canvas) draw) async {
  final r = ui.PictureRecorder();
  draw(Canvas(r)..scale(scale));
  final image = await r.endRecording().toImage((size.width * scale).round(), (size.height * scale).round());
  return (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
}

void _cover(Canvas c, int i) {
  final (back, shape, who) = _covers[i % 5];
  c
    ..drawColor(back, BlendMode.src)
    ..drawCircle(Offset(80 + 30.0 * (i % 3), 60), 46, Paint()..color = shape)
    ..translate(who == 'Duo' ? 30 : 34, who == 'Duo' ? 6 : 0);
  Cast.draw(c, who, width: who == 'Duo' ? 110 : 96, at: 0.3 + i * 0.1);
}

class _Art extends FileService {
  _Art(this.covers);
  final List<Uint8List> covers;
  @override
  Future<FileServiceResponse> get(String url, {Map<String, String>? headers}) async =>
      _ArtResponse(covers[int.parse(RegExp(r'vid0000000(\d)').firstMatch(url)?.group(1) ?? '0') % covers.length]);
}

class _ArtResponse implements FileServiceResponse {
  _ArtResponse(this.bytes);
  final Uint8List bytes;
  @override
  Stream<List<int>> get content => Stream.value(bytes);
  @override
  int get contentLength => bytes.length;
  @override
  int get statusCode => 200;
  @override
  DateTime get validTill => DateTime(2100);
  @override
  String? get eTag => null;
  @override
  String get fileExtension => '.png';
}

/// Stands in for the video: a little music video of our own.
class _Clip extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    c
      ..clipRect(Offset.zero & s)
      ..drawColor(const Color(0xFF34205A), BlendMode.src)
      ..drawCircle(Offset(s.width * 0.5, s.height * 0.62), s.height * 0.5, Paint()..color = C.gold);
    final w = s.height * 1.25;
    c.translate(s.width / 2 - w / 2, s.height * 0.86 - w * 310 / 480);
    Cast.draw(c, 'Duo', width: w, at: 0.3);
  }

  @override
  bool shouldRepaint(_Clip old) => false;
}

class _Player extends PlayerNotifier {
  @override
  PlayerStatus build() => const PlayerStatus(duration: Duration(milliseconds: 214000), inSync: true, driftMs: 20);
}

void main() {
  late FakeSocket socket;
  final shots = <String, ui.Image>{};
  late ui.Image icon;

  setUpAll(() async {
    Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());
    for (final f in ['Anybody', 'Onest']) {
      await (FontLoader(f)..addFont(read('assets/fonts/$f.ttf'))).load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(read('${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf'))).load();
    await (FontLoader('NotoColorEmoji')..addFont(
          read(Platform.isMacOS ? '/System/Library/Fonts/Apple Color Emoji.ttc' : '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf'),
        ))
        .load();
    Cast.read(await File('assets/characters.json').readAsString());
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    final covers = [for (var i = 0; i < 5; i++) await _png(const Size(160, 90), 3, (c) => _cover(c, i))];
    CachedNetworkImageProvider.defaultCacheManager = CacheManager(
      Config('listing', repo: NonStoringObjectProvider(), fileService: _Art(covers)),
    );
    final codec = await ui.instantiateImageCodec(await File('assets/new_sync_music_foreground.png').readAsBytes());
    icon = (await codec.getNextFrame()).image;
    Directory('$out/phoneScreenshots').createSync(recursive: true);
  });

  /// Lets both animations and real files move along.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 16; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> open(WidgetTester t, {bool isNew = false}) async {
    Cast.clock = () => t.binding.clock.now();
    Cast.random = math.Random(3);
    t.view
      ..physicalSize = const Size(390, 742) * 3
      ..devicePixelRatio = 3
      ..padding = const FakeViewPadding(top: 54)
      ..viewPadding = const FakeViewPadding(top: 54);
    addTearDown(t.view.reset);
    for (final channel in ['com.llfbandit.app_links/messages', 'com.llfbandit.app_links/events']) {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    SharedPreferences.setMockInitialValues({
      'userId': 'secret-id',
      if (!isNew) 'username': 'Meera',
      'progress': '{"friends":1,"weeks":2,"best":2}',
      'askedPush': true,
    });
    final names = [
      for (final m in crowd) {'uid': m['userId'], 'name': m['username'], 'avatar': m['avatar']},
    ];
    socket = FakeSocket()
      ..answer = (e, _) => switch (e) {
        'HELLO' => {
          'ok': true,
          'progress': {'friends': 1, 'weeks': 2, 'best': 2},
          'crews': [
            {'id': 'a', 'name': 'Hostel block C', 'live': 'P1AAAA', 'members': names.skip(1).toList()},
            {'id': 'b', 'name': 'Office, after six', 'live': null, 'members': names.reversed.take(4).toList()},
            {'id': 'c', 'name': 'Cousins', 'live': null, 'members': names.skip(2).take(3).toList()},
          ],
        },
        'GET_PUBLIC_PARTIES' => {'ok': true, 'parties': <Object>[]},
        _ => {'ok': true},
      };
    final prefs = await SharedPreferences.getInstance();
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          socketProvider.overrideWithValue(socket),
          pushTokenProvider.overrideWithValue(() async => ''),
          serverUrlProvider.overrideWithValue('https://syncmusic.example'),
          playerProvider.overrideWith(_Player.new),
          videoStageProvider.overrideWithValue(() => CustomPaint(size: Size.infinite, painter: _Clip())),
        ],
        child: const SyncMusicApp(),
      ),
    );
    await settle(t);
  }

  Future<void> enter(WidgetTester t, Map<String, dynamic> snap) async {
    ProviderScope.containerOf(t.element(find.byType(SyncMusicApp))).read(partyProvider.notifier).join('K7RQ2M');
    await t.pump();
    socket.push('PARTY_STATE', snap);
    await settle(t);
  }

  Future<void> keep(WidgetTester t, String name) async {
    shots[name] = (await t.runAsync(() => captureImage(t.element(find.byType(SyncMusicApp)))))!;
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 100));
  }

  testWidgets('screens', (t) async {
    await open(t);
    await enter(t, snapshot(theme: 1, members: crowd, queue: songs, playing: true, elapsed: 83000));
    for (final e in ['🕺', '🔥', '❤️', '🔥']) {
      socket.push('REACTION', {'emoji': e, 'uid': 'c'});
      for (var i = 0; i < 9; i++) {
        await t.pump(const Duration(milliseconds: 33));
      }
    }
    await keep(t, 'room');

    await open(t);
    await enter(t, snapshot(theme: 0, members: crowd, queue: songs));
    await keep(t, 'lobby');

    await open(t);
    await enter(
      t,
      snapshot(
        you: 'c',
        theme: 2,
        members: crowd,
        queue: songs,
        playing: true,
        elapsed: 61000,
        settings: {'fairQueue': true},
        votes: {
          'enabled': true,
          'votes': 2,
          'required': 3,
          'voters': ['b', 'e'],
        },
      ),
    );
    await keep(t, 'queue');

    await open(t);
    await enter(
      t,
      snapshot(
        theme: 3,
        members: crowd,
        queue: [track(0, 'Terrace Lights', '🕵️ Mystery DJ', mystery: true), ...songs.skip(1)],
        playing: true,
        elapsed: 40000,
        settings: {'mystery': true},
      ),
    );
    await t.tap(find.bySemanticsLabel('Guess Dev'));
    await settle(t);
    await keep(t, 'mystery');

    await open(t);
    socket.push('connect');
    await settle(t);
    await t.drag(find.byType(CustomScrollView), const Offset(0, -292));
    await settle(t);
    await keep(t, 'crews');

    await open(t);
    await enter(t, snapshot(theme: 1, members: crowd, queue: songs, playing: true, elapsed: 20000));
    socket.push('PARTY_ENDED', {
      'message': '',
      'recap': {
        'name': 'Farewell, block C',
        'songs': 41,
        'minutes': 152,
        'people': 6,
        'reactions': 934,
        'topEmoji': '🔥',
        'topTrack': {'title': 'Terrace Lights', 'videoId': 'x', 'hype': 88, 'addedBy': '🥭 Dev'},
        'topDj': {'name': 'Dev', 'avatar': '🥭', 'score': 131},
        'crowd': [
          for (final m in [...crowd.reversed, member('x', 'x', '🦎'), member('y', 'y', '👻')])
            {'name': m['username'], 'avatar': m['avatar']},
        ],
      },
    });
    await settle(t);
    // Wait for the song of the night.
    for (var i = 0; i < 43; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    await keep(t, 'film');

    await open(t, isNew: true);
    await t.enterText(find.byType(TextField), 'Meera');
    await t.pump();
    await t.tap(find.bySemanticsLabel('Mango'));
    await settle(t);
    FocusManager.instance.primaryFocus?.unfocus();
    await settle(t);
    await keep(t, 'faces');
  });

  testWidgets('listing', (t) async {
    addTearDown(t.view.reset);
    Future<void> save(Size size, double scale, String file, void Function(Canvas) draw) async =>
        File('$out/$file').writeAsBytesSync((await t.runAsync(() => _png(size, scale, draw)))!);

    void words(Canvas c, String text, TextStyle style, Offset at, {double width = 330}) => (TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: width)).paint(c, at);
    void who(Canvas c, String name, Offset feet, double width, {double at = 0.3, double turn = 0}) {
      c
        ..save()
        ..translate(feet.dx, feet.dy)
        ..rotate(turn)
        ..translate(-width / 2, -width * 196 / 240);
      Cast.draw(c, name, width: width, at: at);
      c.restore();
    }

    final pages = [
      ('room', C.gold, 'Press play.\nEveryone hears it.', ['Beat', 'Mango', 'Tiger']),
      ('lobby', C.lime, 'Send the link.\nThey just walk in.', ['Bolt', 'Boo', 'Slay']),
      ('queue', C.violet, 'Everyone gets\na turn on aux.', ['Frog', 'Glitch', 'Cherry']),
      ('mystery', C.blue, 'Mystery DJ.\nWho queued it?', ['Chill', 'Disco', 'Blaze']),
      ('crews', C.pink, 'One tap calls\nthe whole crew.', ['Tiger', 'Uni', 'Mango']),
      ('film', C.lime, 'Your night,\nready to post.', ['Disco', 'Axo', 'Beat']),
      ('faces', C.gold, 'Pick a face.\nEarn four more.', ['Luna', 'Comet', 'Axo']),
    ];
    for (final (i, (shot, back, title, three)) in pages.indexed) {
      await save(const Size(360, 640), 3, 'phoneScreenshots/${i + 1}_$shot.png', (c) {
        c.drawColor(back, BlendMode.src);
        words(c, title, T.display(28, width: 108, color: C.ink), const Offset(24, 30));
        const left = 45.0, top = 164.0, width = 270.0;
        for (final (n, name) in three.indexed) {
          who(c, name, Offset(98 + n * 82, top + 18), 112, at: 0.3 + n * 0.02);
        }
        final image = shots[shot]!;
        final height = width * image.height / image.width;
        c
          ..drawRRect(
            RRect.fromRectAndRadius(const Rect.fromLTWH(left - 7, top - 7, width + 14, 700), const Radius.circular(41)),
            Paint()..color = C.ink,
          )
          ..save()
          ..clipRRect(RRect.fromRectAndRadius(Rect.fromLTWH(left, top, width, height), const Radius.circular(34)));
        paintImage(
          canvas: c,
          rect: Rect.fromLTWH(left, top, width, height),
          image: image,
          fit: BoxFit.fill,
          filterQuality: FilterQuality.high,
        );
        c.restore();
      });
    }

    await save(const Size(1024, 500), 1, 'featureGraphic.png', (c) {
      c.drawColor(C.pink, BlendMode.src);
      // The loop, holding everyone together.
      const centre = Offset(772, 250);
      for (final (from, color) in [(-2.62, C.ink), (0.52, C.text)]) {
        final paint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 40;
        c.drawArc(Rect.fromCircle(center: centre, radius: 206), from, 2.42, false, paint);
        final end = from + 2.41, o = Offset(math.cos(end), math.sin(end));
        final base = centre + o * 206;
        c.drawPath(Path()..addPolygon([base + o * 42, base + Offset(-o.dy, o.dx) * 78, base - o * 42], true), Paint()..color = color);
      }
      who(c, 'Frog', const Offset(712, 234), 168);
      who(c, 'Uni', const Offset(836, 234), 168, at: 0.32);
      who(c, 'Tiger', const Offset(664, 344), 176, at: 0.3);
      who(c, 'Disco', const Offset(882, 344), 176, at: 0.28);
      who(c, 'Mango', const Offset(773, 356), 206, at: 0.3);
      words(c, 'Press play.\nEveryone\nhears it.', T.display(76, width: 108, color: C.ink), const Offset(48, 84), width: 560);
      paintImage(canvas: c, rect: const Rect.fromLTWH(48, 372, 56, 56), image: icon, filterQuality: FilterQuality.high);
      words(c, 'Sync Music', T.display(34, color: C.ink), const Offset(118, 383), width: 400);
    });
  });
}
