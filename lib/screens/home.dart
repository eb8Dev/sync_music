import 'dart:async';
import 'dart:io';
import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_update/in_app_update.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/core/links.dart';
import 'package:sync_music/core/season.dart';
import 'package:sync_music/screens/crews.dart';
import 'package:sync_music/screens/playlists.dart';
import 'package:sync_music/screens/scan.dart';
import 'package:sync_music/screens/settings.dart';
import 'package:sync_music/screens/welcome.dart';
import 'package:sync_music/services/notification_service.dart';
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/open_parties.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  StreamSubscription<Uri>? _links;
  StreamSubscription<String>? _taps;

  @override
  void initState() {
    super.initState();
    // Also delivers the link that opened the app.
    _links = AppLinks().uriLinkStream.listen((uri) {
      final code = parsePartyCode('$uri');
      if (code == null) return;
      ref.read(analyticsProvider).log('join_link_opened');
      _join(code, from: parseInviter('$uri'));
    }, onError: (_) {});
    _taps = NotificationService().onTap((code) {
      if (!mounted) return;
      ref.read(analyticsProvider).log('notification_opened');
      _join(code);
    });
    if (!kIsWeb && kReleaseMode && Platform.isAndroid) unawaited(_offerUpdate());
  }

  /// Usually downloads the update while the app stays usable. A release marked urgent in Play fills
  /// the screen until it's installed.
  Future<void> _offerUpdate() async {
    try {
      var info = await InAppUpdate.checkForUpdate();
      while (info.updatePriority >= 4 && info.immediateUpdateAllowed && mounted) {
        if (await InAppUpdate.performImmediateUpdate() != AppUpdateResult.userDeniedUpdate) return;
        info = await InAppUpdate.checkForUpdate();
      }
      if (info.updateAvailability != UpdateAvailability.updateAvailable || !info.flexibleUpdateAllowed) return;
      final result = await InAppUpdate.startFlexibleUpdate();
      if (result != AppUpdateResult.success || !mounted) return;
      toast(
        context,
        'Update ready',
        action: SnackBarAction(label: 'Restart', onPressed: InAppUpdate.completeFlexibleUpdate),
      );
    } catch (_) {
      // Not installed from Play.
    }
  }

  @override
  void dispose() {
    _links?.cancel();
    _taps?.cancel();
    super.dispose();
  }

  Future<void> _join(String code, {String? from}) async {
    final party = ref.read(partyProvider);
    if (party.room?.id == code && (party.phase == PartyPhase.live || party.phase == PartyPhase.reconnecting)) return;
    if (party.phase != PartyPhase.none) ref.read(partyProvider.notifier).leave();
    await act(context, () => ref.read(partyProvider.notifier).join(code, from: from));
  }

  Future<void> _scan() async {
    final link = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        settings: const RouteSettings(name: 'scan'),
        builder: (_) => const ScanScreen(),
      ),
    );
    if (link != null && mounted) await _join(parsePartyCode(link)!, from: parseInviter(link));
  }

  Future<void> _gather(Crew crew) async {
    if (crew.live case final code?) return _join(code);
    await act(context, () => ref.read(partyProvider.notifier).create(name: crew.name, crewId: crew.id));
  }

  Future<void> _startNewYear(DateTime midnight) async {
    final party = ref.read(partyProvider.notifier);
    await act(context, () async {
      await party.create(name: 'Hello ${midnight.year}');
      await party.startAt(midnight);
    });
    ref.read(analyticsProvider).log('new_year_party');
  }

  Future<void> _start() async {
    final setup = await showPanel<({String name, bool movie, bool open})>(
      id: 'new_party',
      context,
      title: 'Set it up',
      builder: (_) => StartPanel(defaultName: "${ref.read(userProvider).name}'s party"),
    );
    if (setup == null || !mounted) return;
    await act(context, () => ref.read(partyProvider.notifier).create(name: setup.name, isPublic: setup.open, movie: setup.movie));
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(userProvider);
    final last = ref.watch(partyProvider.select((s) => s.last));
    return AnnotatedRegion(
      value: lightOnDark,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                    sliver: SliverList.list(
                      children: [
                        Row(
                          children: [
                            Press(
                              label: 'Edit profile, ${user.name}',
                              onTap: () => showPanel<void>(
                                context,
                                id: 'profile',
                                title: 'You',
                                builder: (context) => ProfileForm(action: 'Save', onDone: () => Navigator.pop(context)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Avatar(user.avatar, size: 48, color: C.blue),
                                  const SizedBox(width: 12),
                                  ConstrainedBox(
                                    constraints: const BoxConstraints(maxWidth: 150),
                                    child: Text(user.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: 700)),
                                  ),
                                  const SizedBox(width: 12),
                                ],
                              ),
                            ),
                            const Spacer(),
                            RoundButton(
                              Icons.queue_music_rounded,
                              label: 'My playlists',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  settings: const RouteSettings(name: 'playlists'),
                                  builder: (_) => const PlaylistsScreen(),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            RoundButton(
                              Icons.tune_rounded,
                              label: 'Settings',
                              onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  settings: const RouteSettings(name: 'settings'),
                                  builder: (_) => const SettingsScreen(),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        Rise(child: Headline('Press play.\nEveryone\nhears it.')),
                        const SizedBox(height: 26),
                        if (newYearAhead(today()) case final midnight?) ...[
                          Rise(
                            order: 1,
                            child: _NewYearTile(year: midnight.year, onTap: () => _startNewYear(midnight)),
                          ),
                          const SizedBox(height: 12),
                        ],
                        Rise(order: 1, child: _StartTile(onTap: _start)),
                        const SizedBox(height: 12),
                        Rise(
                          order: 2,
                          child: _JoinTile(onJoin: _join, onScan: _scan),
                        ),
                        if (last != null) ...[
                          const SizedBox(height: 12),
                          Rise(
                            order: 3,
                            child: _ResumeTile(
                              name: last.name,
                              onTap: () => _join(last.code),
                              onForget: ref.read(partyProvider.notifier).forgetLast,
                            ),
                          ),
                        ],
                        CrewList(onGather: _gather),
                        const SizedBox(height: 36),
                        Semantics(header: true, child: Text('Open parties', style: T.display(24))),
                        const SizedBox(height: 14),
                      ],
                    ),
                  ),
                  _OpenParties(onJoin: _join),
                  SliverToBoxAdapter(child: SizedBox(height: 32 + MediaQuery.paddingOf(context).bottom)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Here for the last days of the year.
class _NewYearTile extends StatelessWidget {
  const _NewYearTile({required this.year, required this.onTap});
  final int year;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: 'Start a party for the first second of $year',
    depth: 0.03,
    child: Container(
      height: 168,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.violet, borderRadius: BorderRadius.circular(32)),
      child: Stack(
        children: [
          const Positioned(right: -46, bottom: -40, child: Character('Spark', width: 216, mood: Mood.dancing)),
          Positioned(
            left: 24,
            top: 22,
            bottom: 20,
            width: 186,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Headline('Hello $year,\ntogether', size: 27, color: C.ink),
                const Spacer(),
                Text('One song for all of you, at 12:00:00.', style: T.body(14, weight: 650, color: C.ink, height: 1.25)),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _StartTile extends StatelessWidget {
  const _StartTile({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: 'Start a party',
    depth: 0.03,
    child: Container(
      height: 168,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(32)),
      child: Stack(
        children: [
          const Positioned(
            right: -76,
            top: -34,
            child: SyncLoop(size: 236, stroke: 30, a: C.ink, b: C.pink),
          ),
          Positioned(
            left: 24,
            bottom: 22,
            child: SizedBox(width: 190, child: Headline('Start\na party', size: 34, color: C.ink)),
          ),
        ],
      ),
    ),
  );
}

/// Six boxes for a code. Joins by itself on the last letter, and takes a pasted invite link too.
class _JoinTile extends StatefulWidget {
  const _JoinTile({required this.onJoin, required this.onScan});
  final Future<void> Function(String) onJoin;
  final VoidCallback onScan;

  @override
  State<_JoinTile> createState() => _JoinTileState();
}

class _JoinTileState extends State<_JoinTile> {
  final _code = TextEditingController();
  final _focus = FocusNode();

  Future<void> _changed(String value) async {
    setState(() {});
    if (value.length < 6) return;
    _focus.unfocus();
    await widget.onJoin(value);
    if (mounted) setState(_code.clear);
  }

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _code.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(24, 20, 16, 20),
    decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(32)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Headline('Join one', size: 29, color: C.ink)),
            RoundButton(Icons.qr_code_scanner_rounded, label: 'Scan a party QR code', onTap: widget.onScan, color: C.ink),
          ],
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: Stack(
            children: [
              Row(
                children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i > 0) SizedBox(width: i == 3 ? 16 : 6),
                    Expanded(
                      child: AnimatedContainer(
                        duration: Motion.fast,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: i < _code.text.length ? C.ink : const Color(0x33150A26),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: _focus.hasFocus && i == _code.text.length ? C.ink : Colors.transparent, width: 2.5),
                        ),
                        child: i < _code.text.length
                            ? PopIn(
                                from: 0.5,
                                child: Text(_code.text[i], textScaler: TextScaler.noScaling, style: T.display(24)),
                              )
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
              // The real field sits invisibly on top, so paste, autofill and screen readers all work.
              Positioned.fill(
                child: Semantics(
                  label: 'Party code, 6 characters',
                  child: TextField(
                    controller: _code,
                    focusNode: _focus,
                    onChanged: _changed,
                    showCursor: false,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.visiblePassword,
                    textCapitalization: TextCapitalization.characters,
                    style: const TextStyle(color: Colors.transparent, fontSize: 24),
                    decoration: const InputDecoration(
                      fillColor: Colors.transparent,
                      border: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                    inputFormatters: [_CodeFormatter()],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text('Type the code or paste the invite link', style: T.body(14, weight: 600, color: C.ink)),
      ],
    ),
  );
}

class _CodeFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue old, TextEditingValue next) {
    var text = next.text;
    if (text.length > 6) text = parsePartyCode(text) ?? text;
    text = text.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');
    if (text.length > 6) text = text.substring(0, 6);
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

class _ResumeTile extends StatelessWidget {
  const _ResumeTile({required this.name, required this.onTap, required this.onForget});
  final String name;
  final VoidCallback onTap, onForget;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(24, 8, 8, 8),
    decoration: BoxDecoration(color: C.plumUp, borderRadius: BorderRadius.circular(32)),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Jump back in', style: T.body(14, color: C.soft)),
              Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: 700)),
            ],
          ),
        ),
        RoundButton(Icons.close_rounded, label: 'Forget this party', onTap: onForget, iconColor: C.soft),
        Pill('Rejoin', compact: true, expand: false, color: C.lime, onTap: onTap),
        const SizedBox(width: 6),
      ],
    ),
  );
}

class _OpenParties extends ConsumerWidget {
  const _OpenParties({required this.onJoin});
  final Future<void> Function(String) onJoin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final parties = ref.watch(openPartiesProvider);
    Widget note(String text) => SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Text(text, style: T.body(16, color: C.soft)),
      ),
    );
    return parties.when(
      skipLoadingOnReload: true,
      loading: () => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              const SyncLoop(size: 26, stroke: 4, mood: LoopMood.busy),
              const SizedBox(width: 12),
              Text('Looking around', style: T.body(16, color: C.soft)),
            ],
          ),
        ),
      ),
      error: (_, _) => SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            children: [
              Expanded(
                child: Text("Can't load open parties.", style: T.body(16, color: C.soft)),
              ),
              Pill(
                'Try again',
                compact: true,
                expand: false,
                color: C.plumUp,
                textColor: C.text,
                onTap: () => ref.invalidate(openPartiesProvider),
              ),
            ],
          ),
        ),
      ),
      data: (list) => list.isEmpty
          ? note('Nothing public right now. Start one and set it to open.')
          : SliverList.builder(
              itemCount: list.length,
              itemBuilder: (_, i) => _PartyRow(party: list[i], onTap: () => onJoin(list[i].id)),
            ),
    );
  }
}

class _PartyRow extends StatelessWidget {
  const _PartyRow({required this.party, required this.onTap});
  final OpenParty party;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    depth: 0.02,
    label: 'Join ${party.name}, ${party.people} people, ${party.nowPlaying}',
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: C.paints[party.themeIndex], borderRadius: BorderRadius.circular(18)),
            child: SyncLoop(
              size: 32,
              stroke: 5,
              a: C.ink,
              b: C.ink,
              closed: C.ink,
              mood: party.isPlaying ? LoopMood.idle : LoopMood.synced,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(party.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(17, weight: 700)),
                Text(
                  party.nowPlaying,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(14, color: C.soft),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          AvatarStack(party.avatars, total: party.people),
        ],
      ),
    ),
  );
}

class StartPanel extends StatefulWidget {
  const StartPanel({super.key, required this.defaultName});
  final String defaultName;

  @override
  State<StartPanel> createState() => _StartPanelState();
}

class _StartPanelState extends State<StartPanel> {
  late final _name = TextEditingController(text: widget.defaultName);
  bool _movie = false, _open = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          inputFormatters: [LengthLimitingTextInputFormatter(32)],
          style: T.body(18, weight: 700),
          decoration: const InputDecoration(hintText: 'Party name'),
        ),
        const SizedBox(height: 20),
        Choice(
          options: const ['Listen', 'Watch'],
          hints: const ['Songs, queue and lyrics up front', 'Bigger video, chat on the side'],
          index: _movie ? 1 : 0,
          onChanged: (i) => setState(() => _movie = i == 1),
        ),
        const SizedBox(height: 16),
        Choice(
          options: const ['Invite only', 'Open'],
          hints: const ['Only people with the link or code', 'Anyone can find it on the home screen'],
          index: _open ? 1 : 0,
          onChanged: (i) => setState(() => _open = i == 1),
        ),
        const SizedBox(height: 26),
        Pill(
          "Let's go",
          onTap: () => Navigator.pop(context, (
            name: _name.text.trim().isEmpty ? widget.defaultName : _name.text.trim(),
            movie: _movie,
            open: _open,
          )),
        ),
      ],
    ),
  );
}

/// Two options, one sliding thumb, and a line that says what the choice means.
class Choice extends StatelessWidget {
  const Choice({super.key, required this.options, required this.index, required this.onChanged, this.hints});
  final List<String> options;
  final List<String>? hints;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        height: 54,
        padding: const EdgeInsets.all(5),
        decoration: const ShapeDecoration(shape: StadiumBorder(), color: C.ink),
        child: Stack(
          children: [
            AnimatedAlign(
              duration: Motion.medium,
              curve: Motion.enter,
              alignment: Alignment(options.length == 1 ? 0 : index * 2 / (options.length - 1) - 1, 0),
              child: FractionallySizedBox(
                widthFactor: 1 / options.length,
                heightFactor: 1,
                child: const DecoratedBox(
                  decoration: ShapeDecoration(shape: StadiumBorder(), color: C.text),
                ),
              ),
            ),
            Row(
              children: [
                for (final (i, o) in options.indexed)
                  Expanded(
                    child: Semantics(
                      button: true,
                      selected: i == index,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onChanged(i);
                        },
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: Motion.fast,
                            style: T.body(16, weight: 700, color: i == index ? C.ink : C.soft),
                            child: Text(o),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      if (hints != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Text(hints![index], style: T.body(14, color: C.soft)),
        ),
    ],
  );
}
