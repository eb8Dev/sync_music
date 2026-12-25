import 'package:flutter_test/flutter_test.dart';
import 'package:sync_music/core/links.dart';
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/core/server_clock.dart';
import 'package:sync_music/core/sync_engine.dart';
import 'package:sync_music/services/lyrics_service.dart';

void main() {
  test('party codes from anything people paste', () {
    for (final s in [
      'k7rq2m',
      ' K7RQ2M ',
      'syncmusic://join/K7RQ2M',
      'syncmusic://k7rq2m',
      'https://x.com/join/K7RQ2M',
      'https://x.com/j/k7rq2m?a=1',
      'Listen with me on Sync Music. Same song, same second: https://sync.onrender.com/join/K7RQ2M',
    ]) {
      expect(parsePartyCode(s), 'K7RQ2M', reason: s);
    }
    for (final s in ['', 'hello there', 'https://youtube.com/watch?v=abc', 'K7RQ2', 'K7RQ2MM']) {
      expect(parsePartyCode(s), null, reason: s);
    }
  });

  test('clock trusts the fastest round trip', () {
    var local = 1000000;
    final clock = ServerClock(() => local);
    const ahead = 5000;
    void ping(int there, int back) {
      final sent = local;
      local += there;
      final server = local + ahead;
      local += back;
      clock.addSample(sentAt: sent, serverTime: server);
    }

    ping(900, 100); // lopsided and slow
    ping(20, 24);
    ping(400, 30);
    expect(clock.now - (local + ahead), inInclusiveRange(-3, 3));
  });

  test('sync engine learns the cost of a seek and settles', () {
    final engine = SyncEngine();
    // A phone that loses 900 ms on every seek.
    var actualLag = -5000, now = 0, seeks = 0;
    for (var i = 0; i < 120; i++) {
      now += 500;
      final target = 60000 + now;
      final seek = engine.check(targetMs: target, actualMs: target + actualLag, now: now);
      if (seek != null) {
        seeks++;
        actualLag = seek - target - 900;
      }
    }
    expect(actualLag.abs(), lessThanOrEqualTo(SyncEngine.toleranceMs));
    expect(engine.inSync, true);
    expect(seeks, lessThanOrEqualTo(4));
  });

  test('sync engine backs off when seeking does not help', () {
    final engine = SyncEngine();
    var seeks = 0;
    for (var now = 0; now < 120000; now += 500) {
      if (engine.check(targetMs: 90000 + now, actualMs: 0, now: now) != null) seeks++;
    }
    expect(seeks, lessThan(8)); // an ad: position stuck at zero
  });

  test('timed lyrics only for the same recording', () {
    final results = [
      {'duration': 200, 'syncedLyrics': '[00:01.50]one\n[01:02.00]two', 'plainLyrics': 'one\ntwo'},
    ];
    final match = LyricsService.pick(results, 201000)!;
    expect(match.synced.map((l) => l.at.inMilliseconds), [1500, 62000]);
    expect(LyricsService.pick(results, 260000)!.isSynced, false);
    expect(LyricsService.pick(const [], 1000), null);
  });

  test('titles are cleaned for lyrics search', () {
    expect(LyricsService.cleanTitle('Arijit Singh - Kesariya (Official Video) | Brahmastra [4K]'), 'Arijit Singh - Kesariya');
    expect(LyricsService.cleanTitle('Blinding Lights - Lyrics'), 'Blinding Lights');
  });

  test('song lengths, old and new', () {
    Song s(String d) => Song(id: 'a', title: 't', url: 'u', thumbnail: '', duration: d);
    expect(s('0:03:05.000000').durationMs, 185000);
    expect(s('3:05').durationLabel, '3:05');
    expect(s('1:02:03').durationLabel, '1:02:03');
    expect(s('null').durationMs, null);
  });
}
