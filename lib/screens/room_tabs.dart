import 'dart:async';
import 'package:flutter/material.dart' hide Thumb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/screens/add_song.dart';
import 'package:sync_music/screens/room_panels.dart';
import 'package:sync_music/services/lyrics_service.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

// ---- Up next ----

class QueueTab extends ConsumerWidget {
  const QueueTab({super.key, required this.room, this.wholeQueue = false});
  final Room room;

  /// In the lobby nothing is playing yet, so the first song counts as upcoming too.
  final bool wholeQueue;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tracks = wholeQueue ? room.queue : room.upcoming;
    final row = 68.0 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.35);
    final current = room.current;
    final add = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Pill('Add songs', icon: Icons.add_rounded, compact: true, onTap: () => showAddSong(context)),
    );
    return LayoutBuilder(
      builder: (context, box) {
        // With little height the button scrolls with the list instead of covering it.
        final pinned = box.maxHeight > 150;
        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(0, 6, 0, 12),
                children: [
                  if (!wholeQueue && current != null && current.mystery) MysteryCard(room: room, track: current),
                  const RevealCard(),
                  if (room.settings.fairQueue && tracks.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(26, 4, 26, 6),
                      child: Text('Pass the aux is on. Everyone gets a turn.', style: T.body(14, color: C.soft)),
                    ),
                  if (tracks.isEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(26, 26, 26, 10),
                      child: Text(
                        room.canAdd ? 'Nothing lined up. Your pick.' : 'Nothing lined up. The host picks the songs.',
                        style: T.body(17, color: C.soft),
                      ),
                    ),
                  // Rows glide to their new place when votes change the order.
                  AnimatedContainer(
                    duration: Motion.medium,
                    curve: Motion.enter,
                    height: row * tracks.length,
                    child: Stack(
                      children: [
                        for (final (i, t) in tracks.indexed)
                          AnimatedPositioned(
                            key: ValueKey(t.id),
                            duration: Motion.medium,
                            curve: Motion.enter,
                            top: row * i,
                            left: 0,
                            right: 0,
                            height: row,
                            child: Rise(
                              from: 16,
                              child: TrackRow(room: room, track: t, canReorder: i > 0 || !wholeQueue),
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (room.canAdd && !pinned) add,
                ],
              ),
            ),
            if (room.canAdd && pinned) add,
          ],
        );
      },
    );
  }
}

class TrackRow extends ConsumerWidget {
  const TrackRow({super.key, required this.room, required this.track, this.canReorder = true});
  final Room room;
  final Track track;
  final bool canReorder;

  void _menu(BuildContext context, WidgetRef ref) {
    final party = ref.read(partyProvider.notifier);
    showPanel<void>(
      context,
      builder: (panel) {
        Widget item(IconData icon, String text, Future<void> Function() run) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
          leading: Icon(icon, color: C.text),
          title: Text(text, style: T.body(17, weight: 650)),
          onTap: () {
            Navigator.pop(panel);
            act(context, run);
          },
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 12),
              child: Text(track.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: T.body(18, weight: 750)),
            ),
            if (room.isHost && canReorder) item(Icons.low_priority_rounded, 'Play next', () => party.playNext(track.id)),
            item(Icons.playlist_add_rounded, 'Save to a playlist', () async {
              await showSaveToPlaylist(
                context,
                Song.video(videoId: track.videoId, title: track.title, artist: track.artist, durationMs: track.durationMs),
              );
            }),
            if (room.isHost || track.addedByUid == room.you) item(Icons.delete_outline_rounded, 'Remove', () => party.remove(track.id)),
            const SizedBox(height: 12),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voted = track.voters.contains(room.you);
    return Padding(
      padding: const EdgeInsets.only(left: 26, right: 12),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _menu(context, ref),
              child: Row(
                children: [
                  Thumb(track.thumb),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(track.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, weight: 650)),
                        From(
                          track.addedBy,
                          before: track.pinned ? 'Next, from ' : '',
                          after: track.durationMs == null ? '' : ', ${formatMs(track.durationMs!)}',
                          style: T.body(14, color: C.soft),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (canReorder)
            Press(
              label: 'Bump up ${track.title}. ${track.voters.length} votes',
              tip: 'Vote it up the queue',
              selected: voted,
              depth: 0.12,
              onTap: () => act(context, () => ref.read(partyProvider.notifier).upvote(track.id)),
              child: SizedBox(
                width: 60,
                height: 52,
                child: Center(
                  child: AnimatedContainer(
                    duration: Motion.fast,
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
                    decoration: ShapeDecoration(shape: const StadiumBorder(), color: voted ? C.lime : C.plumUp),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.arrow_upward_rounded, size: 18, color: voted ? C.ink : C.text),
                        if (track.voters.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(left: 2),
                            child: PopIn(
                              key: ValueKey(track.voters.length),
                              from: 0.5,
                              child: Text('${track.voters.length}', style: T.body(14, weight: 750, color: voted ? C.ink : C.text)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Mystery mode: tap the friend you think queued this.
class MysteryCard extends ConsumerWidget {
  const MysteryCard({super.key, required this.room, required this.track});
  final Room room;
  final Track track;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final guess = ref.watch(partyProvider.select((s) => s.guess));
    final mine = guess?.trackId == track.id ? guess!.uid : null;
    final people = room.members.where((m) => m.uid != room.you).toList();
    if (people.isEmpty) return const SizedBox();
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      padding: const EdgeInsets.fromLTRB(20, 16, 0, 16),
      decoration: BoxDecoration(color: C.violet, borderRadius: BorderRadius.circular(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Who queued this?', style: T.display(21, color: C.ink)),
          const SizedBox(height: 12),
          SizedBox(
            height: 82,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.only(right: 20),
              itemCount: people.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final m = people[i];
                final on = m.uid == mine;
                return Press(
                  label: 'Guess ${m.name}',
                  selected: on,
                  depth: 0.12,
                  onTap: () => act(context, () => ref.read(partyProvider.notifier).guess(track.id, m.uid)),
                  child: SizedBox(
                    width: 62,
                    child: Column(
                      children: [
                        AnimatedScale(
                          scale: on ? 1.08 : 1,
                          duration: Motion.fast,
                          child: Avatar(m.avatar, size: 52, color: on ? C.gold : C.ink),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.body(13, weight: 700, color: C.ink),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class RevealCard extends ConsumerWidget {
  const RevealCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reveal = ref.watch(partyProvider.select((s) => s.reveal));
    return AnimatedSize(
      duration: Motion.medium,
      curve: Motion.enter,
      alignment: Alignment.topCenter,
      child: reveal == null
          ? const SizedBox(width: double.infinity)
          : PopIn(
              from: 0.85,
              child: Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 6, 16, 10),
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(26)),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    From(
                      reveal.addedBy,
                      before: 'It was ',
                      style: T.display(21, color: C.ink),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      reveal.winners.isEmpty ? 'Nobody called it.' : '${reveal.winners.join(', ')} called it.',
                      style: T.body(15, weight: 650, color: C.ink),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

// ---- Chat ----

class ChatTab extends ConsumerStatefulWidget {
  const ChatTab({super.key});

  @override
  ConsumerState<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends ConsumerState<ChatTab> {
  final _text = TextEditingController();
  final _focus = FocusNode();

  Future<void> _send() async {
    final text = _text.text.trim();
    if (text.isEmpty) return;
    _text.clear();
    _focus.requestFocus();
    final sent = await act(context, () => ref.read(partyProvider.notifier).say(text));
    // Give the words back if they didn't go through.
    if (!sent && mounted && _text.text.isEmpty) _text.text = text;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final muted = ref.watch(mutedProvider);
    final chat = ref.watch(partyProvider.select((s) => s.chat)).where((l) => !muted.contains(l.uid)).toList();
    final you = ref.watch(partyProvider.select((s) => s.room?.you));
    return Column(
      children: [
        Expanded(
          child: chat.isEmpty
              ? Center(
                  child: Text('Say something', style: T.body(17, color: C.soft)),
                )
              : ListView.builder(
                  reverse: true, // stays at the newest line by itself
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  itemCount: chat.length,
                  findChildIndexCallback: (key) {
                    final i = chat.indexWhere((l) => ValueKey(l.id) == key);
                    return i == -1 ? null : chat.length - 1 - i;
                  },
                  itemBuilder: (_, i) {
                    final at = chat.length - 1 - i;
                    return _Line(
                      key: ValueKey(chat[at].id),
                      line: chat[at],
                      mine: chat[at].uid == you,
                      follows: at > 0 && !chat[at].isSystem && chat[at - 1].uid == chat[at].uid,
                    );
                  },
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _text,
                  focusNode: _focus,
                  onSubmitted: (_) => _send(),
                  textInputAction: TextInputAction.send,
                  textCapitalization: TextCapitalization.sentences,
                  inputFormatters: [LengthLimitingTextInputFormatter(300)],
                  style: T.body(16),
                  decoration: const InputDecoration(
                    hintText: 'Message the party',
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RoundButton(Icons.arrow_upward_rounded, label: 'Send', color: C.gold, iconColor: C.ink, onTap: _send),
            ],
          ),
        ),
      ],
    );
  }
}

class _Line extends ConsumerWidget {
  const _Line({super.key, required this.line, required this.mine, required this.follows});
  final ChatLine line;
  final bool mine, follows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (line.isSystem) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          line.text,
          textAlign: TextAlign.center,
          style: T.body(14, color: C.soft),
        ),
      );
    }
    return Rise(
      from: 14,
      child: Padding(
        padding: EdgeInsets.only(top: follows ? 3 : 12),
        child: Row(
          mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (!mine) ...[follows ? const SizedBox(width: 34) : Avatar(line.avatar!, size: 34, still: true), const SizedBox(width: 8)],
            Flexible(
              child: Column(
                crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (!mine && !follows)
                    Padding(
                      padding: const EdgeInsets.only(left: 14, bottom: 3),
                      child: Text(line.name!, style: T.body(13, weight: 650, color: C.soft)),
                    ),
                  GestureDetector(
                    onLongPress: mine ? null : () => showPerson(context, uid: line.uid!, name: line.name!, avatar: line.avatar!),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                      decoration: BoxDecoration(
                        color: mine ? C.blue : C.plumUp,
                        borderRadius: BorderRadius.circular(
                          20,
                        ).copyWith(bottomRight: mine ? const Radius.circular(6) : null, bottomLeft: mine ? null : const Radius.circular(6)),
                      ),
                      child: Text(
                        line.text,
                        style: T.body(16, weight: mine ? 600 : 500, color: mine ? C.ink : C.text),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (mine) const SizedBox(width: 0) else const SizedBox(width: 40),
          ],
        ),
      ),
    );
  }
}

// ---- Lyrics ----

final lyricsServiceProvider = Provider<LyricsService>((ref) => LyricsService());

final lyricsProvider = FutureProvider.autoDispose.family<Lyrics?, ({String title, String artist, int? durationMs})>(
  retry: (_, _) => null,
  (ref, song) => ref.watch(lyricsServiceProvider).find(song.title, song.artist, song.durationMs),
);

class LyricsTab extends ConsumerWidget {
  const LyricsTab({super.key, required this.active});

  /// Nothing is fetched until someone opens the tab.
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = ref.watch(partyProvider.select((s) => s.room?.current));
    if (track == null) {
      return Center(
        child: Text('Play something first', style: T.body(17, color: C.soft)),
      );
    }
    if (!active) return const SizedBox();
    final song = (title: track.title, artist: track.artist, durationMs: track.durationMs);
    return ref
        .watch(lyricsProvider(song))
        .when(
          loading: () => const Center(child: SyncLoop(size: 44, stroke: 6, mood: LoopMood.busy)),
          error: (_, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text("Couldn't load lyrics.", style: T.body(17, color: C.soft)),
                const SizedBox(height: 12),
                Pill(
                  'Try again',
                  compact: true,
                  expand: false,
                  color: C.plumUp,
                  textColor: C.text,
                  onTap: () => ref.invalidate(lyricsProvider(song)),
                ),
              ],
            ),
          ),
          data: (lyrics) => lyrics == null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                      'No lyrics for this one.\nHum with confidence.',
                      textAlign: TextAlign.center,
                      style: T.body(17, color: C.soft),
                    ),
                  ),
                )
              : lyrics.isSynced
              ? _SyncedLyrics(key: ValueKey(track.id), lines: lyrics.synced)
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(26, 16, 26, 40),
                  child: Text(lyrics.plain, style: T.body(18, height: 1.6)),
                ),
        );
  }
}

class _SyncedLyrics extends ConsumerStatefulWidget {
  const _SyncedLyrics({super.key, required this.lines});
  final List<LyricLine> lines;

  @override
  ConsumerState<_SyncedLyrics> createState() => _SyncedLyricsState();
}

class _SyncedLyricsState extends ConsumerState<_SyncedLyrics> {
  late final List<GlobalKey> _keys = [for (final _ in widget.lines) GlobalKey()];
  Timer? _timer;
  int _now = -1;
  DateTime _touched = DateTime(0);

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 150), (_) => _follow());
  }

  void _follow() {
    final room = ref.read(partyProvider).room;
    if (room == null) return;
    final at = room.playback.positionAt(ref.read(clockProvider).now);
    final next = widget.lines.lastIndexWhere((l) => l.at <= at);
    if (next == _now) return;
    setState(() => _now = next);
    // Don't fight someone who is reading ahead.
    if (next < 0 || DateTime.now().difference(_touched) < const Duration(seconds: 4)) return;
    final line = _keys[next].currentContext;
    if (line != null) {
      Scrollable.ensureVisible(line, alignment: 0.35, duration: Motion.reduced(context) ? Duration.zero : Motion.slow, curve: Motion.enter);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => NotificationListener<UserScrollNotification>(
    onNotification: (_) {
      _touched = DateTime.now();
      return false;
    },
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(26, 24, 26, 160),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, line) in widget.lines.indexed)
            Padding(
              key: _keys[i],
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: AnimatedDefaultTextStyle(
                duration: Motion.medium,
                curve: Motion.enter,
                style: T.body(23, weight: 750, height: 1.25, color: i == _now ? C.gold : (i < _now ? C.line : C.soft)),
                child: Text(line.text.isEmpty ? '♪' : line.text),
              ),
            ),
        ],
      ),
    ),
  );
}
