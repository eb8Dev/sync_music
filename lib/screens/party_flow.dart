import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/screens/recap.dart';
import 'package:sync_music/screens/room.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

/// Everything between "join" and "home" is this one route. The party's phase picks the view, so
/// no two party screens can ever be stacked or out of step.
class PartyFlow extends ConsumerWidget {
  const PartyFlow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(partyProvider.select((s) => s.phase));
    final party = ref.read(partyProvider.notifier);
    final view = switch (phase) {
      PartyPhase.joining || PartyPhase.none => const JoiningView(key: ValueKey('joining')),
      PartyPhase.live || PartyPhase.reconnecting => const RoomScreen(key: ValueKey('room')),
      PartyPhase.ended => const RecapScreen(key: ValueKey('ended')),
      PartyPhase.kicked => const KickedView(key: ValueKey('kicked')),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        switch (phase) {
          case PartyPhase.joining:
            party.cancelJoin();
          case PartyPhase.live || PartyPhase.reconnecting:
            askToLeave(context, ref);
          case PartyPhase.ended || PartyPhase.kicked:
            party.reset();
          case PartyPhase.none:
            break;
        }
      },
      child: AnimatedSwitcher(
        duration: Motion.medium,
        switchInCurve: Motion.enter,
        transitionBuilder: (child, t) => FadeTransition(opacity: t, child: child),
        child: view,
      ),
    );
  }
}

Future<void> askToLeave(BuildContext context, WidgetRef ref) async {
  final room = ref.read(partyProvider).room;
  final party = ref.read(partyProvider.notifier);
  if (room == null) return party.leave();
  if (!room.isHost) {
    final yes = await confirm(
      context,
      title: 'Heading out?',
      body: 'The party goes on. You can jump back in from the home screen.',
      yes: 'Leave',
      no: 'Stay',
    );
    if (yes) party.leave();
    return;
  }
  final choice = await showPanel<String>(
    context,
    id: 'leave',
    title: 'Heading out?',
    builder: (context) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "It's your party. End it to get everyone the recap, or slip out and let the queue play on.",
            style: T.body(16, color: C.soft),
          ),
          const SizedBox(height: 24),
          Pill('End party for everyone', color: C.pink, onTap: () => Navigator.pop(context, 'end')),
          const SizedBox(height: 10),
          Pill('Just leave', color: C.plumUp, textColor: C.text, onTap: () => Navigator.pop(context, 'leave')),
          const SizedBox(height: 10),
          Pill('Stay', color: C.plumUp, textColor: C.text, onTap: () => Navigator.pop(context)),
        ],
      ),
    ),
  );
  if (choice == 'leave') party.leave();
  if (choice == 'end' && context.mounted) await act(context, party.endParty);
}

class JoiningView extends ConsumerStatefulWidget {
  const JoiningView({super.key});

  @override
  ConsumerState<JoiningView> createState() => _JoiningViewState();
}

class _JoiningViewState extends ConsumerState<JoiningView> {
  bool _slow = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(seconds: 5), () {
      if (mounted) setState(() => _slow = true);
    });
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: darkOnPaint,
    child: Scaffold(
      backgroundColor: C.gold,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              Expanded(
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(
                      width: 320,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SyncLoop(
                            size: 200,
                            stroke: 22,
                            mood: LoopMood.busy,
                            a: C.ink,
                            b: C.pink,
                            child: Avatar(ref.watch(userProvider).avatar, size: 96, color: C.ink, mood: Mood.dancing),
                          ),
                          const SizedBox(height: 40),
                          const Headline('Getting you in', size: 38, color: C.ink),
                          const SizedBox(height: 12),
                          AnimatedOpacity(
                            opacity: _slow ? 1 : 0,
                            duration: Motion.medium,
                            child: Text(
                              'The server was napping. Waking it can take up to a minute.',
                              textAlign: TextAlign.center,
                              style: T.body(16, weight: 600, color: C.ink),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Pill('Cancel', color: C.ink, textColor: C.text, onTap: ref.read(partyProvider.notifier).cancelJoin),
            ],
          ),
        ),
      ),
    ),
  );
}

class KickedView extends ConsumerWidget {
  const KickedView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Spacer(),
            const Headline("You're out.", size: 54),
            const SizedBox(height: 14),
            Text(ref.watch(partyProvider.select((s) => s.endMessage)) ?? '', style: T.body(18, color: C.soft)),
            const Spacer(),
            Pill('Back home', onTap: ref.read(partyProvider.notifier).reset),
          ],
        ),
      ),
    ),
  );
}
