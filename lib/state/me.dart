import 'dart:async';
import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/core/socket_api.dart';
import 'package:sync_music/services/notification_service.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

class Crew {
  final String id, name;
  final List<({String uid, String name, String avatar})> members;

  /// The code of the party they're in right now.
  final String? live;
  const Crew({required this.id, required this.name, this.members = const [], this.live});
  factory Crew.from(Map<String, dynamic> m) => Crew(
    id: '${m['id']}',
    name: '${m['name']}',
    members: mapList(m['members'], (p) => (uid: '${p['uid']}', name: '${p['name']}', avatar: '${p['avatar']}')),
    live: m['live'] as String?,
  );
}

/// What the server remembers about me between parties.
class Me {
  final int friends, weeks, best;

  /// The last year they saw begin at a party.
  final int newYear;
  final List<Crew> crews;
  const Me({this.friends = 0, this.weeks = 0, this.best = 0, this.newYear = 0, this.crews = const []});

  bool has(String face) => switch (Cast.earned[face]) {
    null => true,
    (by: 'friends', :final count) => friends >= count,
    (by: 'newYear', :final count) => newYear >= count,
    (by: _, :final count) => best >= count,
  };

  Me withCrews(List<Crew> crews) => Me(friends: friends, weeks: weeks, best: best, newYear: newYear, crews: crews);

  Me withProgress(Map<String, dynamic> p) => Me(
    friends: asInt(p['friends']) ?? friends,
    weeks: asInt(p['weeks']) ?? weeks,
    best: asInt(p['best']) ?? best,
    newYear: asInt(p['newYear']) ?? newYear,
    crews: crews,
  );
}

class MeNotifier extends Notifier<Me> {
  static const _key = 'progress';
  late SocketApi _socket;
  final _earned = StreamController<String>.broadcast();

  /// Faces, the moment they unlock.
  Stream<String> get earned => _earned.stream;

  @override
  Me build() {
    _socket = ref.watch(socketProvider);
    _socket
      ..on('connect', (_) => refresh())
      ..on('PROGRESS', (d) => _progress(asMap(d)));
    ref.onDispose(_earned.close);
    final saved = ref.read(prefsProvider).getString(_key);
    return saved == null ? const Me() : const Me().withProgress(asMap(jsonDecode(saved)));
  }

  void _progress(Map<String, dynamic> p, {List<Crew>? crews}) {
    final before = state;
    final next = before.withProgress(p);
    state = next.withCrews(crews ?? before.crews);
    ref
        .read(prefsProvider)
        .setString(_key, jsonEncode({'friends': next.friends, 'weeks': next.weeks, 'best': next.best, 'newYear': next.newYear}));
    for (final face in Cast.earned.keys) {
      if (before.has(face) || !next.has(face)) continue;
      _earned.add(face);
      ref.read(analyticsProvider).log('face_earned', {'face': Cast.nameFor(face)});
    }
  }

  /// Tells the server who and where we are, and gets crews and progress back.
  Future<void> refresh() async {
    if (!_socket.isConnected) return;
    try {
      final reply = await _socket.send('HELLO', {
        'userId': ref.read(userProvider).id,
        'token': await ref.read(pushTokenProvider)(),
        'app': ref.read(appProvider),
      });
      if (ref.mounted && reply['crews'] is List) _progress(asMap(reply['progress']), crews: mapList(reply['crews'], Crew.from));
    } on CommandException {
      // The next connection tries again.
    }
  }

  Future<void> leaveCrew(String id) async {
    await _socket.send('LEAVE_CREW', {'userId': ref.read(userProvider).id, 'crewId': id});
    state = state.withCrews([...state.crews.where((c) => c.id != id)]);
  }
}

final pushTokenProvider = Provider<Future<String> Function()>((ref) => NotificationService().token);
final meProvider = NotifierProvider<MeNotifier, Me>(MeNotifier.new);
