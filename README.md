# Sync Music

Press play. Everyone hears it. A Flutter app that keeps a room of phones on the same second of the same song.

    flutter pub get
    flutter run
    flutter test

Point it at a local server with `--dart-define=SERVER_URL=http://10.0.2.2:3000`. The server lives in [sync-music-server](https://github.com/eb8Dev/sync-music-server), the browser version in [sync-music-web](https://github.com/eb8Dev/sync-music-web).

| Folder | What's in it |
|---|---|
| `lib/core` | Plain Dart: room model, server clock, sync engine, socket. No Flutter, easy to test. |
| `lib/state` | Riverpod notifiers. `party.dart` is the one source of truth for a party. |
| `lib/brand` | Colours, type, motion, and the shared pieces: the loop, the string, reactions. |
| `lib/screens` | One route per place. `party_flow.dart` picks the party view from its phase. |

**After people leave the app** the video shrinks to a floating window (`MainActivity.kt`). YouTube doesn't allow playing where nobody can see the player, so when that is closed or the phone locks, the music stops and the server keeps one quiet notification up to date instead.

**The recap video** is drawn by `lib/brand/film.dart`, set to a tune made in `lib/core/beat.dart`, and encoded by `VideoWriter.kt`. The web site has the same film in `src/lib/film.js`: change both together.

**Privacy policy and terms** live in the web repository, in `legal/`.

**The brand** comes from the icon: two notes, one loop. Blue is you, pink is your people, lime means in sync, gold is the thing to tap. Flat colour only.

**Renders.** `flutter test test/shots_test.dart --update-goldens` draws every main screen into `test/shots/`, and fails if anything overflows. Pixels differ slightly between machines, so redraw them before comparing.
