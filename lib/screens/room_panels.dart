import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/core/season.dart';
import 'package:sync_music/screens/crews.dart';
import 'package:sync_music/screens/room.dart';
import 'package:sync_music/screens/room_tabs.dart';
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

/// Panels stay open while the party changes, so each one watches the room itself.
class _WithRoom extends ConsumerWidget {
  const _WithRoom(this.builder);
  final Widget Function(BuildContext, WidgetRef, Room) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(partyProvider.select((s) => s.room));
    return room == null ? const SizedBox() : builder(context, ref, room);
  }
}

void showQueue(BuildContext context) => showPanel<void>(
  context,
  id: 'queue',
  title: 'Queue',
  tall: true,
  builder: (_) => _WithRoom((_, _, room) => QueueTab(room: room, wholeQueue: room.inLobby)),
);

void showInvite(BuildContext context, WidgetRef ref) {
  final link = '${ref.read(siteUrlProvider)}/j/';
  final me = ref.read(partyProvider).room?.you ?? '';
  ref.read(meProvider.notifier).refresh(); // someone may have joined a crew since
  showPanel<void>(
    context,
    id: 'invite',
    title: 'Bring people in',
    builder: (_) => _WithRoom(
      (context, ref, room) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CrewCalls(room: room),
            Text('Any phone camera can scan this.', style: T.body(16, color: C.soft)),
            const SizedBox(height: 18),
            Center(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(color: C.text, borderRadius: BorderRadius.circular(32)),
                child: QrImageView(
                  data: '$link${room.id}?f=$me',
                  size: 200,
                  padding: EdgeInsets.zero,
                  semanticsLabel: 'QR code to join the party',
                  eyeStyle: const QrEyeStyle(eyeShape: QrEyeShape.circle, color: C.ink),
                  dataModuleStyle: const QrDataModuleStyle(dataModuleShape: QrDataModuleShape.circle, color: C.ink),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Press(
              label: 'Copy code ${room.id.split('').join(' ')}',
              onTap: () {
                Clipboard.setData(ClipboardData(text: room.id));
                Navigator.pop(context);
                toast(context, 'Code copied');
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(room.id, style: T.display(34, width: 120)),
                    const SizedBox(width: 12),
                    const Icon(Icons.copy_rounded, color: C.soft, size: 22),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Pill('Send the link', icon: Icons.ios_share_rounded, onTap: () => shareInvite(ref, room)),
          ],
        ),
      ),
    ),
  );
}

void showPeople(BuildContext context) => showPanel<void>(
  context,
  id: 'people',
  title: "Who's here",
  builder: (_) => _WithRoom(
    (context, ref, room) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(24, 0, 12, 20),
      children: [
        for (final m in room.members)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Avatar(
                  m.avatar,
                  size: 48,
                  color: m.uid == room.you ? C.blue : C.plumUp,
                  mood: m.away ? Mood.asleep : (room.playback.isPlaying ? Mood.dancing : Mood.idle),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(m.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: 700)),
                      if (m.isHost || m.uid == room.you || m.away)
                        Text(
                          [if (m.uid == room.you) 'You', if (m.isHost) 'Host', if (m.away) 'Stepped out'].join(', '),
                          style: T.body(14, color: C.soft),
                        ),
                    ],
                  ),
                ),
                if (m.uid != room.you)
                  RoundButton(
                    Icons.more_horiz_rounded,
                    label: 'More about ${m.name}',
                    color: Colors.transparent,
                    iconColor: C.soft,
                    onTap: () => showPerson(context, uid: m.uid, name: m.name, avatar: m.avatar),
                  ),
              ],
            ),
          ),
        CrewCard(room: room),
      ],
    ),
  ),
);

/// Mute, report or remove someone.
void showPerson(BuildContext context, {required String uid, required String name, required String avatar}) => showPanel<void>(
  context,
  id: 'person',
  builder: (panel) => _WithRoom((_, ref, room) {
    final here = room.members.where((m) => m.uid == uid).firstOrNull;
    final muted = ref.watch(mutedProvider).contains(uid);
    Widget item(IconData icon, String text, String hint, VoidCallback onTap) => ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      leading: Icon(icon, color: C.text),
      title: Text(text, style: T.body(17, weight: 650)),
      subtitle: Text(hint, style: T.body(14, color: C.soft)),
      onTap: onTap,
    );
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 32),
          Center(
            child: Avatar(avatar, size: 92, color: C.plumUp, mood: muted ? Mood.asleep : Mood.idle),
          ),
          const SizedBox(height: 10),
          Text(name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.display(26)),
          const SizedBox(height: 14),
          item(
            muted ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            muted ? 'Unmute' : 'Mute',
            muted ? 'Show their messages again.' : "Hide their messages from you. They won't know.",
            () => ref.read(mutedProvider.notifier).toggle(uid),
          ),
          item(Icons.flag_outlined, 'Report', 'Tell us, and mute them here.', () async {
            final yes = await confirm(
              panel,
              title: 'Report $name?',
              body: 'We get their name and their last messages in this party, and look at every report.',
              yes: 'Report',
            );
            if (!yes || !panel.mounted) return;
            final sent = await act(panel, () => ref.read(partyProvider.notifier).report(uid, name));
            if (!sent || !panel.mounted) return;
            if (!ref.read(mutedProvider).contains(uid)) ref.read(mutedProvider.notifier).toggle(uid);
            Navigator.pop(panel);
            if (context.mounted) toast(context, 'Reported. Thanks for looking out.');
          }),
          if (room.isHost && here != null && !here.isHost)
            item(Icons.person_remove_rounded, 'Remove', 'Out of this party for 5 minutes.', () async {
              final yes = await confirm(
                panel,
                title: 'Remove $name?',
                body: "They can't come back for 5 minutes. Three times and they're out for good.",
                yes: 'Remove',
              );
              if (!yes || !panel.mounted) return;
              final gone = await act(panel, () => ref.read(partyProvider.notifier).kick(here.socketId));
              if (gone && panel.mounted) Navigator.pop(panel);
            }),
          const SizedBox(height: 16),
        ],
      ),
    );
  }),
);

/// The host picks when the music starts by itself.
void showStartTime(BuildContext context) => showPanel<void>(
  context,
  id: 'start_time',
  title: 'When does it start?',
  builder: (panel) => _WithRoom((_, ref, room) {
    final party = ref.read(partyProvider.notifier);
    final now = DateTime.now();
    final midnight = DateTime(now.year, now.month, now.day + 1);
    Future<void> set(DateTime? at) async {
      final ok = await act(panel, () => party.startAt(at));
      if (ok && panel.mounted) Navigator.pop(panel);
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'The first song starts by itself, at that exact second, on every phone that has the party open.',
            style: T.body(16, color: C.soft),
          ),
          const SizedBox(height: 22),
          if (newYearAhead(now) case final newYear? when newYear != midnight) ...[
            Pill('As ${newYear.year} begins', onTap: () => set(newYear)),
            const SizedBox(height: 10),
            Pill('At midnight tonight', color: C.plumUp, textColor: C.text, onTap: () => set(midnight)),
          ] else
            Pill(startsYear(midnight) ? 'As ${midnight.year} begins' : 'At midnight', onTap: () => set(midnight)),
          const SizedBox(height: 10),
          Pill(
            'Pick a time',
            color: C.plumUp,
            textColor: C.text,
            onTap: () async {
              final t = await showTimePicker(context: panel, initialTime: TimeOfDay.fromDateTime(now.add(const Duration(minutes: 30))));
              if (t == null) return;
              final today = DateTime(now.year, now.month, now.day, t.hour, t.minute);
              await set(today.isAfter(DateTime.now()) ? today : DateTime(now.year, now.month, now.day + 1, t.hour, t.minute));
            },
          ),
          if (room.startsAt != null) ...[
            const SizedBox(height: 10),
            Pill('No set time', color: C.plumUp, textColor: C.text, onTap: () => set(null)),
          ],
        ],
      ),
    );
  }),
);

void showRoomSettings(BuildContext context) => showPanel<void>(
  context,
  id: 'rules',
  title: 'The rules',
  builder: (_) => _WithRoom((context, ref, room) {
    final party = ref.read(partyProvider.notifier);
    final s = room.settings;
    Widget rule(String title, String hint, String key, bool on) => MergeSemantics(
      child: InkWell(
        onTap: room.isHost ? () => act(context, () => party.setSetting(key, !on)) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: T.body(17, weight: 700)),
                    Text(hint, style: T.body(14, color: C.soft)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Switch(value: on, onChanged: room.isHost ? (v) => act(context, () => party.setSetting(key, v)) : null),
            ],
          ),
        ),
      ),
    );
    return ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.only(bottom: 20),
      children: [
        if (!room.isHost)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text('The host sets these.', style: T.body(16, color: C.soft)),
          ),
        rule('Pass the aux', 'One song each, in turns. Nobody hogs the queue.', 'fairQueue', s.fairQueue),
        rule('Mystery DJ', 'Hide who queued what. Everyone guesses.', 'mystery', s.mystery),
        rule('Skip votes', 'Half the room can skip a song. Needs 3 people.', 'voteSkip', s.voteSkip),
        rule('Everyone can add songs', 'Turn off to pick them all yourself.', 'guestQueueing', s.guestQueueing),
        rule('Everyone gets the controls', 'Play, pause and skip for the whole party.', 'guestControls', s.guestControls),
        rule('DJ lights', 'Beams and colours that move with the beat, on every screen.', 'lights', s.lights),
        if (room.isHost) ...[
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              children: [
                Expanded(child: Text('Paint the room', style: T.body(17, weight: 700))),
                for (final (i, c) in C.paints.indexed)
                  Press(
                    label: '${C.paintNames[i]} room',
                    selected: i == room.themeIndex,
                    depth: 0.15,
                    onTap: () => act(context, () => party.setTheme(i)),
                    child: SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: AnimatedContainer(
                          duration: Motion.fast,
                          width: i == room.themeIndex ? 40 : 30,
                          height: i == room.themeIndex ? 40 : 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: c,
                            border: Border.all(color: i == room.themeIndex ? C.text : c, width: 3),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }),
);
