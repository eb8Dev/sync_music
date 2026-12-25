import 'dart:async';
import 'package:sync_music/core/socket_api.dart';

/// A server you control from a test.
class FakeSocket implements SocketApi {
  final handlers = <String, List<void Function(dynamic)>>{};
  final sent = <({String event, Object? data})>[];
  Map<String, dynamic> Function(String event, Object? data)? answer;
  bool connected = true;

  void push(String event, [dynamic data]) {
    for (final h in [...?handlers[event]]) {
      h(data);
    }
  }

  @override
  bool get isConnected => connected;
  @override
  void connect() {}
  @override
  void on(String event, void Function(dynamic) handler) => handlers.putIfAbsent(event, () => []).add(handler);
  @override
  Future<void> ready({Duration timeout = Duration.zero}) async {}
  @override
  Future<Map<String, dynamic>> send(String event, [Object? data]) async {
    sent.add((event: event, data: data));
    final reply = answer?.call(event, data) ?? {'ok': true};
    if (reply['ok'] == false) throw CommandException('${reply['code']}', '${reply['message']}');
    return reply;
  }
}

Map<String, dynamic> member(String uid, String name, String avatar, {bool host = false}) => {
  'id': 's-$uid',
  'userId': uid,
  'username': name,
  'avatar': avatar,
  'isHost': host,
};

Map<String, dynamic> track(
  int n,
  String title,
  String by, {
  String? uid,
  List<String> voters = const [],
  int ms = 214000,
  bool mystery = false,
}) => {
  'id': 't$n',
  'videoId': 'vid0000000$n',
  'title': title,
  'addedBy': by,
  'addedByUid': uid,
  'voters': voters,
  'durationMs': ms,
  'mystery': mystery,
};

Map<String, dynamic> snapshot({
  String you = 'me',
  int rev = 1,
  int theme = 1,
  bool playing = false,
  int index = 0,
  int elapsed = 0,
  List<Map<String, dynamic>>? members,
  List<Map<String, dynamic>> queue = const [],
  Map<String, dynamic> settings = const {},
  Map<String, dynamic> votes = const {},
  List<Map<String, dynamic>> chat = const [],
  int? startsIn,
}) {
  final now = DateTime.now().millisecondsSinceEpoch;
  return {
    'id': 'K7RQ2M',
    'name': "Meera's party",
    'mode': 'party',
    'you': you,
    'rev': rev,
    'serverTime': now,
    'themeIndex': theme,
    'members': members ?? [member('me', 'Meera', '🎧', host: true)],
    'queue': queue,
    'settings': settings,
    'votes': votes,
    'chat': chat,
    'hostPresent': true,
    'startsAt': startsIn == null ? null : now + startsIn,
    'playback': {'isPlaying': playing, 'currentIndex': index, 'startedAt': now - elapsed, 'elapsed': elapsed},
  };
}
