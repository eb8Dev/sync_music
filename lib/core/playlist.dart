class Song {
  final String id, title, url, thumbnail, duration, artist;

  const Song({required this.id, required this.title, required this.url, required this.thumbnail, this.duration = '', this.artist = ''});

  factory Song.video({required String videoId, required String title, String artist = '', int? durationMs}) => Song(
    id: videoId,
    title: title,
    url: 'https://www.youtube.com/watch?v=$videoId',
    thumbnail: 'https://i.ytimg.com/vi/$videoId/mqdefault.jpg',
    artist: artist,
    duration: durationMs == null ? '' : formatMs(durationMs),
  );

  /// Reads "3:05", "1:02:03" and the older "0:03:05.000000" that earlier versions saved.
  int? get durationMs {
    if (!RegExp(r'^\d+(:\d{1,2}){1,2}(\.\d+)?$').hasMatch(duration)) return null;
    final seconds = duration.split('.').first.split(':').fold(0, (sum, part) => sum * 60 + int.parse(part));
    return seconds == 0 ? null : seconds * 1000;
  }

  String get durationLabel => durationMs == null ? '' : formatMs(durationMs!);

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'url': url, 'thumbnail': thumbnail, 'duration': duration, 'artist': artist};

  factory Song.fromJson(Map<String, dynamic> json) => Song(
    id: json['id'] ?? '',
    title: json['title'] ?? '',
    url: json['url'] ?? '',
    thumbnail: json['thumbnail'] ?? '',
    duration: json['duration'] ?? '',
    artist: json['artist'] ?? '',
  );
}

String formatMs(int ms) {
  final d = Duration(milliseconds: ms);
  String two(int n) => n.toString().padLeft(2, '0');
  final tail = two(d.inSeconds % 60);
  return d.inHours > 0 ? '${d.inHours}:${two(d.inMinutes % 60)}:$tail' : '${d.inMinutes}:$tail';
}

class Playlist {
  final String id, name;
  final List<Song> songs;

  const Playlist({required this.id, required this.name, required this.songs});

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'songs': [for (final s in songs) s.toJson()],
  };

  factory Playlist.fromJson(Map<String, dynamic> json) => Playlist(
    id: json['id'] ?? '',
    name: json['name'] ?? '',
    songs: [for (final s in (json['songs'] as List? ?? const [])) Song.fromJson(Map<String, dynamic>.from(s))],
  );

  Playlist copyWith({String? name, List<Song>? songs}) => Playlist(id: id, name: name ?? this.name, songs: songs ?? this.songs);
}
