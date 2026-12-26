import 'package:flutter/material.dart' hide Thumb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/screens/add_song.dart';
import 'package:sync_music/screens/page_frame.dart';
import 'package:sync_music/state/playlists.dart';

class PlaylistsScreen extends ConsumerWidget {
  const PlaylistsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lists = ref.watch(playlistsProvider);
    void open(String id) => Navigator.push(
      context,
      MaterialPageRoute<void>(
        settings: const RouteSettings(name: 'playlist'),
        builder: (_) => PlaylistScreen(id: id),
      ),
    );
    return PageFrame(
      title: 'Playlists',
      footer: Pill(
        'New playlist',
        icon: Icons.add_rounded,
        onTap: () async {
          final name = await askForName(context, title: 'New playlist');
          if (name != null && context.mounted) open(ref.read(playlistsProvider.notifier).create(name));
        },
      ),
      children: [
        if (lists.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text('Build your list now, drop the whole thing into a party later.', style: T.body(17, color: C.soft)),
          ),
        for (final (i, p) in lists.indexed)
          Rise(
            key: ValueKey(p.id),
            order: i.clamp(0, 8),
            child: Press(
              onTap: () => open(p.id),
              depth: 0.02,
              label: '${p.name}, ${p.songs.length} songs',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 10),
                child: Row(
                  children: [
                    Thumb(p.songs.firstOrNull?.thumbnail ?? '', width: 96),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(18, weight: 700)),
                          Text(p.songs.length == 1 ? '1 song' : '${p.songs.length} songs', style: T.body(14, color: C.soft)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class PlaylistScreen extends ConsumerWidget {
  const PlaylistScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final playlist = ref.watch(playlistsProvider.select((all) => all.where((p) => p.id == id).firstOrNull));
    if (playlist == null) return const Scaffold();
    final notifier = ref.read(playlistsProvider.notifier);
    return PageFrame(
      title: playlist.name,
      actions: [
        RoundButton(
          Icons.edit_rounded,
          label: 'Rename',
          onTap: () async {
            final name = await askForName(context, title: 'Rename', initial: playlist.name);
            if (name != null) notifier.rename(id, name);
          },
        ),
        const SizedBox(width: 8),
        RoundButton(
          Icons.delete_outline_rounded,
          label: 'Delete playlist',
          onTap: () {
            final index = ref.read(playlistsProvider).indexWhere((p) => p.id == id);
            final messenger = ScaffoldMessenger.of(context);
            Navigator.pop(context);
            notifier.delete(id);
            messenger.showSnackBar(
              SnackBar(
                content: Text('Deleted ${playlist.name}'),
                action: SnackBarAction(label: 'Undo', onPressed: () => notifier.restore(index, playlist)),
              ),
            );
          },
        ),
      ],
      footer: Pill(
        'Add songs',
        icon: Icons.add_rounded,
        onTap: () => showPanel<void>(
          context,
          title: 'Add songs',
          tall: true,
          builder: (_) => SongSearch(
            showPlaylists: false,
            onPick: (Song s) async {
              notifier.addSong(id, s);
              return true;
            },
          ),
        ),
      ),
      sliver: playlist.songs.isEmpty
          ? SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Text('Empty for now.', style: T.body(17, color: C.soft)),
              ),
            )
          : SliverReorderableList(
              itemCount: playlist.songs.length,
              onReorderItem: (from, to) => notifier.reorder(id, from, to),
              proxyDecorator: (child, _, t) => ScaleTransition(
                scale: Tween(begin: 1.0, end: 1.03).animate(t),
                child: Material(color: C.plumUp, borderRadius: BorderRadius.circular(20), child: child),
              ),
              itemBuilder: (_, i) {
                final s = playlist.songs[i];
                return ReorderableDelayedDragStartListener(
                  key: ValueKey(s.id),
                  index: i,
                  child: Material(
                    color: Colors.transparent,
                    child: SongRow(
                      song: s,
                      onTap: null,
                      trailing: RoundButton(
                        Icons.close_rounded,
                        label: 'Remove ${s.title}',
                        color: Colors.transparent,
                        iconColor: C.soft,
                        onTap: () => notifier.removeSong(id, s.id),
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }
}
