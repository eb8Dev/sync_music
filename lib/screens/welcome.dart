import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/core/season.dart';
import 'package:sync_music/screens/crews.dart';
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

/// First launch: pick a face, type a name, done. No slides, no sign-up.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion(
    value: darkOnPaint,
    child: Scaffold(
      backgroundColor: C.pink,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ProfileForm(
              onPaint: true,
              header: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Rise(child: Headline("Who's\nlistening?", size: 56, color: C.ink)),
                  const SizedBox(height: 14),
                  Rise(
                    order: 1,
                    child: Text(
                      'This is how friends spot you in a party. No account needed.',
                      style: T.body(17, weight: 600, color: C.ink),
                    ),
                  ),
                ],
              ),
              action: "That's me",
            ),
          ),
        ),
      ),
    ),
  );
}

/// The face and name picker, used on first launch and in the profile panel.
class ProfileForm extends ConsumerStatefulWidget {
  const ProfileForm({super.key, required this.action, this.header, this.onPaint = false, this.onDone});
  final String action;
  final Widget? header;
  final bool onPaint;
  final VoidCallback? onDone;

  @override
  ConsumerState<ProfileForm> createState() => _ProfileFormState();
}

class _ProfileFormState extends ConsumerState<ProfileForm> {
  late final _name = TextEditingController(text: ref.read(userProvider).name);
  late final faces = [
    for (final f in Cast.faces)
      if (Cast.earned[f] case (by: 'newYear', :final count) when !canStillEarnNewYear(count, today()) && !ref.read(meProvider).has(f))
        ...const <String>[]
      else
        f,
  ];
  late String _face = Cast.faceFor(ref.read(userProvider).avatar);
  int _kick = 0;

  /// A locked face they tapped.
  String? _hint;

  bool get _ok => _name.text.trim().isNotEmpty;

  void _save() {
    if (!_ok) return;
    FocusScope.of(context).unfocus();
    ref.read(analyticsProvider).log(ref.read(userProvider).isNew ? 'profile_made' : 'profile_changed', {'face': Cast.nameFor(_face)});
    ref.read(userProvider.notifier).save(name: _name.text.trim(), avatar: _face);
    widget.onDone?.call();
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ink = widget.onPaint ? C.ink : C.text;
    final me = ref.watch(meProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: widget.onPaint ? MainAxisSize.max : MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.header != null) ...[widget.header!, const SizedBox(height: 28)],
                Center(
                  child: SyncLoop(
                    size: 176,
                    stroke: 14,
                    kick: _kick,
                    mood: _ok ? LoopMood.synced : LoopMood.idle,
                    a: widget.onPaint ? C.ink : C.pink,
                    b: widget.onPaint ? C.text : C.blue,
                    closed: widget.onPaint ? C.ink : C.lime,
                    child: PopIn(
                      key: ValueKey(_face),
                      from: 0.6,
                      child: SizedBox.square(
                        dimension: 110,
                        child: OverflowBox(
                          maxWidth: 190,
                          maxHeight: 190,
                          child: Transform.translate(
                            offset: const Offset(0, -12),
                            child: Character(Cast.nameFor(_face), width: 172, mood: _ok ? Mood.dancing : Mood.idle, hype: _kick),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 122, // a slice of the next face shows, so people scroll
                  child: GridView.builder(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: faces.length,
                    itemBuilder: (_, i) {
                      final on = faces[i] == _face;
                      if (!me.has(faces[i])) {
                        return Press(
                          label: '${Cast.nameFor(faces[i])}, locked. ${howToEarn(faces[i])}',
                          depth: 0.14,
                          onTap: () => setState(() => _hint = faces[i]),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              // Its shape, but not its colours.
                              ColorFiltered(
                                colorFilter: ColorFilter.mode(ink.withValues(alpha: 0.4), BlendMode.srcIn),
                                child: Avatar(faces[i], size: 57, color: Colors.transparent, still: true),
                              ),
                              Positioned(right: 0, bottom: 0, child: Icon(Icons.lock_rounded, size: 20, color: ink)),
                            ],
                          ),
                        );
                      }
                      return Press(
                        label: Cast.nameFor(faces[i]),
                        selected: on,
                        depth: 0.14,
                        onTap: () => setState(() {
                          _face = faces[i];
                          _hint = null;
                          _kick++;
                        }),
                        child: Avatar(
                          faces[i],
                          size: 57,
                          color: on ? (widget.onPaint ? C.ink : C.gold) : ink.withValues(alpha: 0.12),
                          hype: on ? _kick : 0,
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Text(
                    _hint != null
                        ? 'To get ${Cast.nameFor(_hint!)}: ${howToEarn(_hint!).toLowerCase()}'
                        : [
                            if (me.weeks > 1) '${me.weeks} weeks in a row',
                            if (me.friends > 0) me.friends == 1 ? '1 friend brought' : '${me.friends} friends brought',
                          ].join(', '),
                    textAlign: TextAlign.center,
                    style: T.body(14, weight: 650, color: ink),
                  ),
                ),
                TextField(
                  controller: _name,
                  onChanged: (_) => setState(() {}),
                  onSubmitted: (_) => _save(),
                  textInputAction: TextInputAction.done,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.nickname],
                  inputFormatters: [LengthLimitingTextInputFormatter(20)],
                  textAlign: TextAlign.center,
                  style: T.body(20, weight: 700),
                  decoration: InputDecoration(hintText: 'Your name', fillColor: widget.onPaint ? C.ink : C.plumUp),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
          child: Pill(
            widget.action,
            onTap: _ok ? _save : null,
            color: widget.onPaint ? C.ink : C.gold,
            textColor: widget.onPaint ? C.text : C.ink,
          ),
        ),
      ],
    );
  }
}
