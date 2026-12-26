import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';
import 'package:uuid/uuid.dart';

/// Playlists kept on this phone.
class PlaylistsNotifier extends Notifier<List<Playlist>> {
  static const _key = 'user_playlists';

  @override
  List<Playlist> build() {
    final saved = ref.read(prefsProvider).getString(_key);
    if (saved == null) return const [];
    try {
      return [for (final p in jsonDecode(saved) as List) Playlist.fromJson(Map<String, dynamic>.from(p))];
    } catch (_) {
      return const [];
    }
  }

  void _set(List<Playlist> next) {
    state = next;
    ref.read(prefsProvider).setString(_key, jsonEncode([for (final p in next) p.toJson()]));
  }

  void _edit(String id, Playlist Function(Playlist) change) => _set([for (final p in state) p.id == id ? change(p) : p]);

  String create(String name) {
    final id = const Uuid().v4();
    _set([...state, Playlist(id: id, name: name, songs: const [])]);
    ref.read(analyticsProvider).log('playlist_made');
    return id;
  }

  void restore(int index, Playlist playlist) => _set([...state]..insert(index.clamp(0, state.length), playlist));

  void delete(String id) => _set(state.where((p) => p.id != id).toList());

  void rename(String id, String name) => _edit(id, (p) => p.copyWith(name: name));

  /// Returns false when the song was already there.
  bool addSong(String id, Song song) {
    final playlist = state.firstWhere((p) => p.id == id);
    if (playlist.songs.any((s) => s.id == song.id)) return false;
    _edit(id, (p) => p.copyWith(songs: [...p.songs, song]));
    return true;
  }

  void removeSong(String id, String songId) => _edit(id, (p) => p.copyWith(songs: p.songs.where((s) => s.id != songId).toList()));

  /// Indexes as given by ReorderableListView.onReorderItem.
  void reorder(String id, int from, int to) => _edit(id, (p) {
    final songs = [...p.songs];
    final song = songs.removeAt(from);
    songs.insert(to, song);
    return p.copyWith(songs: songs);
  });
}

final playlistsProvider = NotifierProvider<PlaylistsNotifier, List<Playlist>>(PlaylistsNotifier.new);
