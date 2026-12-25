import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/state/party.dart';

class OpenParty {
  final String id, name, nowPlaying;
  final int people, themeIndex;
  final List<String> avatars;
  final bool isPlaying;
  const OpenParty({
    required this.id,
    required this.name,
    required this.nowPlaying,
    required this.people,
    this.themeIndex = 0,
    this.avatars = const [],
    this.isPlaying = false,
  });
  factory OpenParty.from(Map<String, dynamic> m) => OpenParty(
    id: '${m['id']}',
    name: '${m['name']}',
    nowPlaying: '${m['nowPlaying']}',
    people: asInt(m['memberCount']) ?? 0,
    themeIndex: asInt(m['themeIndex'])?.clamp(0, 4) ?? 0,
    avatars: [for (final a in (m['avatars'] as List? ?? const [])) '$a'],
    isPlaying: m['isPlaying'] == true,
  );
}

/// Public parties happening now. Refreshes every 15 seconds while a screen is showing them.
final openPartiesProvider = StreamProvider.autoDispose<List<OpenParty>>((ref) async* {
  final socket = ref.watch(socketProvider);
  var live = true;
  ref.onDispose(() => live = false);
  await socket.ready();
  while (live) {
    if (socket.isConnected) {
      final reply = await socket.send('GET_PUBLIC_PARTIES');
      yield mapList(reply['parties'], OpenParty.from);
    }
    await Future<void>.delayed(const Duration(seconds: 15));
  }
});
