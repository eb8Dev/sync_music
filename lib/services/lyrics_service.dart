import 'dart:convert';
import 'package:http/http.dart' as http;

class LyricLine {
  final Duration at;
  final String text;
  const LyricLine(this.at, this.text);
}

class Lyrics {
  final List<LyricLine> synced;
  final String plain;
  const Lyrics({this.synced = const [], this.plain = ''});
  bool get isSynced => synced.isNotEmpty;
}

class LyricsService {
  LyricsService([http.Client? client]) : _http = client ?? http.Client();
  final http.Client _http;

  /// Returns null when nobody has written these lyrics down. Throws when the lookup fails.
  Future<Lyrics?> find(String title, String artist, int? durationMs) async {
    final clean = cleanTitle(title);
    final queries = {
      clean,
      if (clean.contains(' - ')) clean.split(' - ').last.trim(),
      if (clean.contains(' - ')) clean.split(' - ').first.trim(),
    }.where((q) => q.length > 1);
    for (final q in queries) {
      final hit = pick(await _search(q), durationMs);
      if (hit != null) return hit;
    }
    return null;
  }

  Future<List<dynamic>> _search(String q) async {
    final res = await _http.get(Uri.https('lrclib.net', '/api/search', {'q': q})).timeout(const Duration(seconds: 10));
    if (res.statusCode >= 500) throw Exception('lyrics ${res.statusCode}');
    if (res.statusCode != 200) return const [];
    return json.decode(utf8.decode(res.bodyBytes)) as List<dynamic>;
  }

  /// Timed lyrics only help when the recording has the same length, so check that first.
  static Lyrics? pick(List<dynamic> results, int? durationMs) {
    final songs = results.whereType<Map>().toList();
    if (durationMs != null) {
      for (final s in songs) {
        final seconds = (s['duration'] as num?)?.toDouble();
        final lines = parseLrc('${s['syncedLyrics'] ?? ''}');
        if (seconds != null && lines.isNotEmpty && (seconds - durationMs / 1000).abs() <= 4) {
          return Lyrics(synced: lines);
        }
      }
    }
    for (final s in songs) {
      final plain = '${s['plainLyrics'] ?? ''}'.trim();
      if (plain.isNotEmpty) return Lyrics(plain: plain);
    }
    return null;
  }

  static List<LyricLine> parseLrc(String lrc) {
    final stamp = RegExp(r'\[(\d+):(\d+(?:\.\d+)?)\]');
    final lines = <LyricLine>[];
    for (final row in lrc.split('\n')) {
      final text = row.replaceAll(stamp, '').trim();
      for (final m in stamp.allMatches(row)) {
        final ms = int.parse(m[1]!) * 60000 + (double.parse(m[2]!) * 1000).round();
        lines.add(LyricLine(Duration(milliseconds: ms), text));
      }
    }
    return lines..sort((a, b) => a.at.compareTo(b.at));
  }

  static String cleanTitle(String title) => title
      .replaceAll(RegExp(r'\(.*?\)|\[.*?\]'), ' ')
      .replaceAll(RegExp(r'\|.*'), ' ')
      .replaceAll(
        RegExp(r'\b(official|music|lyrical|lyrics?|full|video|audio|song|visuali[sz]er|hq|4k|hd)\b|\b(ft|feat)\..*', caseSensitive: false),
        ' ',
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'[\s\-–:]+$'), '')
      .trim();
}
