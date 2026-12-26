import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/core/socket_api.dart';
import 'package:sync_music/screens/add_song.dart' show askForName;
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

String _names(Crew crew) {
  final n = [for (final m in crew.members) m.name];
  return switch (n.length) {
    0 || 1 => 'Just you so far',
    2 => '${n[0]} and ${n[1]}',
    _ => '${n[0]}, ${n[1]} and ${n.length - 2} more',
  };
}

/// Your crews on the home screen. One tap starts a party and calls everyone.
class CrewList extends ConsumerWidget {
  const CrewList({super.key, required this.onGather});
  final Future<void> Function(Crew) onGather;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crews = ref.watch(meProvider.select((m) => m.crews));
    if (crews.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 32),
        Semantics(header: true, child: Text('Your crews', style: T.display(24))),
        const SizedBox(height: 6),
        for (final crew in crews)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Press(
                    label: '${crew.name}, ${_names(crew)}',
                    depth: 0.03,
                    onTap: () => _open(context, ref, crew),
                    child: Row(
                      children: [
                        AvatarStack(
                          [for (final m in crew.members) m.avatar],
                          total: 0,
                          size: 40,
                          mood: crew.live == null ? null : Mood.dancing,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(crew.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: 700)),
                              Text(
                                crew.live == null ? _names(crew) : 'On right now',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: T.body(14, color: crew.live == null ? C.soft : C.lime),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Pill(
                  crew.live == null ? 'Call them in' : 'Hop in',
                  compact: true,
                  expand: false,
                  color: crew.live == null ? C.gold : C.lime,
                  onTap: () => onGather(crew),
                ),
              ],
            ),
          ),
      ],
    );
  }

  void _open(BuildContext context, WidgetRef ref, Crew crew) => showPanel<void>(
    context,
    id: 'crew',
    title: crew.name,
    builder: (panel) => ListView(
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      children: [
        for (final m in crew.members)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Avatar(m.avatar, size: 48),
                const SizedBox(width: 14),
                Expanded(child: Text(m.name, style: T.body(17, weight: 700))),
              ],
            ),
          ),
        const SizedBox(height: 16),
        Pill(
          'Leave this crew',
          color: C.plumUp,
          textColor: C.text,
          onTap: () async {
            final yes = await confirm(panel, title: 'Leave ${crew.name}?', body: "You won't hear when they start a party.", yes: 'Leave');
            if (!yes || !panel.mounted) return;
            final left = await act(panel, () => ref.read(meProvider.notifier).leaveCrew(crew.id));
            if (left && panel.mounted) Navigator.pop(panel);
          },
        ),
      ],
    ),
  );
}

/// In the people list: keep this group for next time, or join the crew someone made.
class CrewCard extends ConsumerWidget {
  const CrewCard({super.key, required this.room});
  final Room room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final crew = room.crew;
    final party = ref.read(partyProvider.notifier);
    if (crew == null && room.members.length < 2) return const SizedBox();
    final inIt = crew != null && crew.members.contains(room.you);
    return Container(
      margin: const EdgeInsets.fromLTRB(0, 14, 12, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: inIt ? C.plumUp : C.gold, borderRadius: BorderRadius.circular(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            crew == null
                ? 'Good crowd?'
                : inIt
                ? crew.name
                : 'Join ${crew.name}',
            style: T.display(21, color: inIt ? C.text : C.ink),
          ),
          const SizedBox(height: 4),
          Text(
            crew == null
                ? 'Keep it as a crew. Next time, one tap calls everyone in.'
                : inIt
                ? "You're in, ${crew.members.length == 1 ? 'the first one' : 'with ${crew.members.length - 1} more'}. Find it on the home screen."
                : 'You get a ping when someone in it starts a party. Leave whenever.',
            style: T.body(15, weight: 600, color: inIt ? C.soft : C.ink),
          ),
          if (!inIt) ...[
            const SizedBox(height: 14),
            Pill(
              crew == null ? 'Make it a crew' : 'Count me in',
              compact: true,
              color: C.ink,
              textColor: C.text,
              onTap: () async {
                if (crew != null) {
                  await act(context, party.joinCrew);
                  return;
                }
                final name = await askForName(context, title: 'Name the crew', initial: room.name);
                if (name != null && context.mounted) await act(context, () => party.saveCrew(name));
              },
            ),
          ],
        ],
      ),
    );
  }
}

/// People from your crews who aren't here. Tap one to call them in.
class CrewCalls extends ConsumerStatefulWidget {
  const CrewCalls({super.key, required this.room});
  final Room room;

  @override
  ConsumerState<CrewCalls> createState() => _CrewCallsState();
}

class _CrewCallsState extends ConsumerState<CrewCalls> {
  final _busy = <String>{}, _called = <String>{};
  String? _said;

  Future<void> _call(String uid, String name) async {
    if (_busy.contains(uid) || _called.contains(uid)) return;
    setState(() => _busy.add(uid));
    String said;
    try {
      await ref.read(partyProvider.notifier).invite(uid);
      _called.add(uid);
      said = 'Called $name in.';
    } on CommandException catch (e) {
      said = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy.remove(uid);
      _said = said;
    });
  }

  @override
  Widget build(BuildContext context) {
    final here = {
      widget.room.you,
      for (final m in widget.room.members)
        if (!m.away) m.uid,
    };
    final out = {
      for (final crew in ref.watch(meProvider.select((m) => m.crews)))
        for (final m in crew.members)
          if (!here.contains(m.uid)) m.uid: m,
    }.values;
    if (out.isEmpty) return const SizedBox();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(_said ?? 'Tap someone from your crews to call them in.', style: T.body(16, color: C.soft)),
        ),
        const SizedBox(height: 14),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final m in out)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Press(
                    label: _called.contains(m.uid) ? '${m.name}, called' : 'Call ${m.name} in',
                    onTap: () => _call(m.uid, m.name),
                    child: SizedBox(
                      width: 76,
                      child: Column(
                        children: [
                          Avatar(
                            m.avatar,
                            size: 64,
                            color: _called.contains(m.uid) ? C.lime : C.plumUp,
                            mood: _called.contains(m.uid) ? Mood.dancing : Mood.asleep,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _called.contains(m.uid) ? 'Called' : m.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(14, weight: 700, color: _called.contains(m.uid) ? C.lime : C.text),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 26),
      ],
    );
  }
}

/// What it takes to get a face, in a few words.
String howToEarn(String face) => switch (Cast.earned[face]) {
  (by: 'friends', count: 1) => 'Bring a friend to a party',
  (by: 'friends', :final count) => 'Bring $count friends',
  (by: 'newYear', count: _) => "Hear a song with friends as the new year begins",
  (by: _, :final count) => 'Party $count weeks in a row',
  null => '',
};

/// A new face just unlocked.
void showEarned(BuildContext context, WidgetRef ref, String face) => showPanel<void>(
  context,
  id: 'new_face',
  builder: (panel) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(child: Character(Cast.nameFor(face), width: 240, mood: Mood.dancing, hype: 1)),
        Text('${Cast.nameFor(face)} is yours', textAlign: TextAlign.center, style: T.display(30)),
        const SizedBox(height: 8),
        Text(
          switch (Cast.earned[face]?.by) {
            'friends' => 'For bringing people in.',
            'newYear' => 'For starting the year together. Nobody can get it after today.',
            _ => 'For showing up, week after week.',
          },
          textAlign: TextAlign.center,
          style: T.body(16, color: C.soft),
        ),
        const SizedBox(height: 24),
        Pill(
          'Be ${Cast.nameFor(face)}',
          onTap: () {
            final user = ref.read(userProvider);
            ref.read(userProvider.notifier).save(name: user.name, avatar: face);
            Navigator.pop(panel);
          },
        ),
        const SizedBox(height: 10),
        Pill('Later', color: C.plumUp, textColor: C.text, onTap: () => Navigator.pop(panel)),
      ],
    ),
  ),
);
