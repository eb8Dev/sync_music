// Renders every screen to test/shots/ and fails if anything overflows.
//   flutter test test/shots_test.dart --update-goldens
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/main.dart';
import 'package:sync_music/screens/video_stage.dart';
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
  final emoji = File('/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf');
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

class FixedPlayer extends PlayerNotifier {
  @override
  PlayerStatus build() => const PlayerStatus(duration: Duration(milliseconds: 214000), inSync: true, driftMs: 40);
}

void main() {
  late FakeSocket socket;
  setUpAll(() async {
    await loadFonts();
    Cast.read(await File('assets/characters.json').readAsString());
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(390, 844), bool isNew = false, bool last = false, double text = 1}) async {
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
      if (last) ...{'lastPartyId': 'AAAAAA', 'lastPartyName': 'Friday warm-up'},
    });
    socket = FakeSocket()
      ..answer = (e, _) => e == 'GET_PUBLIC_PARTIES'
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
      {'id': '1', 'uid': 'b', 'name': 'Ben', 'avatar': '🎸', 'text': 'who let Dev near the aux'},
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
