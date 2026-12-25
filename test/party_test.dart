import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_music/core/links.dart';
import 'package:sync_music/core/season.dart';
import 'package:sync_music/core/socket_api.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';
import 'fake_socket.dart';

void main() {
  late FakeSocket socket;
  late ProviderContainer container;
  PartyState state() => container.read(partyProvider);
  PartyNotifier party() => container.read(partyProvider.notifier);

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({'username': 'Meera', 'userId': 'secret-id'});
    socket = FakeSocket();
    container = ProviderContainer(
      overrides: [
        prefsProvider.overrideWithValue(await SharedPreferences.getInstance()),
        socketProvider.overrideWithValue(socket),
        serverUrlProvider.overrideWithValue('https://test'),
      ],
    );
    container.listen(partyProvider, (_, _) {});
    addTearDown(container.dispose);
  });

  Future<void> enter() async {
    socket.answer = (e, _) {
      if (e == 'JOIN_PARTY') socket.push('PARTY_STATE', snapshot(queue: [track(1, 'one', 'x')]));
      return {'ok': true};
    };
    await party().join('K7RQ2M');
  }

  test('joining goes live and remembers the party', () async {
    await enter();
    expect(state().phase, PartyPhase.live);
    expect(state().room!.isHost, true);
    expect(container.read(prefsProvider).getString('lastPartyId'), 'K7RQ2M');
  });

  test('a refused join returns home with the reason', () async {
    socket.answer = (_, _) => {'ok': false, 'code': 'PARTY_NOT_FOUND', 'message': 'Party not found'};
    await expectLater(party().join('ZZZZZZ'), throwsA(isA<CommandException>()));
    expect(state().phase, PartyPhase.none);
  });

  test('patches apply together, repeats are ignored, gaps ask for a resync', () async {
    await enter();
    socket.push('PARTY_PATCH', {
      'rev': 2,
      'queue': [track(1, 'one', 'x'), track(2, 'two', 'y')],
      'playback': {'isPlaying': true, 'currentIndex': 1, 'startedAt': 1, 'elapsed': 0},
    });
    expect(state().room!.current!.title, 'two');
    socket.push('PARTY_PATCH', {'rev': 2, 'queue': <dynamic>[]});
    expect(state().room!.queue.length, 2);
    socket.push('PARTY_PATCH', {'rev': 5, 'queue': <dynamic>[]});
    expect(state().room!.queue.length, 2);
    expect(socket.sent.last.event, 'RESYNC');
  });

  test('a dropped connection rejoins by itself and keeps the chat', () async {
    await enter();
    socket.push('CHAT_MESSAGE', {'id': 'c1', 'uid': 'x', 'name': 'Ben', 'avatar': '🎸', 'text': 'hi'});
    socket.push('disconnect');
    expect(state().phase, PartyPhase.reconnecting);
    socket.push('connect');
    await Future<void>.delayed(Duration.zero);
    expect(state().phase, PartyPhase.live);
    expect(state().chat.single.text, 'hi');
  });

  test('coming back to a party that ended shows that, not an error', () async {
    await enter();
    socket.push('disconnect');
    socket.answer = (e, _) => e == 'JOIN_PARTY' ? {'ok': false, 'code': 'PARTY_NOT_FOUND', 'message': 'x'} : {'ok': true};
    socket.push('connect');
    await Future<void>.delayed(Duration.zero);
    expect(state().phase, PartyPhase.ended);
  });

  test('nothing pulls you back in after leaving', () async {
    await enter();
    party().leave();
    socket.push('PARTY_STATE', snapshot());
    socket.push('PARTY_PATCH', {'rev': 2});
    socket.push('PARTY_ENDED', {'message': 'x'});
    socket.push('connect');
    expect(state().phase, PartyPhase.none);
    expect(state().last!.code, 'K7RQ2M');
  });

  test('ending carries the recap', () async {
    await enter();
    socket.push('PARTY_ENDED', {
      'message': 'done',
      'recap': {
        'name': 'P',
        'songs': 9,
        'people': 3,
        'topDj': {'name': 'Ben', 'avatar': '🎸', 'score': 12},
      },
    });
    expect(state().phase, PartyPhase.ended);
    expect(state().recap!.topDj!.score, 12);
    expect(state().last, null);
  });

  test('stepping out tells the others, and a reconnect in the background says it again', () async {
    await enter();
    party().setAway(true);
    socket.push('PARTY_STATE', snapshot());
    final away = [
      for (final s in socket.sent)
        if (s.event == 'AWAY') (s.data! as Map)['away'],
    ];
    expect(away, [true, true]);
    party().setAway(false);
    socket.push('PARTY_STATE', snapshot());
    expect(socket.sent.where((s) => s.event == 'AWAY'), hasLength(3));
  });

  test('the invite link says who sent it', () async {
    const link = 'https://x.example/join/K7RQ2M?f=0123456789abcdef';
    expect(parsePartyCode(link), 'K7RQ2M');
    expect(parseInviter(link), '0123456789abcdef');
    expect(parseInviter('K7RQ2M'), null);
    await party().join('K7RQ2M', from: parseInviter(link));
    expect((socket.sent.singleWhere((s) => s.event == 'JOIN_PARTY').data! as Map)['from'], '0123456789abcdef');
  });

  test('when the year begins with the first song, the room goes wild', () async {
    await enter();
    final thrown = <String>[];
    party().reactions.listen(thrown.add);
    socket.push('PARTY_PATCH', {'rev': 2, 'startsAt': DateTime(2027).millisecondsSinceEpoch});
    expect(state().room!.startsAt, DateTime(2027).millisecondsSinceEpoch);
    socket.push('PARTY_PATCH', {
      'rev': 3,
      'startsAt': null,
      'playback': {'isPlaying': true, 'currentIndex': 0, 'startedAt': 1, 'elapsed': 0},
    });
    await Future<void>.delayed(const Duration(milliseconds: 500));
    expect(thrown, isNotEmpty);
    expect(state().room!.startsAt, null);
  });

  test('the countdown reads well from days to the last second', () {
    expect(
      [
        for (final s in [200000, 7505, 65, 10, 1, -1]) countdownText(s * 1000),
      ],
      ['2 days', '2:05:05', '1:05', '10', '1', '0'],
    );
    expect(newYearAhead(DateTime(2026, 12, 26)), null);
    expect(newYearAhead(DateTime(2026, 12, 30)), DateTime(2027));
  });
}
