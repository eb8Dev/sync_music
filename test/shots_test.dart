// Renders every screen to test/shots/ and fails if anything overflows.
//   flutter test test/shots_test.dart --update-goldens
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file/file.dart' as cache_file;
import 'package:file/local.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/film.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/core/season.dart';
import 'package:sync_music/services/native.dart';
import 'package:sync_music/main.dart';
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/screens/room_panels.dart';
import 'package:sync_music/screens/scan.dart';
import 'package:sync_music/screens/video_stage.dart';
import 'package:sync_music/services/youtube_service.dart';
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/player.dart';
import 'package:sync_music/state/user.dart';
import 'fake_socket.dart';

Future<void> loadFonts() async {
  Future<ByteData> read(String path) async => ByteData.sublistView(await File(path).readAsBytes());
  await (FontLoader('Anybody')..addFont(read('assets/fonts/Anybody.ttf'))).load();
  await (FontLoader('Onest')..addFont(read('assets/fonts/Onest.ttf'))).load();
  final flutter = Platform.environment['FLUTTER_ROOT'];
  final icons = File('$flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) await (FontLoader('MaterialIcons')..addFont(read(icons.path))).load();
  final emoji = File(
    Platform.isMacOS ? '/System/Library/Fonts/Apple Color Emoji.ttc' : '/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf',
  );
  if (emoji.existsSync()) await (FontLoader('NotoColorEmoji')..addFont(read(emoji.path))).load();
}

final crowd = [
  member('me', 'Meera', '🎧', host: true),
  member('b', 'Ben', '🐯'),
  member('c', 'Chioma', '🪩'),
  member('d', 'Dev', '🥭'),
  member('e', 'Ela', '🐸'),
];
final songs = [
  track(1, 'Kesariya, full song from Brahmastra', '🐯 Ben', uid: 'b'),
  track(2, 'Espresso', '🪩 Chioma', uid: 'c', voters: ['me', 'd', 'e'], ms: 175000),
  track(3, 'Naatu Naatu', '🥭 Dev', uid: 'd', voters: ['b'], ms: 211000),
  track(4, 'Not Like Us', '🎧 Meera', uid: 'me', ms: 274000),
  track(5, 'Blinding Lights', '🐸 Ela', uid: 'e', ms: 200000),
];

final found = [
  Song.video(videoId: 'aaaaaaaaaaa', title: 'Kesariya', artist: 'Arijit Singh', durationMs: 268000),
  Song.video(videoId: 'bbbbbbbbbbb', title: 'Espresso', artist: 'Sabrina Carpenter', durationMs: 175000),
  Song.video(videoId: 'ccccccccccc', title: 'Naatu Naatu', artist: 'Rahul Sipligunj, Kaala Bhairava', durationMs: 211000),
  Song.video(videoId: 'ddddddddddd', title: 'Blinding Lights', artist: 'The Weeknd', durationMs: 200000),
];

class FixedYouTube extends YouTubeService {
  FixedYouTube() : super('');
  @override
  Future<List<Song>> search(String query, {bool movie = false}) async => found;
}

class FixedPlayer extends PlayerNotifier {
  @override
  PlayerStatus build() => const PlayerStatus(duration: Duration(milliseconds: 214000), inSync: true, driftMs: 40);
}

class _TempFiles implements FileSystem {
  @override
  Future<cache_file.File> createFile(String name) async => const LocalFileSystem().systemTempDirectory.childFile(name);
}

class _Sheet extends CustomPainter {
  _Sheet(this.film, this.times);
  final RecapFilm film;
  final List<double> times;
  @override
  void paint(Canvas canvas, Size size) {
    for (final (i, t) in times.indexed) {
      canvas
        ..save()
        ..translate((i % 4) * 360, (i ~/ 4) * 640);
      film.paint(canvas, t);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Sheet old) => true;
}

/// Song positions come from the real clock, so a progress bar may end a pixel further along.
class NearEnough extends LocalFileComparator {
  NearEnough(super.testFile);
  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(imageBytes, await getGoldenBytes(golden));
    if (result.passed || result.diffPercent < 0.001) return true;
    throw FlutterError(await generateFailureOutput(result, golden, basedir));
  }
}

final people = [
  {'uid': 'b', 'name': 'Ben', 'avatar': '🐯'},
  {'uid': 'c', 'name': 'Chioma', 'avatar': '🪩'},
  {'uid': 'd', 'name': 'Dev', 'avatar': '🥭'},
  {'uid': 'e', 'name': 'Ela', 'avatar': '🦎'},
];

void main() {
  late FakeSocket socket;
  setUpAll(() async {
    goldenFileComparator = NearEnough(Uri.file('${Directory.current.path}/test/shots_test.dart'));
    await loadFonts();
    // The usual cache needs a database plugin that isn't there on every machine.
    CachedNetworkImageProvider.defaultCacheManager = CacheManager(
      Config('test', repo: NonStoringObjectProvider(), fileSystem: _TempFiles()),
    );
    Cast.read(await File('assets/characters.json').readAsString());
  });

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool isNew = false,
    bool last = false,
    bool lists = false,
    DateTime? date,
    double text = 1,
  }) async {
    Cast.clock = () => tester.binding.clock.now();
    Cast.random = math.Random(7);
    today = () => date ?? DateTime(2026, 11, 3);
    timeOf = (_) => const TimeOfDay(hour: 4, minute: 8);
    tester.view.physicalSize = size * 2;
    tester.view.devicePixelRatio = 2;
    tester.platformDispatcher.textScaleFactorTestValue = text;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    for (final channel in ['com.llfbandit.app_links/messages', 'com.llfbandit.app_links/events']) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(channel), (_) async => null);
    }
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (_) async => Directory.systemTemp.path,
    );
    SharedPreferences.setMockInitialValues({
      'userId': 'secret-id',
      if (!isNew) 'username': 'Meera',
      if (lists)
        'user_playlists': jsonEncode([
          Playlist(id: 'p1', name: 'Terrace, 2 am', songs: found).toJson(),
          Playlist(id: 'p2', name: 'Bus back from Goa', songs: found.take(2).toList()).toJson(),
        ]),
      if (last) ...{'lastPartyId': 'AAAAAA', 'lastPartyName': 'Friday warm-up'},
    });
    socket = FakeSocket()
      ..answer = (e, _) => e == 'HELLO'
          ? {
              'ok': true,
              'progress': {'friends': 1, 'weeks': 3, 'best': 3},
              'crews': [
                {'id': 'c1', 'name': 'Hostel block C', 'live': 'P1AAAA', 'members': people},
                {'id': 'c2', 'name': 'Office, after six', 'live': null, 'members': people.take(2).toList()},
              ],
            }
          : e == 'GET_PUBLIC_PARTIES'
          ? {
              'ok': true,
              'parties': [
                {
                  'id': 'P1AAAA',
                  'name': 'Hostel block C',
                  'nowPlaying': 'Naatu Naatu',
                  'memberCount': 14,
                  'themeIndex': 3,
                  'avatars': ['👾', '🍒', '🔥'],
                  'isPlaying': true,
                },
                {
                  'id': 'P2AAAA',
                  'name': 'study but make it loud',
                  'nowPlaying': 'Espresso',
                  'memberCount': 3,
                  'themeIndex': 2,
                  'avatars': ['👻', '😎', '🤖'],
                  'isPlaying': false,
                },
              ],
            }
          : {'ok': true};
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          prefsProvider.overrideWithValue(prefs),
          socketProvider.overrideWithValue(socket),
          serverUrlProvider.overrideWithValue('https://syncmusic.example'),
          pushTokenProvider.overrideWithValue(() async => ''),
          youtubeProvider.overrideWithValue(FixedYouTube()),
          playerProvider.overrideWith(FixedPlayer.new),
          videoStageProvider.overrideWithValue(
            () => const ColoredBox(
              color: Colors.black,
              child: Center(child: Icon(Icons.play_arrow, color: C.soft, size: 60)),
            ),
          ),
        ],
        child: const SyncMusicApp(),
      ),
    );
    await tester.runAsync(
      () => precacheImage(const AssetImage('assets/new_sync_music_foreground.png'), tester.element(find.byType(SyncMusicApp))),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 80));
    }
  }

  Future<void> enter(WidgetTester tester, Map<String, dynamic> snap) async {
    final container = ProviderScope.containerOf(tester.element(find.byType(SyncMusicApp)));
    container.read(partyProvider.notifier).join('K7RQ2M');
    await tester.pump();
    socket.push('PARTY_STATE', snap);
    await settle(tester);
  }

  Future<void> shot(WidgetTester tester, String name) => expectLater(find.byType(SyncMusicApp), matchesGoldenFile('shots/$name.png'));

  /// Lets timers and tickers finish so the test can end.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 100));
  }

  testWidgets('welcome', (t) async {
    await open(t, isNew: true);
    await shot(t, 'welcome');
    await close(t);
  });

  testWidgets('home', (t) async {
    await open(t, last: true);
    await shot(t, 'home');
    await t.tap(find.bySemanticsLabel('Start a party'));
    await settle(t);
    await shot(t, 'start');
    await close(t);
  });

  testWidgets('joining', (t) async {
    await open(t);
    final container = ProviderScope.containerOf(t.element(find.byType(SyncMusicApp)));
    container.read(partyProvider.notifier).join('K7RQ2M');
    await t.pump();
    await t.pump(const Duration(milliseconds: 260));
    await shot(t, 'flood');
    await settle(t);
    await t.pump(const Duration(seconds: 5));
    await settle(t);
    await shot(t, 'joining');
    await close(t);
  });

  testWidgets('lobby', (t) async {
    await open(t);
    await enter(t, snapshot(members: crowd, queue: songs.take(2).toList(), theme: 0));
    await shot(t, 'lobby');
    socket.push('COUNTDOWN', {'ms': 3000});
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    await shot(t, 'countdown');
    await close(t);
  });

  testWidgets('room', (t) async {
    await open(t);
    await enter(t, snapshot(members: crowd, queue: songs, playing: true, elapsed: 83000));
    for (final e in ['🔥', '❤️', '🔥', '🕺']) {
      socket.push('REACTION', {'emoji': e});
    }
    await t.pump(const Duration(milliseconds: 60));
    await t.pump(const Duration(milliseconds: 33));
    for (var i = 0; i < 20; i++) {
      await t.pump(const Duration(milliseconds: 33));
    }
    await shot(t, 'room');
    await t.tap(find.bySemanticsLabel('Party settings'));
    await settle(t);
    await shot(t, 'rules');
    await close(t);
  });

  testWidgets('guest with votes and chat', (t) async {
    await open(t);
    final chat = [
      {'id': '1', 'uid': 'b', 'name': 'Ben', 'avatar': '🐯', 'text': 'who let Dev near the aux'},
      {'id': '2', 'uid': 'd', 'name': 'Dev', 'avatar': '🥭', 'text': 'you will thank me at the drop'},
      {'id': '3', 'uid': 'd', 'name': 'Dev', 'avatar': '🥭', 'text': 'wait for it'},
      {'id': '4', 'uid': 'c', 'name': 'Chioma', 'avatar': '🪩', 'text': 'ok fine this goes hard'},
    ];
    await enter(
      t,
      snapshot(
        you: 'c',
        theme: 2,
        members: crowd,
        queue: songs,
        playing: true,
        elapsed: 20000,
        chat: chat,
        votes: {
          'enabled': true,
          'votes': 1,
          'required': 3,
          'voters': ['b'],
        },
      ),
    );
    await t.tap(find.bySemanticsLabel(RegExp('^Chat')));
    await settle(t);
    await shot(t, 'chat');
    await close(t);
  });

  testWidgets('mystery', (t) async {
    await open(t);
    final hidden = [track(1, 'Kesariya', '🕵️ Mystery DJ', mystery: true), ...songs.skip(1)];
    await enter(t, snapshot(theme: 3, members: crowd, queue: hidden, playing: true, elapsed: 20000, settings: {'mystery': true}));
    await shot(t, 'mystery');
    await close(t);
  });

  testWidgets('crews on the home screen', (t) async {
    await open(t);
    socket.push('connect');
    await settle(t);
    // Two were just earned: say so, one after the other.
    await shot(t, 'earned');
    while (find.text('Later').evaluate().isNotEmpty) {
      await t.tap(find.text('Later').last);
      await settle(t);
    }
    await t.drag(find.byType(CustomScrollView), const Offset(0, -300));
    await settle(t);
    await shot(t, 'crews');
    await t.tap(find.text('Call them in'));
    await settle(t);
    expect((socket.sent.singleWhere((s) => s.event == 'CREATE_PARTY').data! as Map)['crewId'], 'c2');
    await close(t);
  });

  testWidgets('call one person in', (t) async {
    await open(t);
    socket.push('connect');
    await settle(t);
    while (find.text('Later').evaluate().isNotEmpty) {
      await t.tap(find.text('Later').last);
      await settle(t);
    }
    await enter(t, snapshot(members: [member('me', 'Meera', '🎧', host: true), member('b', 'Ben', '🐯')]));
    await t.tap(find.text('Tap to invite'));
    await settle(t);
    expect(find.text('Ben'), findsNothing); // already here
    await t.tap(find.text('Dev'));
    await settle(t);
    expect((socket.sent.singleWhere((s) => s.event == 'INVITE').data! as Map)['uid'], 'd');
    expect(find.text('Called Dev in.'), findsOneWidget);
    await shot(t, 'call_in');
    final hello = socket.answer!;
    socket.answer = (e, d) => e == 'INVITE' ? {'ok': false, 'code': 'UNREACHABLE', 'message': 'Their notifications are off.'} : hello(e, d);
    await t.tap(find.text('Ela'));
    await settle(t);
    expect(find.text('Their notifications are off.'), findsOneWidget);
    await close(t);
  });

  testWidgets('DJ lights and stickers', (t) async {
    await open(t);
    await enter(t, snapshot(theme: 0, members: crowd, queue: songs, playing: true, elapsed: 20000, settings: {'lights': true}));
    for (final name in ['On fire', 'Love it', 'Sobbing', 'I’m dead', 'Dance']) {
      await t.tap(find.bySemanticsLabel('React: $name').first, warnIfMissed: false);
      await t.pump(const Duration(milliseconds: 150));
    }
    await t.pump(const Duration(milliseconds: 500));
    expect(socket.sent.where((s) => s.event == 'SEND_REACTION').map((s) => (s.data! as Map)['emoji']).first, '🔥');
    await shot(t, 'lights');
    await close(t);
  });

  testWidgets('small window shows only the video', (t) async {
    await open(t);
    await enter(t, snapshot(members: crowd, queue: songs, playing: true, elapsed: 20000));
    showPeople(t.element(find.text('Up next')));
    await settle(t);
    Native.floating.value = true;
    await settle(t);
    expect(find.text("Who's here"), findsNothing);
    expect(find.text('Up next'), findsNothing);
    Native.floating.value = false;
    await settle(t);
    expect(find.text('Up next'), findsOneWidget);
    await close(t);
  });

  testWidgets('new year', (t) async {
    await open(t, date: DateTime(2026, 12, 29, 20));
    await shot(t, 'ny_home');
    await t.tap(find.bySemanticsLabel(RegExp('first second of 2027')));
    await settle(t);
    final sent = socket.sent.map((s) => s.event);
    expect(sent, contains('CREATE_PARTY'));
    socket.push('PARTY_STATE', snapshot(theme: 4, members: crowd, queue: songs, startsIn: 3 * 3600000 + 754000));
    await settle(t);
    await shot(t, 'ny_lobby');
    await t.tap(find.text('Change the time'));
    await settle(t);
    await shot(t, 'ny_time');
    await t.tap(find.text('No set time'));
    await settle(t);
    expect((socket.sent.lastWhere((s) => s.event == 'SCHEDULE').data! as Map)['at'], null);
    socket.push('PARTY_PATCH', {'rev': 2, 'startsAt': DateTime.now().millisecondsSinceEpoch + 7000});
    await settle(t);
    await shot(t, 'ny_last');
    await close(t);
  });

  testWidgets('recap film', (t) async {
    final film = RecapFilm(
      Recap(
        name: "Meera's party on the roof",
        songs: 23,
        minutes: 84,
        people: 7,
        reactions: 312,
        topEmoji: '🔥',
        topTitle: 'Naatu Naatu',
        topDj: const RecapPerson('Dev', '🥭', 131),
        crowd: const ['🥭', '🐯', '🪩', '🎧', '🐸', '🦎', '🦄'],
      ),
      1,
      logo: await t.runAsync(() async {
        final codec = await ui.instantiateImageCodec(await File('assets/new_sync_music_foreground.png').readAsBytes(), targetWidth: 160);
        return (await codec.getNextFrame()).image;
      }),
    );
    t.view.physicalSize = const Size(1440, 1280);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    const times = [0.3, 1.2, 1.8, 2.2, 4.0, 6.3, 7.3, 9.0];
    await t.pumpWidget(
      Center(
        child: CustomPaint(size: const Size(1440, 1280), painter: _Sheet(film, times)),
      ),
    );
    await expectLater(find.byType(CustomPaint).first, matchesGoldenFile('shots/film.png'));
    final ny = RecapFilm(
      const Recap(
        name: "Meera's",
        songs: 31,
        people: 6,
        minutes: 142,
        topTitle: 'Terrace Lights',
        topDj: RecapPerson('Dev', '🥭', 9),
        crowd: ['🎆', '🐯', '🪩', '🎧', '🐸', '🥭'],
        newYear: 2027,
      ),
      4,
      logo: film.logo,
    );
    await t.pumpWidget(
      Center(
        child: CustomPaint(size: const Size(1440, 1280), painter: _Sheet(ny, times)),
      ),
    );
    await expectLater(find.byType(CustomPaint).first, matchesGoldenFile('shots/ny_film.png'));
  });

  testWidgets('recap', (t) async {
    await open(t);
    await enter(t, snapshot(members: crowd, queue: songs, playing: true, elapsed: 20000));
    socket.push('PARTY_ENDED', {
      'message': 'done',
      'recap': {
        'name': "Meera's party",
        'songs': 23,
        'minutes': 84,
        'people': 5,
        'reactions': 312,
        'topEmoji': '🔥',
        'topTrack': {'title': 'Naatu Naatu', 'videoId': 'x', 'hype': 88, 'addedBy': '🥭 Dev'},
        'topDj': {'name': 'Dev', 'avatar': '🥭', 'score': 131},
        'bestGuesser': {'name': 'Chioma', 'avatar': '🪩', 'score': 6},
        'crowd': [
          for (final a in ['🥭', '🐯', '🪩', '🎧', '🐸', '🦎', '🦄']) {'avatar': a, 'name': 'x'},
        ],
      },
    });
    await settle(t);
    await shot(t, 'recap');
    await close(t);
  });

  testWidgets('landscape lobby', (t) async {
    await open(t, size: const Size(740, 360));
    await enter(t, snapshot(members: crowd, queue: songs));
    await shot(t, 'landscape_lobby');
    await close(t);
  });

  testWidgets('landscape', (t) async {
    await open(t, size: const Size(844, 390));
    await enter(t, snapshot(members: crowd, queue: songs, playing: true, elapsed: 20000));
    await shot(t, 'landscape');
    await close(t);
  });

  testWidgets('home menus', (t) async {
    await open(t, lists: true);
    Future<void> back() async {
      await t.tap(find.bySemanticsLabel('Back').last);
      await settle(t);
    }

    await t.tap(find.bySemanticsLabel('My playlists'));
    await settle(t);
    await shot(t, 'playlists');
    await t.tap(find.bySemanticsLabel(RegExp('^Terrace')));
    await settle(t);
    await shot(t, 'playlist');
    await back();
    await back();
    await t.tap(find.bySemanticsLabel('Settings'));
    await settle(t);
    await shot(t, 'settings');
    await t.tap(find.text('Get help or send an idea'));
    await settle(t);
    await shot(t, 'support');
    await close(t);
  });

  testWidgets('scan', (t) async {
    await open(t);
    Navigator.of(t.element(find.bySemanticsLabel('Settings'))).push(MaterialPageRoute<void>(builder: (_) => const ScanScreen()));
    await settle(t);
    await shot(t, 'scan');
    await close(t);
  });

  testWidgets('party panels', (t) async {
    await open(t, lists: true);
    await enter(t, snapshot(members: crowd, queue: songs, theme: 0));
    Future<void> shut() async {
      await t.tapAt(const Offset(195, 20));
      await settle(t);
    }

    await t.tap(find.bySemanticsLabel(RegExp('Add songs')).last);
    await settle(t);
    await shot(t, 'add');
    await t.enterText(find.byType(TextField).last, 'party');
    await settle(t);
    await shot(t, 'search');
    await shut();
    final context = t.element(find.text('K7RQ2M').first);
    showPeople(context);
    await settle(t);
    await shot(t, 'people');
    await t.tap(find.byIcon(Icons.more_horiz_rounded).at(3));
    await settle(t);
    await shot(t, 'person');
    await t.tap(find.text('Report'));
    await settle(t);
    await t.tap(find.text('Report').last);
    await settle(t);
    final report = socket.sent.singleWhere((s) => s.event == 'SUBMIT_TICKET').data! as Map;
    expect(report['category'], 'Report');
    expect(report['message'], contains('Naatu Naatu'));
    final container = ProviderScope.containerOf(t.element(find.byType(SyncMusicApp)));
    expect(container.read(mutedProvider), {'d'});
    for (final uid in ['d', 'b']) {
      socket.push('CHAT_MESSAGE', {'id': 'x$uid', 'uid': uid, 'name': uid, 'avatar': '🥭', 'text': 'hi'});
    }
    expect(container.read(partyProvider).chat.map((l) => l.uid), ['b']);
    await shut();
    await t.tap(find.text('Tap to invite'));
    await settle(t);
    while (find.text('Later').evaluate().isNotEmpty) {
      await t.tap(find.text('Later').last);
      await settle(t);
    }
    await shot(t, 'invite');
    await close(t);
  });

  testWidgets('kicked', (t) async {
    await open(t);
    await enter(t, snapshot(you: 'c', members: crowd, queue: songs));
    socket.push('KICKED', 'The host removed you. You can come back in 5 minutes.');
    await settle(t);
    await shot(t, 'kicked');
    await close(t);
  });

  testWidgets('small phone, large text: nothing overflows', (t) async {
    await open(t, size: const Size(320, 568), text: 1.35);
    await enter(t, snapshot(members: crowd, queue: songs, playing: true, elapsed: 20000));
    await shot(t, 'small_room');
    await close(t);
    await open(t, size: const Size(320, 568), text: 1.35, last: true);
    await shot(t, 'small_home');
    await enter(t, snapshot(members: crowd, queue: songs));
    await shot(t, 'small_lobby');
    await close(t);
  });
}
