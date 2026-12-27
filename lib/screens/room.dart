import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Thumb;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/lights.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/brand/reactions.dart';
import 'package:sync_music/brand/string_bar.dart';
import 'package:sync_music/core/playlist.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/core/season.dart';
import 'package:sync_music/screens/add_song.dart';
import 'package:sync_music/screens/party_flow.dart';
import 'package:sync_music/screens/room_panels.dart';
import 'package:sync_music/screens/room_tabs.dart';
import 'package:sync_music/screens/video_stage.dart';
import 'package:sync_music/services/native.dart';
import 'package:sync_music/services/notification_service.dart';
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/player.dart';
import 'package:sync_music/state/user.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// The party. Painted top: what's playing. Dark bottom: what people are doing about it.
class RoomScreen extends ConsumerStatefulWidget {
  const RoomScreen({super.key});

  @override
  ConsumerState<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends ConsumerState<RoomScreen> {
  // Keeps the player alive when the phone turns.
  final _stage = GlobalKey();

  @override
  void initState() {
    super.initState();
    unawaited(WakelockPlus.enable().catchError((_) {}));
    Native.floating.addListener(_floated);
    _playing(ref.read(partyProvider).room?.playback.isPlaying ?? false);
  }

  @override
  void dispose() {
    unawaited(WakelockPlus.disable().catchError((_) {}));
    unawaited(Native.allowFloating(false));
    Native.floating.removeListener(_floated);
    _askTimer?.cancel();
    super.dispose();
  }

  Timer? _askTimer;

  void _playing(bool on) {
    unawaited(Native.allowFloating(on));
    // Asked once, a moment into their first song, when it's clear what it's for.
    if (!on || _askTimer != null || ref.read(prefsProvider).getBool('askedPush') == true) return;
    _askTimer = Timer(const Duration(seconds: 12), () async {
      ref.read(prefsProvider).setBool('askedPush', true);
      final me = ref.read(meProvider.notifier);
      await NotificationService().requestPermission().catchError((_) {});
      await me.refresh();
    });
  }

  void _floated() {
    // Panels would cover the video in the small window.
    if (Native.floating.value) Navigator.of(context).popUntil((r) => r is PageRoute);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(partyProvider.select((s) => s.room?.playback.isPlaying ?? false), (_, on) => _playing(on));
    final room = ref.watch(partyProvider.select((s) => s.room));
    if (room == null) return const SizedBox();
    if (Native.floating.value && !room.inLobby) {
      return ColoredBox(
        color: Colors.black,
        child: KeyedSubtree(key: _stage, child: ref.watch(videoStageProvider)()),
      );
    }
    final paint = C.paints[room.themeIndex];
    final size = MediaQuery.sizeOf(context);
    final wide = size.width > size.height && size.width > 640;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: darkOnPaint,
      child: AnimatedContainer(
        duration: Motion.slow,
        curve: Motion.enter,
        color: paint,
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              if (room.settings.lights && !room.inLobby)
                Positioned.fill(
                  child: DjLights(theme: room.themeIndex, playing: room.playback.isPlaying),
                ),
              SafeArea(
                bottom: false,
                child: room.inLobby
                    ? _lobby(room, paint)
                    : wide
                    ? _wide(room, size)
                    : _tall(room, size),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The player gets ready behind the lobby, so the first song starts the moment the wait is over.
  /// It stays silent there: nothing plays until it is on screen.
  Widget _lobby(Room room, Color paint) => Stack(
    clipBehavior: Clip.none, // the DJ lights reach up behind the clock
    children: [
      if (room.current != null)
        Positioned(
          top: 60,
          left: 0,
          right: 0,
          height: 210,
          child: ExcludeSemantics(
            child: IgnorePointer(
              child: KeyedSubtree(key: _stage, child: ref.watch(videoStageProvider)()),
            ),
          ),
        ),
      Positioned.fill(
        child: ColoredBox(
          color: paint,
          child: Stack(
            clipBehavior: Clip.none,
            fit: StackFit.expand,
            children: [
              if (room.settings.lights)
                Positioned(
                  top: -MediaQuery.paddingOf(context).top,
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: DjLights(theme: room.themeIndex, playing: true),
                ),
              Lobby(room: room),
            ],
          ),
        ),
      ),
    ],
  );

  Widget _player(Room room) => AspectRatio(
    // YouTube asks for at least 200 px of height, more than 16:9 gives a very narrow phone.
    aspectRatio: math.min(16 / 9, MediaQuery.sizeOf(context).width / 200),
    child: Stack(
      fit: StackFit.expand,
      children: [
        // The player stays mounted at the end of the queue, ready for the next song.
        KeyedSubtree(key: _stage, child: ref.watch(videoStageProvider)()),
        if (room.current == null) const EmptyStage(text: "That's the queue.\nWho's next?"),
      ],
    ),
  );

  Widget _tall(Room room, Size size) {
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Column(
      children: [
        RoomBar(room: room),
        // Leave room for the panel on short screens. YouTube needs at least 200 px of height.
        ConstrainedBox(
          constraints: BoxConstraints(maxHeight: math.max(200, size.height * 0.34)),
          child: _player(room),
        ),
        // The keyboard needs the space more than the controls do.
        if (!typing) NowPlaying(room: room, compact: size.height < 660),
        if (!typing && size.height >= 740) Crowd(room: room),
        Expanded(
          child: _Panel(key: const ValueKey('panel'), room: room),
        ),
      ],
    );
  }

  Widget _wide(Room room, Size size) => Row(
    children: [
      Expanded(
        child: Column(
          children: [
            if (size.height > 480) RoomBar(room: room),
            Flexible(child: Center(child: _player(room))),
            if (size.height > 640)
              NowPlaying(room: room)
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: _Controls(room: room),
              ),
          ],
        ),
      ),
      SizedBox(
        width: math.min(400, size.width * 0.4),
        child: Column(
          children: [
            if (size.height <= 480) RoomBar(room: room, compact: true),
            Expanded(
              child: _Panel(key: const ValueKey('panel'), room: room),
            ),
          ],
        ),
      ),
    ],
  );
}

/// Everyone in the party, lined up behind the panel. They dance while music plays, doze off when
/// this phone loses the party, and jump when they react.
class Crowd extends ConsumerStatefulWidget {
  const Crowd({super.key, required this.room});
  final Room room;

  @override
  ConsumerState<Crowd> createState() => _CrowdState();
}

class _CrowdState extends ConsumerState<Crowd> {
  final _hype = <String, int>{};
  late final StreamSubscription<String> _sub;

  @override
  void initState() {
    super.initState();
    _sub = ref.read(partyProvider.notifier).jumps.listen((uid) => setState(() => _hype[uid] = (_hype[uid] ?? 0) + 1));
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final offline = ref.watch(partyProvider.select((s) => s.phase == PartyPhase.reconnecting));
    final awake = widget.room.playback.isPlaying ? Mood.dancing : Mood.idle;
    return Press(
      label: "See who's here",
      depth: 0,
      onTap: () => showPeople(context),
      child: SizedBox(
        height: 36,
        width: double.infinity,
        child: LayoutBuilder(
          builder: (_, box) {
            const width = 84.0; // the character itself is a bit over half of this
            // With the DJ lights on, a speaker stands on each side.
            final lights = widget.room.settings.lights && widget.room.playback.isPlaying && !offline;
            final space = box.maxWidth - (lights ? 176 : 40);
            final people = widget.room.members.take((space / 44).floor()).toList();
            final step = math.min(62.0, space / people.length);
            return ClipRect(
              clipper: const _BehindPanel(),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  if (lights) ...const [
                    Positioned(left: 10, top: -36, child: Sticker.speaker(size: 82)),
                    Positioned(right: 10, top: -36, child: Sticker.speaker(size: 82)),
                  ],
                  for (final (i, m) in people.indexed)
                    AnimatedPositioned(
                      key: ValueKey(m.uid),
                      duration: Motion.medium,
                      curve: Motion.enter,
                      top: -22,
                      left: box.maxWidth / 2 + (i - (people.length - 1) / 2) * step - width / 2,
                      child: PopIn(
                        child: Character(
                          Cast.nameFor(m.avatar),
                          width: width,
                          mood: offline || m.away ? Mood.asleep : awake,
                          hype: _hype[m.uid] ?? 0,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Cuts the crowd off at the panel's edge but leaves room above for jumping.
class _BehindPanel extends CustomClipper<Rect> {
  const _BehindPanel();
  @override
  Rect getClip(Size size) => Rect.fromLTRB(0, -40, size.width, size.height);
  @override
  bool shouldReclip(_BehindPanel old) => false;
}

/// Party name, code, people and the menu.
class RoomBar extends ConsumerWidget {
  const RoomBar({super.key, required this.room, this.compact = false});
  final Room room;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
    child: Row(
      children: [
        RoundButton(
          Icons.keyboard_arrow_down_rounded,
          label: 'Leave party',
          size: 44,
          color: Colors.transparent,
          iconColor: C.ink,
          onTap: () => askToLeave(context, ref),
        ),
        Expanded(
          child: Text(
            room.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: T.body(17, weight: 750, color: C.ink),
          ),
        ),
        const SizedBox(width: 8),
        Press(
          label: '${room.members.length} people here. See who',
          tip: "See who's here",
          onTap: () => showPeople(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
            child: AvatarStack(
              [for (final m in room.members.take(compact || MediaQuery.sizeOf(context).width < 360 ? 1 : 3)) m.avatar],
              total: room.members.length,
              size: 30,
              edge: room.settings.lights ? C.ink : C.paints[room.themeIndex],
              fill: C.ink,
              mood: room.playback.isPlaying ? Mood.dancing : Mood.idle,
            ),
          ),
        ),
        RoundButton(Icons.person_add_alt_1_rounded, label: 'Invite people', size: 44, color: C.ink, onTap: () => showInvite(context, ref)),
        const SizedBox(width: 4),
        RoundButton(
          Icons.more_horiz_rounded,
          label: 'Party settings',
          size: 44,
          color: Colors.transparent,
          iconColor: C.ink,
          onTap: () => showRoomSettings(context),
        ),
      ],
    ),
  );
}

// ---- Lobby ----

/// Before the first song. Everyone sits on the loop, and it kicks when someone new shows up.
class Lobby extends ConsumerWidget {
  const Lobby({super.key, required this.room});
  final Room room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countdown = ref.watch(partyProvider.select((s) => s.countdownEndsAt));
    final first = room.current;
    // With the host gone a while, anyone can get it going.
    final canStart = room.isHost || (room.canControl && !room.hostPresent);
    final loop = Expanded(
      child: LayoutBuilder(
        builder: (context, box) {
          final size = math.min(box.maxWidth - 72, box.maxHeight - 64).clamp(140.0, 380.0);
          return Center(
            child: _LobbyLoop(room: room, size: size, countdownEndsAt: countdown),
          );
        },
      ),
    );
    final actions = Padding(
      padding: EdgeInsets.fromLTRB(20, 8, 20, 16 + MediaQuery.paddingOf(context).bottom),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (first != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Press(
                    onTap: () => showQueue(context),
                    label: 'Up first: ${first.title}. ${room.queue.length} in the queue',
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(24)),
                      child: Row(
                        children: [
                          Thumb(first.thumb),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(first.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(16, weight: 700)),
                                Text(
                                  room.queue.length == 1 ? 'Up first' : 'Up first, then ${room.queue.length - 1} more',
                                  style: T.body(14, color: C.soft),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              if (room.canAdd)
                Pill(
                  first == null ? 'Add the first song' : 'Add songs',
                  icon: Icons.add_rounded,
                  color: first == null || !canStart ? C.ink : C.text,
                  textColor: first == null || !canStart ? C.text : C.ink,
                  onTap: () => showAddSong(context),
                ),
              if (first != null && canStart) ...[
                const SizedBox(height: 10),
                Pill(
                  countdown != null
                      ? 'Here we go'
                      : room.startsAt != null
                      ? 'Start it now instead'
                      : 'Start the music',
                  icon: Icons.play_arrow_rounded,
                  color: C.ink,
                  textColor: C.text,
                  onTap: countdown != null ? null : () => act(context, ref.read(partyProvider.notifier).startWithCountdown),
                ),
              ],
              if (room.isHost && countdown == null)
                Press(
                  label: room.startsAt == null ? 'Start at a set time' : 'Change the start time',
                  onTap: () => showStartTime(context),
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14),
                    child: Text(
                      room.startsAt == null ? 'Start at a set time' : 'Change the time',
                      textAlign: TextAlign.center,
                      style: T.body(15, weight: 700, color: C.ink),
                    ),
                  ),
                ),
              if (!canStart)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Text(
                    room.startsAt != null
                        ? 'The music starts by itself. Stay here.'
                        : room.hostPresent
                        ? 'The host starts the music'
                        : 'The host stepped out. If they stay away, you can start it.',
                    textAlign: TextAlign.center,
                    style: T.body(15, weight: 650, color: C.ink),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    final size = MediaQuery.sizeOf(context);
    return Column(
      children: [
        RoomBar(room: room),
        if (size.width > size.height)
          Expanded(
            child: Row(
              children: [
                loop,
                Expanded(
                  child: Center(child: SingleChildScrollView(child: actions)),
                ),
              ],
            ),
          )
        else ...[
          loop,
          actions,
        ],
      ],
    );
  }
}

class _LobbyLoop extends ConsumerWidget {
  const _LobbyLoop({required this.room, required this.size, this.countdownEndsAt});
  final Room room;
  final double size;
  final int? countdownEndsAt;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final people = room.members.take(12).toList();
    final face = size * (people.length > 8 ? 0.17 : 0.21);
    final radius = size / 2 - size * 0.05;
    return SizedBox.square(
      dimension: size + face * 0.6,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SyncLoop(
            size: size,
            stroke: size * 0.085,
            kick: room.members.length,
            mood: countdownEndsAt != null ? LoopMood.busy : LoopMood.idle,
            a: C.ink,
            b: C.text,
          ),
          for (final (i, m) in people.indexed)
            TweenAnimationBuilder<double>(
              key: ValueKey(m.uid),
              tween: Tween(end: -math.pi / 2 + i * 2 * math.pi / people.length),
              duration: Motion.slow,
              curve: Motion.enter,
              builder: (_, angle, child) => Transform.translate(offset: Offset(math.cos(angle), math.sin(angle)) * radius, child: child),
              child: PopIn(
                child: Semantics(
                  label: m.name,
                  child: Avatar(
                    m.avatar,
                    size: face,
                    color: m.uid == room.you ? (room.themeIndex == 0 ? C.gold : C.blue) : C.plum,
                    ring: room.settings.lights ? C.ink : C.paints[room.themeIndex],
                    mood: countdownEndsAt != null ? Mood.dancing : Mood.idle,
                  ),
                ),
              ),
            ),
          if (countdownEndsAt != null)
            _Countdown(endsAt: countdownEndsAt!, size: size)
          else if (room.startsAt != null)
            _StartsIn(room: room, size: size)
          else
            Press(
              label: 'Party code ${room.id.split('').join(' ')}. Tap to invite',
              onTap: () => showInvite(context, ref),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    room.id,
                    textScaler: TextScaler.noScaling,
                    style: T.display(size * 0.115, width: 115, color: C.ink),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Tap to invite',
                    textScaler: TextScaler.noScaling,
                    style: T.body(14, weight: 650, color: C.ink),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Counts on the server's clock, so every phone shows the same number at the same time.
/// The wait for a set time, counted on the server's clock so every phone shows the same second.
class _StartsIn extends ConsumerStatefulWidget {
  const _StartsIn({required this.room, required this.size});
  final Room room;
  final double size;

  @override
  ConsumerState<_StartsIn> createState() => _StartsInState();
}

class _StartsInState extends ConsumerState<_StartsIn> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  void _tick() {
    final left = widget.room.startsAt! - ref.read(clockProvider).now;
    if (left <= 10000 && left > -500) HapticFeedback.mediumImpact();
    if (mounted) setState(() {});
    _timer = Timer(Duration(milliseconds: left % 1000 + 5), _tick);
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final at = DateTime.fromMillisecondsSinceEpoch(widget.room.startsAt!);
    final text = countdownText(widget.room.startsAt! - ref.read(clockProvider).now);
    final last = text.length < 3; // the final ten
    final size = widget.size;
    return Press(
      label: 'Starts in $text. Tap to invite',
      onTap: () => showInvite(context, ref),
      child: SizedBox(
        width: size * 0.54,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: PopIn(
                key: ValueKey(last ? text : ''),
                from: 0.4,
                child: Text(
                  text,
                  textScaler: TextScaler.noScaling,
                  style: T
                      .display(size * (last ? 0.34 : 0.15), width: last ? 130 : 112, weight: 900, color: C.ink)
                      .copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ),
            if (!last) ...[
              const SizedBox(height: 6),
              Text(
                startsYear(at) ? 'to ${at.year}' : 'until ${timeOf(at).format(context)}',
                textScaler: TextScaler.noScaling,
                style: T.body(15, weight: 700, color: C.ink),
              ),
              Text(
                '${widget.room.id}. Tap to invite',
                textScaler: TextScaler.noScaling,
                style: T.body(13, weight: 650, color: C.ink),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Countdown extends ConsumerStatefulWidget {
  const _Countdown({required this.endsAt, required this.size});
  final int endsAt;
  final double size;

  @override
  ConsumerState<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends ConsumerState<_Countdown> {
  Timer? _timer;
  int _left = 3;

  @override
  void initState() {
    super.initState();
    _tick();
  }

  void _tick() {
    final ms = widget.endsAt - ref.read(clockProvider).now;
    final left = (ms / 1000).ceil();
    if (left != _left || _timer == null) {
      HapticFeedback.mediumImpact();
      setState(() => _left = left);
    }
    if (ms > 0) {
      final untilNext = ms % 1000;
      _timer = Timer(Duration(milliseconds: untilNext == 0 ? 1000 : untilNext), _tick);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopIn(
    key: ValueKey(_left),
    from: 0.3,
    child: Text(
      _left > 0 ? '$_left' : 'Go',
      textScaler: TextScaler.noScaling,
      semanticsLabel: 'Starting in $_left',
      style: T.display(widget.size * 0.36, width: 90 + (3 - _left.clamp(0, 3)) * 20, weight: 900, color: C.ink),
    ),
  );
}

// ---- Now playing ----

class NowPlaying extends ConsumerWidget {
  const NowPlaying({super.key, required this.room, this.compact = false});
  final Room room;

  /// Short screens give up the time labels.
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final track = room.current;
    final duration = ref.watch(playerProvider.select((s) => s.duration));
    final party = ref.read(partyProvider.notifier);
    final clock = ref.read(clockProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: Motion.medium,
                  switchInCurve: Motion.enter,
                  layoutBuilder: (now, before) => Stack(alignment: Alignment.centerLeft, children: [...before, ?now]),
                  transitionBuilder: (child, t) => FadeTransition(
                    opacity: t,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, 0.35), end: Offset.zero).animate(t),
                      child: child,
                    ),
                  ),
                  child: Column(
                    key: ValueKey(track?.id),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        track?.title ?? 'Queue is empty',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: T.body(19, weight: 750, color: C.ink),
                      ),
                      From(
                        track == null ? 'Add something to keep it going' : (track.mystery ? 'Who queued this?' : track.addedBy),
                        before: track == null || track.mystery ? '' : 'From ',
                        style: T.body(14, weight: 600, color: C.ink),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              const SyncBadge(),
            ],
          ),
          if (track != null) ...[
            StringBar(
              position: () => room.playback.positionAt(clock.now),
              duration: duration ?? (track.durationMs == null ? null : Duration(milliseconds: track.durationMs!)),
              playing: room.playback.isPlaying,
              plucks: party.reactions,
              onSeek: room.canControl ? (d) => act(context, () => party.seek(d)) : null,
            ),
            if (!compact) ...[_Times(room: room, duration: duration), const SizedBox(height: 6)],
            _Controls(room: room),
          ],
        ],
      ),
    );
  }
}

class _Times extends ConsumerStatefulWidget {
  const _Times({required this.room, this.duration});
  final Room room;
  final Duration? duration;

  @override
  ConsumerState<_Times> createState() => _TimesState();
}

class _TimesState extends ConsumerState<_Times> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) {
    if (widget.room.playback.isPlaying) setState(() {});
  });

  @override
  void initState() {
    super.initState();
    _timer.isActive;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.duration?.inMilliseconds ?? widget.room.current?.durationMs;
    var at = widget.room.playback.positionAt(ref.read(clockProvider).now).inMilliseconds;
    if (total != null) at = math.min(at, total);
    final style = T.body(13, weight: 650, color: C.ink).copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return ExcludeSemantics(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(formatMs(at), style: style),
          Text(total == null ? '' : formatMs(total), style: style),
        ],
      ),
    );
  }
}

/// The loop, closed when this phone is on the same beat as everyone else.
class SyncBadge extends ConsumerWidget {
  const SyncBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(partyProvider.select((s) => s.phase == PartyPhase.reconnecting));
    final player = ref.watch(playerProvider);
    final room = ref.watch(partyProvider.select((s) => s.room));
    if (room == null || room.current == null) return const SizedBox();
    final (text, mood) = switch (player) {
      _ when offline => ('Reconnecting', LoopMood.busy),
      PlayerStatus(failed: true) => ("Can't play here", LoopMood.idle),
      PlayerStatus(pausedHere: true) => ('Catch up', LoopMood.idle),
      _ when !room.playback.isPlaying => ('Paused', LoopMood.synced),
      PlayerStatus(inSync: true) => ('In sync', LoopMood.synced),
      _ => ('Syncing', LoopMood.busy),
    };
    final badge = AnimatedContainer(
      duration: Motion.fast,
      padding: const EdgeInsets.fromLTRB(8, 7, 14, 7),
      decoration: const ShapeDecoration(shape: StadiumBorder(), color: C.ink),
      child: AnimatedSize(
        duration: Motion.fast,
        curve: Motion.enter,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SyncLoop(size: 22, stroke: 3.6, mood: mood),
            const SizedBox(width: 7),
            Text(text, style: T.body(13, weight: 700)),
          ],
        ),
      ),
    );
    if (!player.pausedHere || offline) return Semantics(liveRegion: true, child: badge);
    return Press(
      label: 'Paused on your phone. Tap to catch up',
      onTap: () => ref.read(playerProvider.notifier).resume?.call(),
      child: badge,
    );
  }
}

class _Controls extends ConsumerWidget {
  const _Controls({required this.room});
  final Room room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final party = ref.read(partyProvider.notifier);
    final playing = room.playback.isPlaying;
    final index = room.playback.index;
    if (room.canControl) {
      return Row(
        children: [
          RoundButton(
            Icons.skip_previous_rounded,
            label: 'Previous song',
            size: 56,
            color: const Color(0x26150A26),
            iconColor: C.ink,
            onTap: index == 0 ? null : () => act(context, () => party.goTo(index - 1)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Press(
              label: playing ? 'Pause for everyone' : 'Play for everyone',
              tip: playing ? 'Pause for everyone' : 'Play for everyone',
              onTap: () => act(context, party.togglePlay),
              child: Container(
                height: 56,
                decoration: const ShapeDecoration(shape: StadiumBorder(), color: C.ink),
                child: PlayPause(playing: playing),
              ),
            ),
          ),
          const SizedBox(width: 10),
          RoundButton(
            Icons.skip_next_rounded,
            label: 'Next song',
            size: 56,
            color: const Color(0x26150A26),
            iconColor: C.ink,
            onTap: index + 1 >= room.queue.length ? null : () => act(context, () => party.goTo(index + 1)),
          ),
        ],
      );
    }
    final votes = room.votes;
    if (!votes.enabled) {
      return SizedBox(
        height: 56,
        child: Center(
          child: Text(
            room.hostPresent ? 'The host is on the controls' : 'The host stepped out. The queue plays on.',
            style: T.body(15, weight: 650, color: C.ink),
          ),
        ),
      );
    }
    final voted = votes.voters.contains(room.you);
    return Press(
      label: 'Vote to skip. ${votes.votes} of ${votes.required} votes',
      onTap: voted ? null : () => act(context, party.voteSkip),
      child: Container(
        height: 56,
        clipBehavior: Clip.antiAlias,
        decoration: const ShapeDecoration(shape: StadiumBorder(), color: C.ink),
        child: Stack(
          children: [
            // Fills up as votes come in.
            AnimatedFractionallySizedBox(
              duration: Motion.medium,
              curve: Motion.enter,
              alignment: Alignment.centerLeft,
              widthFactor: (votes.votes / math.max(1, votes.required)).clamp(0, 1),
              heightFactor: 1,
              child: const ColoredBox(color: C.line),
            ),
            Center(
              child: Text(
                voted ? 'You voted. ${votes.required - votes.votes} more to skip' : 'Vote to skip  ${votes.votes}/${votes.required}',
                style: T.body(16, weight: 700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class PlayPause extends StatefulWidget {
  const PlayPause({super.key, required this.playing});
  final bool playing;

  @override
  State<PlayPause> createState() => _PlayPauseState();
}

class _PlayPauseState extends State<PlayPause> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 260), value: widget.playing ? 1 : 0);

  @override
  void didUpdateWidget(PlayPause old) {
    super.didUpdateWidget(old);
    widget.playing ? _c.forward() : _c.reverse();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: AnimatedIcon(
      icon: AnimatedIcons.play_pause,
      progress: CurvedAnimation(parent: _c, curve: Curves.easeInOutCubic),
      color: C.text,
      size: 32,
    ),
  );
}

// ---- Panel ----

class _Panel extends ConsumerStatefulWidget {
  const _Panel({super.key, required this.room});
  final Room room;

  @override
  ConsumerState<_Panel> createState() => _PanelState();
}

class _PanelState extends ConsumerState<_Panel> {
  late int _tab = widget.room.isMovie ? 1 : 0;
  int _seen = 0;

  @override
  void initState() {
    super.initState();
    _seen = _userLines(ref.read(partyProvider).chat);
  }

  int _userLines(List<ChatLine> chat) => chat.where((l) => !l.isSystem).length;

  @override
  Widget build(BuildContext context) {
    final lines = ref.watch(partyProvider.select((s) => _userLines(s.chat)));
    if (_tab == 1) _seen = lines;
    final unread = math.max(0, lines - _seen);
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Container(
      decoration: const BoxDecoration(
        color: C.ink,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          children: [
            Column(
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        for (final (i, name) in const ['Up next', 'Chat', 'Lyrics'].indexed)
                          _Tab(
                            name: name,
                            on: _tab == i,
                            badge: i == 1 ? unread : 0,
                            onTap: () {
                              setState(() => _tab = i);
                              ref.read(analyticsProvider).log('tab_opened', {
                                'tab': const ['queue', 'chat', 'lyrics'][i],
                              });
                            },
                          ),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: IndexedStack(
                    index: _tab,
                    children: [
                      QueueTab(room: widget.room),
                      const ChatTab(),
                      LyricsTab(active: _tab == 2),
                    ],
                  ),
                ),
                if (!typing && box.maxHeight > 220) const ReactionBar(),
              ],
            ),
            Positioned.fill(child: ReactionField(stream: ref.read(partyProvider.notifier).reactions)),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.name, required this.on, required this.onTap, this.badge = 0});
  final String name;
  final bool on;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    selected: on,
    label: badge > 0 ? '$name, $badge new' : name,
    child: Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The active tab gets louder by getting wider.
          TweenAnimationBuilder<double>(
            tween: Tween(end: on ? 1 : 0),
            duration: Motion.medium,
            curve: Motion.enter,
            builder: (_, t, _) => Text(
              name,
              style: T.display(20, width: 85 + 35 * t, weight: 600 + 250 * t, color: Color.lerp(C.soft, C.text, t)!),
            ),
          ),
          if (badge > 0)
            PopIn(
              key: ValueKey(badge),
              from: 0.5,
              child: Container(
                margin: const EdgeInsets.only(left: 6),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: const ShapeDecoration(shape: StadiumBorder(), color: C.pink),
                child: Text(badge > 99 ? '99+' : '$badge', style: T.body(12, weight: 750, color: C.ink)),
              ),
            ),
        ],
      ),
    ),
  );
}

class ReactionBar extends ConsumerWidget {
  const ReactionBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Container(
    color: C.plum,
    padding: EdgeInsets.only(bottom: 6 + MediaQuery.paddingOf(context).bottom),
    height: 62 + MediaQuery.paddingOf(context).bottom,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
      children: [
        for (final MapEntry(key: emoji, value: name) in Cast.stickers.entries)
          Press(
            label: 'React: $name',
            tip: name,
            depth: 0.25,
            onTap: () => ref.read(partyProvider.notifier).react(emoji),
            child: SizedBox.square(dimension: 54, child: Center(child: Sticker(emoji, size: 50))),
          ),
      ],
    ),
  );
}

Future<void> shareInvite(WidgetRef ref, Room room) async {
  final link = '${ref.read(siteUrlProvider)}/j/${room.id}?f=${room.you}';
  final result = await SharePlus.instance.share(
    ShareParams(
      text: room.startsAt != null && startsYear(DateTime.fromMillisecondsSinceEpoch(room.startsAt!))
          ? "Let's start the new year on the same song, at the same second. Be here before 12: $link"
          : 'Listen with me on Sync Music. Same song, same second: $link',
    ),
  );
  if (result.status == ShareResultStatus.success) ref.read(analyticsProvider).log('invite_shared');
}
