/// Plain, immutable data for one party, as the server describes it.
library;

Map<String, dynamic> asMap(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : const {};
List<T> mapList<T>(dynamic v, T Function(Map<String, dynamic>) f) => v is List ? [for (final e in v) f(asMap(e))] : const [];
int? asInt(dynamic v) => v is num ? v.toInt() : null;

class Member {
  final String socketId, uid, name, avatar;
  final bool isHost;

  /// Still in, but the app is closed or behind another one.
  final bool away;
  const Member({
    required this.socketId,
    required this.uid,
    required this.name,
    required this.avatar,
    this.isHost = false,
    this.away = false,
  });
  factory Member.from(Map<String, dynamic> m) => Member(
    socketId: '${m['id'] ?? ''}',
    uid: '${m['userId'] ?? ''}',
    name: '${m['username'] ?? 'Guest'}',
    avatar: '${m['avatar'] ?? '🎧'}',
    isHost: m['isHost'] == true,
    away: m['away'] == true,
  );
}

class Track {
  final String id, videoId, title, artist, addedBy;
  final String? addedByUid;
  final int? durationMs;
  final List<String> voters;
  final int hype;
  final bool mystery, pinned;
  const Track({
    required this.id,
    required this.videoId,
    required this.title,
    this.artist = '',
    this.addedBy = '',
    this.addedByUid,
    this.durationMs,
    this.voters = const [],
    this.hype = 0,
    this.mystery = false,
    this.pinned = false,
  });
  factory Track.from(Map<String, dynamic> m) => Track(
    id: '${m['id']}',
    videoId: '${m['videoId'] ?? _idFromUrl('${m['url'] ?? ''}')}',
    title: '${m['title'] ?? 'Untitled'}',
    artist: '${m['artist'] ?? ''}',
    addedBy: '${m['addedBy'] ?? ''}',
    addedByUid: m['addedByUid'] as String?,
    durationMs: asInt(m['durationMs']),
    voters: [for (final v in (m['voters'] as List? ?? const [])) '$v'],
    hype: asInt(m['hype']) ?? 0,
    mystery: m['mystery'] == true,
    pinned: m['pinnedAt'] != null,
  );
  static String _idFromUrl(String url) => RegExp(r'[A-Za-z0-9_-]{11}(?=$|[?&#])').firstMatch(url)?.group(0) ?? '';
  String get thumb => 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg';
}

/// Where the music is. While playing, position is server time minus [startedAt].
class Playback {
  final bool isPlaying;
  final int index;
  final int startedAt, elapsed;
  const Playback({this.isPlaying = false, this.index = 0, this.startedAt = 0, this.elapsed = 0});
  factory Playback.from(Map<String, dynamic> m) => Playback(
    isPlaying: m['isPlaying'] == true,
    index: asInt(m['currentIndex']) ?? 0,
    startedAt: asInt(m['startedAt']) ?? 0,
    elapsed: asInt(m['elapsed']) ?? 0,
  );
  Duration positionAt(int serverNow) => Duration(milliseconds: isPlaying ? (serverNow - startedAt).clamp(0, 1 << 40) : elapsed);
}

class PartySettings {
  final bool guestControls, guestQueueing, voteSkip, fairQueue, mystery, lights;
  const PartySettings({
    this.guestControls = false,
    this.guestQueueing = true,
    this.voteSkip = true,
    this.fairQueue = false,
    this.mystery = false,
    this.lights = false,
  });
  factory PartySettings.from(Map<String, dynamic> m) => PartySettings(
    guestControls: m['guestControls'] == true,
    guestQueueing: m['guestQueueing'] != false,
    voteSkip: m['voteSkip'] != false,
    fairQueue: m['fairQueue'] == true,
    mystery: m['mystery'] == true,
    lights: m['lights'] == true,
  );
}

class SkipVotes {
  final int votes, required;
  final bool enabled;
  final List<String> voters;
  const SkipVotes({this.votes = 0, this.required = 0, this.enabled = false, this.voters = const []});
  factory SkipVotes.from(Map<String, dynamic> m) => SkipVotes(
    votes: asInt(m['votes']) ?? 0,
    required: asInt(m['required']) ?? 0,
    enabled: m['enabled'] == true,
    voters: [for (final v in (m['voters'] as List? ?? const [])) '$v'],
  );
}

class ChatLine {
  final String id, text;
  final String? uid, name, avatar;
  const ChatLine({required this.id, required this.text, this.uid, this.name, this.avatar});
  bool get isSystem => uid == null;
  factory ChatLine.from(Map<String, dynamic> m) => ChatLine(
    id: '${m['id']}',
    text: '${m['text'] ?? ''}',
    uid: '${m['uid'] ?? ''}',
    name: '${m['name'] ?? 'Guest'}',
    avatar: '${m['avatar'] ?? '🎧'}',
  );
}

class Reveal {
  final String title, addedBy;
  final List<String> winners;
  const Reveal(this.title, this.addedBy, this.winners);
  factory Reveal.from(Map<String, dynamic> m) =>
      Reveal('${m['title']}', '${m['addedBy']}', [for (final w in (m['winners'] as List? ?? const [])) '$w']);
}

class RecapPerson {
  final String name, avatar;
  final int score;
  const RecapPerson(this.name, this.avatar, this.score);
  static RecapPerson? from(dynamic v) {
    if (v is! Map) return null;
    return RecapPerson('${v['name']}', '${v['avatar']}', asInt(v['score']) ?? 0);
  }
}

class Recap {
  final String name;
  final int songs, minutes, people, reactions;
  final String? topEmoji, topTitle, topVideoId, topAddedBy;
  final RecapPerson? topDj, bestGuesser;

  /// Faces of the people who were there.
  final List<String> crowd;

  /// Set when the party saw this year begin.
  final int? newYear;
  const Recap({
    required this.name,
    this.songs = 0,
    this.minutes = 0,
    this.people = 0,
    this.reactions = 0,
    this.topEmoji,
    this.topTitle,
    this.topVideoId,
    this.topAddedBy,
    this.topDj,
    this.bestGuesser,
    this.crowd = const [],
    this.newYear,
  });
  static Recap? from(dynamic v) {
    if (v is! Map) return null;
    final top = v['topTrack'];
    return Recap(
      name: '${v['name'] ?? 'Party'}',
      songs: asInt(v['songs']) ?? 0,
      minutes: asInt(v['minutes']) ?? 0,
      people: asInt(v['people']) ?? 0,
      reactions: asInt(v['reactions']) ?? 0,
      topEmoji: v['topEmoji'] as String?,
      topTitle: top is Map ? top['title'] as String? : null,
      topVideoId: top is Map ? top['videoId'] as String? : null,
      topAddedBy: top is Map ? top['addedBy'] as String? : null,
      topDj: RecapPerson.from(v['topDj']),
      bestGuesser: RecapPerson.from(v['bestGuesser']),
      crowd: mapList(v['crowd'], (p) => '${p['avatar']}'),
      newYear: asInt(v['newYear']),
    );
  }
}

class Room {
  final String id, name, you;
  final bool isMovie, hostPresent;
  final int rev, themeIndex;
  final List<Member> members;
  final List<Track> queue;
  final Playback playback;
  final PartySettings settings;
  final SkipVotes votes;

  /// Server time when the music starts by itself.
  final int? startsAt;

  /// The crew this party belongs to, with everyone in it by public id.
  final ({String id, String name, List<String> members})? crew;

  const Room({
    required this.id,
    required this.name,
    required this.you,
    this.isMovie = false,
    this.hostPresent = true,
    this.rev = 0,
    this.themeIndex = 0,
    this.members = const [],
    this.queue = const [],
    this.playback = const Playback(),
    this.settings = const PartySettings(),
    this.votes = const SkipVotes(),
    this.crew,
    this.startsAt,
  });

  factory Room.from(Map<String, dynamic> m) =>
      Room(id: '${m['id']}', name: '${m['name'] ?? 'Music Party'}', you: '${m['you'] ?? ''}', isMovie: m['mode'] == 'movie').patch(m);

  /// Applies everything in a server patch at once, so a screen never shows half a change.
  Room patch(Map<String, dynamic> p) => Room(
    id: id,
    name: name,
    you: you,
    isMovie: isMovie,
    rev: asInt(p['rev']) ?? rev,
    hostPresent: p['hostPresent'] as bool? ?? hostPresent,
    themeIndex: asInt(p['themeIndex'])?.clamp(0, 4) ?? themeIndex,
    members: p.containsKey('members') ? mapList(p['members'], Member.from) : members,
    queue: p.containsKey('queue') ? mapList(p['queue'], Track.from) : queue,
    playback: p.containsKey('playback') ? Playback.from(asMap(p['playback'])) : playback,
    settings: p.containsKey('settings') ? PartySettings.from(asMap(p['settings'])) : settings,
    votes: p.containsKey('votes') ? SkipVotes.from(asMap(p['votes'])) : votes,
    startsAt: p.containsKey('startsAt') ? asInt(p['startsAt']) : startsAt,
    crew: p.containsKey('crew') ? _crew(p['crew']) : crew,
  );

  static ({String id, String name, List<String> members})? _crew(dynamic v) =>
      v is Map ? (id: '${v['id']}', name: '${v['name']}', members: [for (final m in (v['members'] as List? ?? const [])) '$m']) : null;

  Track? get current => playback.index < queue.length ? queue[playback.index] : null;
  List<Track> get upcoming => queue.skip(playback.index + 1).toList();
  List<Track> get played => queue.take(playback.index).toList();
  Member? get me => members.where((m) => m.uid == you).firstOrNull;
  bool get isHost => me?.isHost ?? false;
  bool get canControl => isHost || settings.guestControls;
  bool get canAdd => isHost || settings.guestQueueing;

  /// Before the first song starts, the party waits in the lobby.
  bool get inLobby => !playback.isPlaying && playback.index == 0 && playback.elapsed == 0;
}
