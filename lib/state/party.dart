import 'dart:async';
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/core/season.dart';
import 'package:sync_music/core/server_clock.dart';
import 'package:sync_music/core/socket_api.dart';
import 'package:sync_music/services/analytics_service.dart';
import 'package:sync_music/services/remote_config_service.dart';
import 'package:sync_music/state/user.dart';

/// Where invite links lead. The site opens the party in any browser, or in the app.
final siteUrlProvider = Provider<String>((ref) => 'https://sync-music-web.vercel.app');
final serverUrlProvider = Provider<String>((ref) => RemoteConfigService().serverUrl);
final socketProvider = Provider<SocketApi>((ref) => IoSocketApi(ref.watch(serverUrlProvider)));
final clockProvider = Provider<ServerClock>((ref) => ServerClock());

/// Such as "android 2.2.0+23". Set in main().
final appProvider = Provider<String>((ref) => '');
final analyticsProvider = Provider<Analytics>(
  (ref) => Analytics(
    prefs: ref.watch(prefsProvider),
    socket: ref.watch(socketProvider),
    userId: ref.read(userProvider).id,
    app: ref.watch(appProvider),
  ),
);

enum PartyPhase { none, joining, live, reconnecting, ended, kicked }

class PartyState {
  final PartyPhase phase;
  final Room? room;
  final List<ChatLine> chat;
  final String? endMessage;
  final Recap? recap;

  /// The last party this phone was in, for the "jump back in" button.
  final ({String code, String name})? last;

  /// Server time when the countdown ends.
  final int? countdownEndsAt;
  final Reveal? reveal;

  /// My guess for the current mystery song: track id and the person's uid.
  final ({String trackId, String uid})? guess;

  const PartyState({
    this.phase = PartyPhase.none,
    this.room,
    this.chat = const [],
    this.endMessage,
    this.recap,
    this.last,
    this.countdownEndsAt,
    this.reveal,
    this.guess,
  });

  PartyState copyWith({
    PartyPhase? phase,
    Room? room,
    List<ChatLine>? chat,
    int? Function()? countdownEndsAt,
    Reveal? Function()? reveal,
    ({String trackId, String uid})? guess,
  }) => PartyState(
    phase: phase ?? this.phase,
    room: room ?? this.room,
    chat: chat ?? this.chat,
    endMessage: endMessage,
    recap: recap,
    last: last,
    countdownEndsAt: countdownEndsAt != null ? countdownEndsAt() : this.countdownEndsAt,
    reveal: reveal != null ? reveal() : this.reveal,
    guess: guess ?? this.guess,
  );
}

/// The single source of truth for the party. The server owns the state; this holds a copy and
/// turns taps into commands.
class PartyNotifier extends Notifier<PartyState> {
  late SocketApi _socket;
  late ServerClock _clock;
  final _reactions = StreamController<String>.broadcast();
  final _jumps = StreamController<String>.broadcast();
  Timer? _pinger, _countdown, _reveal, _party;
  int _systemId = 0;

  /// Reactions from everyone, including me, as they happen.
  Stream<String> get reactions => _reactions.stream;

  /// Who reacted, so their character can jump.
  Stream<String> get jumps => _jumps.stream;

  Analytics get _analytics => ref.read(analyticsProvider);

  @override
  PartyState build() {
    _socket = ref.watch(socketProvider);
    _clock = ref.watch(clockProvider);
    _socket
      ..on('connect', (_) => _onConnect())
      ..on('disconnect', (_) => _onDisconnect())
      ..on('PARTY_STATE', (d) => _onSnapshot(asMap(d)))
      ..on('PARTY_PATCH', (d) => _onPatch(asMap(d)))
      ..on('PARTY_ENDED', (d) {
        final m = asMap(d);
        _finish(PartyPhase.ended, '${m['message'] ?? 'The party is over.'}', recap: Recap.from(m['recap']));
      })
      ..on('KICKED', (d) => _finish(PartyPhase.kicked, '$d'))
      ..on('REPLACED', (_) => _finish(PartyPhase.kicked, 'You joined from somewhere else, so this one stopped.'))
      ..on('CHAT_MESSAGE', (d) => _addChat(ChatLine.from(asMap(d))))
      ..on('INFO', (d) => _addChat(ChatLine(id: 'i${_systemId++}', text: '$d')))
      ..on('REACTION', (d) {
        final m = asMap(d);
        _reactions.add('${m['emoji']}');
        if (m['uid'] case final String uid) _jumps.add(uid);
      })
      ..on('COUNTDOWN', (d) => _onCountdown(asInt(asMap(d)['ms']) ?? 3000))
      ..on('REVEAL', (d) => _onReveal(Reveal.from(asMap(d))));
    ref.onDispose(() {
      _pinger?.cancel();
      _countdown?.cancel();
      _reveal?.cancel();
      _party?.cancel();
      _reactions.close();
      _jumps.close();
    });
    return PartyState(last: _readLast());
  }

  // ---- Last party ----
  ({String code, String name})? _readLast() {
    final prefs = ref.read(prefsProvider);
    final code = prefs.getString('lastPartyId');
    if (code == null) return null;
    return (code: code, name: prefs.getString('lastPartyName') ?? 'Your last party');
  }

  void forgetLast() {
    ref.read(prefsProvider)
      ..remove('lastPartyId')
      ..remove('lastPartyName');
    if (state.phase == PartyPhase.none) state = const PartyState();
  }

  // ---- Connection ----
  void _onConnect() {
    _clock.reset();
    _ping();
    if (state.room != null && (state.phase == PartyPhase.reconnecting || state.phase == PartyPhase.live)) {
      _rejoin(state.room!.id);
    }
  }

  void _onDisconnect() {
    if (state.phase == PartyPhase.live) {
      state = state.copyWith(phase: PartyPhase.reconnecting);
    }
  }

  Future<void> _rejoin(String code) async {
    try {
      await _socket.send('JOIN_PARTY', _identity({'partyId': code}));
    } on CommandException catch (e) {
      if (state.phase != PartyPhase.reconnecting) return;
      if (e.code == 'PARTY_NOT_FOUND') {
        _finish(PartyPhase.ended, 'The party wrapped up while you were away.');
      } else if (e.code == 'KICK_COOLDOWN' || e.code == 'BANNED') {
        _finish(PartyPhase.kicked, e.message);
      } else {
        // Try again while still connected; a new connection starts over by itself.
        await Future<void>.delayed(const Duration(seconds: 3));
        if (ref.mounted && state.phase == PartyPhase.reconnecting && _socket.isConnected) {
          return _rejoin(code);
        }
      }
    }
  }

  bool _away = false;

  /// Tells the others whether this phone is watching. The server follows up with a notification.
  void setAway(bool away) {
    _away = away;
    if (state.phase == PartyPhase.live) _quietly(_do('AWAY', {'away': away}));
  }

  /// Call when the app comes back to the front.
  void wake() {
    if (_socket.isConnected) {
      _clock.reset();
      _ping();
    } else {
      _socket.connect();
    }
  }

  Future<void> _ping() async {
    _pinger?.cancel();
    if (!_socket.isConnected) return;
    // A quick burst to settle the clock, then a slow heartbeat.
    _pinger = Timer(_clock.isSettled ? const Duration(seconds: 15) : const Duration(milliseconds: 700), _ping);
    final sentAt = _clock.localNow;
    try {
      final reply = await _socket.send('PING', sentAt);
      final serverTime = asInt(reply['serverTime']);
      if (serverTime != null) {
        _clock.addSample(sentAt: sentAt, serverTime: serverTime);
      }
    } on CommandException {
      // The next ping will do.
    }
  }

  // ---- State from the server ----
  void _onSnapshot(Map<String, dynamic> m) {
    final wasJoining = state.phase == PartyPhase.joining;
    if (!wasJoining && state.room?.id != m['id']) return; // we left while it was on its way
    _clock.seed(asInt(m['serverTime']) ?? _clock.localNow);
    final room = Room.from(m);
    ref.read(prefsProvider)
      ..setString('lastPartyId', room.id)
      ..setString('lastPartyName', room.name);
    state = PartyState(
      phase: PartyPhase.live,
      room: room,
      chat: wasJoining || state.chat.isEmpty ? mapList(m['chat'], ChatLine.from) : state.chat,
      last: (code: room.id, name: room.name),
      guess: state.guess,
    );
    // The connection can come back by itself while the app is still closed.
    if (_away) setAway(true);
  }

  void _onPatch(Map<String, dynamic> p) {
    final room = state.room;
    if (room == null || state.phase != PartyPhase.live) return;
    final rev = asInt(p['rev']) ?? 0;
    if (rev <= room.rev) return;
    if (rev > room.rev + 1) {
      // We missed one. Ask for the whole picture instead of guessing.
      _quietly(_socket.send('RESYNC', {'partyId': room.id}));
      return;
    }
    final next = room.patch(p);
    if (next.members.length > room.members.length && next.members.length == 2) {
      _analytics.log('party_reached_2_people');
    }
    if (next.playback.isPlaying) _countdown?.cancel();
    if (room.startsAt case final at? when next.playback.isPlaying && startsYear(DateTime.fromMillisecondsSinceEpoch(at))) _celebrate();
    state = state.copyWith(room: next, countdownEndsAt: next.playback.isPlaying ? () => null : null);
  }

  /// A year just began, right on the beat: everyone jumps and the room fills up.
  void _celebrate() {
    var left = 36;
    _party = Timer.periodic(const Duration(milliseconds: 220), (t) {
      _reactions.add(const ['🎆', '🎉', '🥂', '✨'][left % 4]);
      if (left % 4 == 0) state.room?.members.forEach((m) => _jumps.add(m.uid));
      if (--left == 0) t.cancel();
    });
  }

  void _addChat(ChatLine line) {
    if (state.room == null || ref.read(mutedProvider).contains(line.uid)) return;
    final chat = [...state.chat, line];
    state = state.copyWith(chat: chat.length > 200 ? chat.sublist(chat.length - 200) : chat);
  }

  void _onCountdown(int ms) {
    state = state.copyWith(countdownEndsAt: () => _clock.now + ms);
    _countdown?.cancel();
    _countdown = Timer(Duration(milliseconds: ms + 1500), () {
      state = state.copyWith(countdownEndsAt: () => null);
    });
  }

  void _onReveal(Reveal reveal) {
    state = state.copyWith(reveal: () => reveal);
    _reveal?.cancel();
    _reveal = Timer(const Duration(seconds: 6), () {
      state = state.copyWith(reveal: () => null);
    });
  }

  void _finish(PartyPhase phase, String message, {Recap? recap}) {
    if (state.room == null) return;
    _countdown?.cancel();
    final room = state.room;
    ref.read(prefsProvider)
      ..remove('lastPartyId')
      ..remove('lastPartyName');
    state = PartyState(phase: phase, room: room, endMessage: message, recap: recap);
  }

  /// Back to the home screen after a party ended.
  void reset() => state = PartyState(last: _readLast());

  // ---- Joining ----
  Map<String, dynamic> _identity(Map<String, dynamic> data) {
    final user = ref.read(userProvider);
    return {...data, 'v': 2, 'userId': user.id, 'username': user.name, 'avatar': user.avatar};
  }

  int _attempt = 0;

  Future<void> _enter(String event, Map<String, dynamic> data) async {
    if (state.phase == PartyPhase.joining) return;
    final attempt = ++_attempt;
    state = PartyState(phase: PartyPhase.joining, last: state.last);
    try {
      await _socket.ready();
      if (attempt != _attempt) return; // cancelled meanwhile
      await _socket.send(event, _identity(data));
    } on CommandException catch (e) {
      if (attempt != _attempt) return;
      _analytics.log('connect_failed', {'code': e.code});
      if (e.code == 'PARTY_NOT_FOUND' && state.last?.code == data['partyId']) {
        forgetLast();
      }
      state = PartyState(last: _readLast());
      rethrow;
    }
  }

  Future<void> create({required String name, bool isPublic = false, bool movie = false, String? crewId}) async {
    await _enter('CREATE_PARTY', {'name': name, 'isPublic': isPublic, 'mode': movie ? 'movie' : 'party', 'crewId': ?crewId});
    _analytics.log('party_created', {'mode': movie ? 'movie' : 'party'});
  }

  /// [from] is whoever sent the link.
  Future<void> join(String code, {String? from}) async {
    await _enter('JOIN_PARTY', {'partyId': code, 'from': ?from});
    _analytics.log('party_joined');
  }

  void cancelJoin() {
    if (state.phase != PartyPhase.joining) return;
    _attempt++;
    if (_socket.isConnected) _quietly(_socket.send('LEAVE_PARTY'));
    state = PartyState(last: _readLast());
  }

  void leave() {
    if (_socket.isConnected) _quietly(_socket.send('LEAVE_PARTY'));
    _countdown?.cancel();
    state = PartyState(last: _readLast());
  }

  // ---- Commands ----
  Future<void> _do(String event, [Map<String, dynamic> data = const {}]) async {
    final room = state.room;
    if (room == null) return;
    await _socket.send(event, {'partyId': room.id, ...data});
  }

  void _quietly(Future<void> f) => f.then((_) {}, onError: (_) {});

  Future<void> saveCrew(String name) => _do('SAVE_CREW', {'name': name});
  Future<void> joinCrew() => _do('JOIN_CREW');

  /// Sends one person from your crews a notification to come in.
  Future<void> invite(String uid) async {
    await _do('INVITE', {'uid': uid});
    _analytics.log('crewmate_called');
  }

  Future<void> endParty() => _do('END_PARTY');
  Future<void> startWithCountdown() => _do('COUNTDOWN');

  /// The music starts by itself then, for everyone. Null calls it off.
  Future<void> startAt(DateTime? time) => _do('SCHEDULE', {'at': time?.millisecondsSinceEpoch});
  Future<void> togglePlay() => _do(state.room?.playback.isPlaying == true ? 'PAUSE' : 'PLAY');
  Future<void> seek(Duration to) => _do('SEEK', {'position': to.inMilliseconds / 1000});
  Future<void> goTo(int index) => _do('CHANGE_INDEX', {'newIndex': index});
  Future<void> voteSkip() => _do('VOTE_SKIP');

  void trackEnded(String trackId, {bool failed = false}) => _quietly(_do('TRACK_ENDED', {'trackId': trackId, 'failed': failed}));

  Future<void> add({required String videoId, required String title, String artist = '', int? durationMs}) async {
    final first = state.room?.queue.isEmpty ?? false;
    await _do('ADD_TRACK', {
      'track': {'videoId': videoId, 'title': title, 'artist': artist, if (durationMs != null && durationMs > 0) 'durationMs': durationMs},
    });
    _analytics.log(first ? 'first_song_added' : 'song_added');
  }

  Future<void> remove(String trackId) => _do('REMOVE_TRACK', {'trackId': trackId});
  Future<void> upvote(String trackId) => _do('UPVOTE_TRACK', {'trackId': trackId});
  Future<void> playNext(String trackId) => _do('PLAY_NEXT', {'trackId': trackId});
  Future<void> kick(String socketId) => _do('KICK_USER', {'targetId': socketId});

  /// Lands with the support tickets, with what they last said here.
  Future<void> report(String uid, String name) async {
    final said = [
      for (final l in state.chat)
        if (l.uid == uid) l.text,
    ];
    final songs = [
      for (final t in state.room?.queue ?? const <Track>[])
        if (t.addedByUid == uid) t.title,
    ];
    final user = ref.read(userProvider);
    List<String> last(List<String> all) => all.length > 10 ? all.sublist(all.length - 10) : all;
    await _socket.send('SUBMIT_TICKET', {
      'userId': user.id,
      'username': user.name,
      'category': 'Report',
      'subject': 'Report: $name'.characters.take(80).toString(),
      'message': 'Party ${state.room?.id}, person $uid ($name)\nSaid:\n${last(said).join('\n')}\nAdded:\n${last(songs).join('\n')}',
    });
  }

  Future<void> setTheme(int index) => _do('CHANGE_THEME', {'themeIndex': index});
  Future<void> setSetting(String key, bool value) async {
    await _do('UPDATE_SETTINGS', {
      'settings': {key: value},
    });
    if (key == 'lights' && value) _analytics.log('dj_lights_on');
  }

  Future<void> guess(String trackId, String uid) async {
    await _do('GUESS', {'trackId': trackId, 'uid': uid});
    state = state.copyWith(guess: (trackId: trackId, uid: uid));
  }

  Future<void> say(String text) => _do('SEND_MESSAGE', {'message': text});

  void react(String emoji) {
    _reactions.add(emoji);
    if (state.room case final room?) _jumps.add(room.you);
    _quietly(_do('SEND_REACTION', {'emoji': emoji}));
    if (Cast.stickers[emoji] case final name?) _analytics.log('sticker_sent', {'sticker': name});
  }
}

final partyProvider = NotifierProvider<PartyNotifier, PartyState>(PartyNotifier.new);
