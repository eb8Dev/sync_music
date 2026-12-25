import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/services/notification_service.dart';
import 'package:sync_music/services/support_service.dart';
import 'package:sync_music/state/party.dart';

/// The party is over. A card worth posting.
class RecapScreen extends ConsumerStatefulWidget {
  const RecapScreen({super.key});

  @override
  ConsumerState<RecapScreen> createState() => _RecapScreenState();
}

class _RecapScreenState extends ConsumerState<RecapScreen> {
  final _card = GlobalKey();
  bool _sharing = false;

  Future<void> _share() async {
    setState(() => _sharing = true);
    try {
      final boundary = _card.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1080 / boundary.size.width);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      final file = File('${(await getTemporaryDirectory()).path}/sync-music-recap.png');
      await file.writeAsBytes(png!.buffer.asUint8List());
      final result = await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: 'Our party on Sync Music ${ref.read(serverUrlProvider)}'),
      );
      if (result.status == ShareResultStatus.success) ref.read(analyticsProvider).log('recap_shared');
    } catch (_) {
      if (mounted) toast(context, "Couldn't make the picture. Take a screenshot instead.");
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _done() {
    final recap = ref.read(partyProvider).recap;
    ref.read(partyProvider.notifier).reset();
    // Now they know what the app is for, notifications make sense.
    NotificationService().requestPermission().catchError((_) {});
    // Ask for a rating only after a party that went well.
    if (recap != null && recap.songs >= 5 && recap.people >= 2) SupportService().requestReview();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(partyProvider);
    final recap = state.recap;
    final paint = C.paints[state.room?.themeIndex ?? 0];
    final worthIt = recap != null && recap.songs > 0;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: lightOnDark,
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: worthIt
                          ? Center(
                              child: FittedBox(
                                child: PopIn(
                                  from: 0.8,
                                  child: RepaintBoundary(
                                    key: _card,
                                    child: RecapCard(recap: recap, paint: paint),
                                  ),
                                ),
                              ),
                            )
                          : Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Center(child: Character.duo(width: 330, mood: Mood.asleep)),
                                const SizedBox(height: 20),
                                const Headline("That's\na wrap.", size: 58),
                                const SizedBox(height: 14),
                                Text(state.endMessage ?? '', style: T.body(18, color: C.soft)),
                              ],
                            ),
                    ),
                    const SizedBox(height: 18),
                    if (worthIt) ...[
                      Pill('Share it', icon: Icons.ios_share_rounded, busy: _sharing, onTap: _share),
                      const SizedBox(height: 10),
                    ],
                    Pill('Back home', color: worthIt ? C.plumUp : C.gold, textColor: worthIt ? C.text : C.ink, onTap: _done),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fixed size, so the shared picture looks the same from every phone.
class RecapCard extends StatelessWidget {
  const RecapCard({super.key, required this.recap, required this.paint});
  final Recap recap;
  final Color paint;

  Widget _award(String title, RecapPerson who, String detail) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Expanded(
          child: From('${who.avatar} ${who.name}', style: T.body(17, weight: 750, color: C.ink)),
        ),
        const SizedBox(width: 8),
        Text('$title, $detail', style: T.body(13, weight: 600, color: C.ink)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Container(
      width: 360,
      height: 600,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: paint, borderRadius: BorderRadius.circular(36)),
      child: Stack(
        children: [
          Positioned(
            right: -84,
            top: -96,
            child: SyncLoop(size: 250, stroke: 34, mood: LoopMood.synced, closed: C.ink),
          ),
          Padding(
            padding: const EdgeInsets.all(26),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 170,
                  child: Text(
                    recap.name,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(18, weight: 750, color: C.ink, height: 1.2),
                  ),
                ),
                const Spacer(),
                Text('${recap.songs}', style: T.display(132, width: 140, weight: 900, color: C.ink)),
                Text(recap.songs == 1 ? 'song, same second' : 'songs, same second', style: T.display(22, color: C.ink)),
                const SizedBox(height: 10),
                Text(
                  '${recap.people} ${recap.people == 1 ? 'person' : 'people'}, ${recap.minutes} min'
                  '${recap.reactions > 0 ? ', ${recap.reactions} ${recap.topEmoji ?? 'reactions'}' : ''}',
                  style: T.body(16, weight: 650, color: C.ink),
                ),
                const Spacer(),
                if (recap.topTitle != null) ...[
                  Text('Song of the night', style: T.body(13, weight: 600, color: C.ink)),
                  const SizedBox(height: 2),
                  Text(
                    recap.topTitle!,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(17, weight: 750, color: C.ink, height: 1.2),
                  ),
                ],
                if (recap.topDj != null) _award('best aux', recap.topDj!, '${recap.topDj!.score} hype'),
                if (recap.bestGuesser != null) _award('best guesser', recap.bestGuesser!, '${recap.bestGuesser!.score} right'),
                const SizedBox(height: 22),
                Row(
                  children: [
                    Image.asset('assets/new_sync_music_foreground.png', width: 30, height: 30),
                    const SizedBox(width: 8),
                    Text('Sync Music', style: T.display(17, color: C.ink)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
