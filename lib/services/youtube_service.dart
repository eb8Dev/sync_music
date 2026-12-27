import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/state/party.dart';
import 'package:youtube_explode_dart/youtube_explode_dart.dart';

final youtubeProvider = Provider<YouTubeService>((ref) {
  final service = YouTubeService(ref.watch(serverUrlProvider));
  ref.onDispose(service.dispose);
  return service;
});

/// Finds videos. Asks our server first, which uses the official YouTube API, and falls back to
/// searching from the phone when the server has no key or has used up its daily quota.
class YouTubeService {
  YouTubeService(this._server);
  final String _server;
  final _http = http.Client();
  final _yt = YoutubeExplode();
  DateTime _serverAgainAt = DateTime(0);

  static String? playlistId(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || !uri.host.contains('youtube.com')) return null;
    final id = uri.queryParameters['list'];
    // "RD…" lists are YouTube's endless mixes, which can't be read as a playlist.
    return id == null || id.startsWith('RD') ? null : id;
  }

  /// [movie] parties also want trailers and clips, not just music.
  Future<List<Song>> search(String query, {bool movie = false}) async {
    final id = VideoId.parseVideoId(query.trim());
    if (id != null) {
      final v = await _yt.videos.get(id).timeout(const Duration(seconds: 12));
      return v.isLive ? const [] : [_song(v)]; // a live stream has no shared position to sync to
    }
    final fromServer = await _serverSearch(query, movie);
    if (fromServer != null) return fromServer;
    final found = await _yt.search.search(query).timeout(const Duration(seconds: 12));
    // Under a minute it's a clip, not a song.
    return found.where((v) => !v.isLive && (v.duration?.inSeconds ?? 60) >= 60).take(12).map(_song).toList();
  }

  Future<List<Song>?> _serverSearch(String query, bool movie) async {
    if (DateTime.now().isBefore(_serverAgainAt)) return null;
    try {
      final uri = Uri.parse('$_server/api/v1/search').replace(queryParameters: {'q': query.trim(), if (movie) 'for': 'movie'});
      final res = await _http.get(uri).timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        _serverAgainAt = DateTime.now().add(const Duration(minutes: 30));
        return null;
      }
      final body = json.decode(utf8.decode(res.bodyBytes)) as Map;
      return [
        for (final r in (body['results'] as List).cast<Map>())
          if (r['durationMs'] != null) // live streams have no length, and can't be synced
            Song.video(
              videoId: '${r['videoId']}',
              title: '${r['title']}',
              artist: '${r['artist']}',
              durationMs: (r['durationMs'] as num?)?.toInt(),
            ),
      ];
    } catch (_) {
      _serverAgainAt = DateTime.now().add(const Duration(minutes: 5));
      return null;
    }
  }

  Future<List<Song>> playlist(String id, {int max = 25}) async {
    final videos = await _yt.playlists.getVideos(PlaylistId(id)).take(max).toList().timeout(const Duration(seconds: 20));
    return videos.map(_song).toList();
  }

  Song _song(Video v) => Song.video(videoId: v.id.value, title: v.title, artist: v.author, durationMs: v.duration?.inMilliseconds);

  void dispose() {
    _yt.close();
    _http.close();
  }
}
