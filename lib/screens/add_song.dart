import 'dart:async';
import 'package:flutter/material.dart' hide Thumb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/core/socket_api.dart';
import 'package:sync_music/services/youtube_service.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/playlists.dart';

void showAddSong(BuildContext context) => showPanel<void>(
  context,
  id: 'add_songs',
  title: 'Add songs',
  tall: true,
  // Its own scaffold, so messages appear above the panel instead of behind it.
  builder: (_) => ScaffoldMessenger(
    child: Scaffold(
      backgroundColor: Colors.transparent,
      resizeToAvoidBottomInset: false,
      body: Consumer(
        builder: (context, ref, _) => SongSearch(
          onPick: (song) => act(
            context,
            () =>
                ref.read(partyProvider.notifier).add(videoId: song.id, title: song.title, artist: song.artist, durationMs: song.durationMs),
          ),
        ),
      ),
    ),
  ),
);

/// Search box, results, and your own playlists while the box is empty. Used in the party and when
/// filling a playlist.
class SongSearch extends ConsumerStatefulWidget {
  const SongSearch({super.key, required this.onPick, this.showPlaylists = true});

  /// Returns true when the song was added.
  final Future<bool> Function(Song) onPick;
  final bool showPlaylists;

  @override
  ConsumerState<SongSearch> createState() => _SongSearchState();
}

class _SongSearchState extends ConsumerState<SongSearch> {
  final _query = TextEditingController();
  Timer? _debounce;
  int _run = 0;
  List<Song>? _results;
  bool _busy = false, _failed = false, _isPlaylist = false;
  final _added = <String>{};
  final _adding = <String>{};
  bool _addingAll = false;

  void _changed(String text) {
    _debounce?.cancel();
    _run++;
    if (text.trim().length < 2) {
      setState(() {
        _results = null;
        _busy = _failed = false;
      });
      return;
    }
    setState(() => _busy = true);
    _debounce = Timer(const Duration(milliseconds: 450), _search);
  }

  Future<void> _search() async {
    final run = ++_run;
    final text = _query.text.trim();
    final youtube = ref.read(youtubeProvider);
    final list = YouTubeService.playlistId(text);
    setState(() {
      _busy = true;
      _failed = false;
    });
    List<Song>? found;
    try {
      found = list != null
          ? await youtube.playlist(list)
          : await youtube.search(text, movie: ref.read(partyProvider).room?.isMovie ?? false);
    } catch (e) {
      debugPrint('Search failed: $e');
    }
    // An older search may finish after a newer one. Only the latest may speak.
    if (!mounted || run != _run) return;
    setState(() {
      _busy = false;
      _failed = found == null;
      _results = found;
      _isPlaylist = list != null;
    });
  }

  Future<bool> _add(Song song) async {
    if (_added.contains(song.id) || _adding.contains(song.id)) return true;
    setState(() => _adding.add(song.id));
    final ok = await widget.onPick(song);
    if (mounted) {
      setState(() {
        _adding.remove(song.id);
        if (ok) _added.add(song.id);
      });
    }
    return ok;
  }

  Future<void> _addAll(List<Song> songs) async {
    setState(() => _addingAll = true);
    var count = 0;
    CommandException? stop;
    final party = ref.read(partyProvider.notifier);
    for (final s in songs) {
      if (_added.contains(s.id)) continue;
      try {
        await party.add(videoId: s.id, title: s.title, artist: s.artist, durationMs: s.durationMs);
        count++;
        if (mounted) setState(() => _added.add(s.id));
      } on CommandException catch (e) {
        if (e.code == 'DUPLICATE') continue;
        if (e.code == 'RATE_LIMITED') {
          await Future<void>.delayed(const Duration(milliseconds: 1200));
          continue;
        }
        stop = e;
        break;
      }
    }
    if (!mounted) return;
    setState(() => _addingAll = false);
    toast(context, stop == null ? 'Added $count songs' : 'Added $count. ${stop.message}');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _query.dispose();
    super.dispose();
  }

  Widget _note(String text, {Widget? action}) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text, style: T.body(17, color: C.soft)),
        if (action != null) ...[const SizedBox(height: 14), action],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final results = _results;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _query,
            autofocus: true,
            onChanged: _changed,
            onSubmitted: (_) => _search(),
            textInputAction: TextInputAction.search,
            autocorrect: false,
            style: T.body(17, weight: 600),
            decoration: InputDecoration(
              hintText: 'Song, artist or YouTube link',
              prefixIcon: Padding(
                padding: const EdgeInsets.only(left: 18, right: 10),
                child: _busy ? const SyncLoop(size: 24, stroke: 4, mood: LoopMood.busy) : const Icon(Icons.search_rounded, color: C.soft),
              ),
              prefixIconConstraints: const BoxConstraints(minWidth: 52, minHeight: 48),
              suffixIcon: _query.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close_rounded, color: C.soft),
                      onPressed: () {
                        _query.clear();
                        _changed('');
                      },
                    ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: _failed
              ? _note(
                  "Search didn't work. Check your connection and try again.",
                  action: Pill('Try again', compact: true, expand: false, color: C.plumUp, textColor: C.text, onTap: _search),
                )
              : results == null
              ? (widget.showPlaylists ? _playlists() : const SizedBox())
              : results.isEmpty
              ? _note(_isPlaylist ? 'That playlist is empty or private.' : 'Nothing found. Try fewer words.')
              : ListView(
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if (_isPlaylist && widget.showPlaylists)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                        child: Pill('Add all ${results.length}', compact: true, busy: _addingAll, onTap: () => _addAll(results)),
                      ),
                    for (final (i, s) in results.indexed)
                      Rise(
                        key: ValueKey('$_run${s.id}'),
                        order: i < 8 ? i : 0,
                        from: 14,
                        child: SongRow(
                          song: s,
                          onTap: () => _add(s),
                          onLongPress: () => showSaveToPlaylist(context, s),
                          trailing: AddMark(added: _added.contains(s.id), busy: _adding.contains(s.id)),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _playlists() {
    final lists = ref.watch(playlistsProvider).where((p) => p.songs.isNotEmpty).toList();
    if (lists.isEmpty) return _note('Paste a YouTube playlist link to add the whole thing.');
    return ListView(
      padding: const EdgeInsets.fromLTRB(0, 12, 0, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text('From your playlists', style: T.body(15, weight: 650, color: C.soft)),
        ),
        for (final p in lists)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 16, 6),
            child: Row(
              children: [
                Thumb(p.songs.first.thumbnail),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, weight: 700)),
                      Text('${p.songs.length} songs', style: T.body(14, color: C.soft)),
                    ],
                  ),
                ),
                Pill(
                  'Add all',
                  compact: true,
                  expand: false,
                  color: C.plumUp,
                  textColor: C.text,
                  onTap: _addingAll ? null : () => _addAll(p.songs),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class SongRow extends StatelessWidget {
  const SongRow({super.key, required this.song, required this.onTap, this.onLongPress, this.trailing});
  final Song song;
  final VoidCallback? onTap, onLongPress;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    onLongPress: onLongPress,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 14, 8),
      child: Row(
        children: [
          Thumb(song.thumbnail, width: 84),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(song.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body(16, weight: 650, height: 1.25)),
                const SizedBox(height: 2),
                Text(
                  [song.artist, song.durationLabel].where((s) => s.isNotEmpty).join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(14, color: C.soft),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    ),
  );
}

/// Plus, then a closed lime loop with a tick once the server says yes.
class AddMark extends StatelessWidget {
  const AddMark({super.key, required this.added, required this.busy});
  final bool added, busy;

  @override
  Widget build(BuildContext context) => Semantics(
    label: added ? 'Added' : 'Add',
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: added || busy
            ? SyncLoop(
                size: 34,
                stroke: 4,
                mood: added ? LoopMood.synced : LoopMood.busy,
                child: added ? const PopIn(child: Icon(Icons.check_rounded, size: 20, color: C.lime)) : null,
              )
            : const Icon(Icons.add_rounded, size: 28, color: C.text),
      ),
    ),
  );
}

Future<void> showSaveToPlaylist(BuildContext context, Song song) => showPanel<void>(
  context,
  id: 'save_to_playlist',
  title: 'Save to a playlist',
  builder: (panel) => Consumer(
    builder: (_, ref, _) {
      final lists = ref.watch(playlistsProvider);
      final notifier = ref.read(playlistsProvider.notifier);
      void save(String id, String name) {
        final added = notifier.addSong(id, song);
        Navigator.pop(panel);
        toast(context, added ? 'Saved to $name' : 'Already in $name');
      }

      return ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        children: [
          for (final p in lists)
            InkWell(
              onTap: () => save(p.id, p.name),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Row(
                  children: [
                    Expanded(child: Text(p.name, style: T.body(17, weight: 700))),
                    Text('${p.songs.length}', style: T.body(15, color: C.soft)),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          Pill(
            'New playlist',
            icon: Icons.add_rounded,
            color: C.plumUp,
            textColor: C.text,
            onTap: () async {
              final name = await askForName(panel, title: 'New playlist');
              if (name != null && panel.mounted) save(notifier.create(name), name);
            },
          ),
        ],
      );
    },
  ),
);

Future<String?> askForName(BuildContext context, {required String title, String initial = ''}) =>
    showPanel<String>(context, title: title, builder: (_) => _NameForm(initial));

class _NameForm extends StatefulWidget {
  const _NameForm(this.initial);
  final String initial;

  @override
  State<_NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<_NameForm> {
  late final _name = TextEditingController(text: widget.initial);

  void _done() {
    final name = _name.text.trim();
    if (name.isNotEmpty) Navigator.pop(context, name);
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _name,
          autofocus: true,
          maxLength: 40,
          onSubmitted: (_) => _done(),
          textCapitalization: TextCapitalization.sentences,
          style: T.body(18, weight: 700),
          decoration: const InputDecoration(hintText: 'Late night drives', counterText: ''),
        ),
        const SizedBox(height: 16),
        Pill('Save', onTap: _done),
      ],
    ),
  );
}
