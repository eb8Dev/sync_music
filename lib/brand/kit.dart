import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart' hide Thumb;
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/loop.dart';
import 'package:sync_music/core/socket_api.dart';

/// Anything tappable. Sinks under the finger and springs back.
class Press extends StatefulWidget {
  const Press({
    super.key,
    required this.child,
    required this.onTap,
    this.onLongPress,
    this.label,
    this.tip,
    this.selected,
    this.depth = 0.05,
  });
  final Widget child;
  final VoidCallback? onTap, onLongPress;

  /// Spoken by screen readers. Leave out when the child's own text says it all.
  final String? label;

  /// Says what the button does, after a long press or under a mouse.
  final String? tip;
  final bool? selected;
  final double depth;

  @override
  State<Press> createState() => _PressState();
}

class _PressState extends State<Press> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this, value: 0);
  bool _focused = false;

  void _to(double target) {
    if (Motion.reduced(context)) return;
    _c.animateWith(SpringSimulation(Motion.spring, _c.value, target, _c.velocity));
  }

  void _tap() {
    HapticFeedback.lightImpact();
    widget.onTap!();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.onTap != null;
    final button = Semantics(
      button: true,
      enabled: on,
      selected: widget.selected,
      label: widget.label,
      excludeSemantics: widget.label != null,
      onTap: on ? _tap : null,
      child: FocusableActionDetector(
        enabled: on,
        mouseCursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) => _tap())},
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapDown: on ? (_) => _to(1) : null,
          onTapUp: on ? (_) => _to(0) : null,
          onTapCancel: on ? () => _to(0) : null,
          onTap: on ? _tap : null,
          onLongPress: widget.onLongPress,
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, child) => Transform.scale(scale: 1 - widget.depth * _c.value, child: child),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: ShapeDecoration(
                shape: StadiumBorder(side: _focused ? const BorderSide(color: C.text, width: 2) : BorderSide.none),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
    return widget.tip == null ? button : Tooltip(message: widget.tip, excludeFromSemantics: true, child: button);
  }
}

/// The main button. Shaped like a note head.
class Pill extends StatelessWidget {
  const Pill(
    this.text, {
    super.key,
    required this.onTap,
    this.color = C.gold,
    this.textColor = C.ink,
    this.icon,
    this.busy = false,
    this.compact = false,
    this.expand = true,
  });
  final String text;
  final VoidCallback? onTap;
  final Color color, textColor;
  final IconData? icon;
  final bool busy, compact, expand;

  @override
  Widget build(BuildContext context) => Press(
    onTap: busy ? null : onTap,
    label: text,
    child: AnimatedOpacity(
      duration: Motion.fast,
      opacity: onTap == null && !busy ? 0.4 : 1,
      child: Container(
        constraints: BoxConstraints(minHeight: compact ? 44 : 58),
        padding: EdgeInsets.symmetric(horizontal: compact ? 18 : 26, vertical: compact ? 8 : 12),
        decoration: ShapeDecoration(shape: const StadiumBorder(), color: color),
        child: Row(
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (busy)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: SyncLoop(size: 22, stroke: 3.5, mood: LoopMood.busy, a: textColor, b: textColor),
              )
            else if (icon != null)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Icon(icon, size: compact ? 18 : 22, color: textColor),
              ),
            Flexible(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: T.body(compact ? 15 : 17, weight: 700, color: textColor, height: 1.15),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class RoundButton extends StatelessWidget {
  const RoundButton(
    this.icon, {
    super.key,
    required this.label,
    required this.onTap,
    this.color = C.plumUp,
    this.iconColor = C.text,
    this.size = 48,
    this.badge = false,
  });
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color, iconColor;
  final double size;
  final bool badge;

  @override
  Widget build(BuildContext context) => Press(
    onTap: onTap,
    label: label,
    depth: 0.1,
    child: Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: AnimatedOpacity(
        duration: Motion.fast,
        opacity: onTap == null ? 0.35 : 1,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          child: Icon(icon, color: iconColor, size: size * 0.48),
        ),
      ),
    ),
  );
}

/// Someone's character, standing a little taller than its circle.
class Avatar extends StatelessWidget {
  const Avatar(
    this.emoji, {
    super.key,
    this.size = 44,
    this.color = C.plumUp,
    this.ring,
    this.mood = Mood.idle,
    this.hype = 0,
    this.still = false,
  });
  final String emoji;
  final double size;
  final Color color;
  final Color? ring;
  final Mood mood;
  final int hype;
  final bool still;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: color,
      border: ring == null ? null : Border.all(color: ring!, width: size * 0.06, strokeAlign: BorderSide.strokeAlignOutside),
    ),
    child: OverflowBox(
      maxWidth: size * 2,
      maxHeight: size * 2,
      child: Transform.translate(
        offset: Offset(0, -size * 0.12),
        child: Character(Cast.nameFor(emoji), width: size * 1.62, mood: mood, hype: hype, still: still),
      ),
    ),
  );
}

/// A few overlapping avatars and how many more.
class AvatarStack extends StatelessWidget {
  const AvatarStack(this.emojis, {super.key, this.total, this.size = 32, this.edge = C.ink, this.fill = C.plumUp, this.mood});
  final List<String> emojis;
  final int? total;
  final double size;
  final Color edge, fill;

  /// Leave out to keep them still.
  final Mood? mood;

  @override
  Widget build(BuildContext context) {
    final shown = emojis.take(3).toList();
    final more = (total ?? emojis.length) - shown.length;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, e) in shown.indexed)
          Align(
            widthFactor: i == shown.length - 1 ? 1 : 0.68,
            child: Avatar(e, size: size, color: fill, ring: edge, mood: mood ?? Mood.idle, still: mood == null),
          ),
        if (more > 0) ...[const SizedBox(width: 8), Text('+$more', style: T.body(14, weight: 700, color: edge == C.ink ? C.text : C.ink))],
      ],
    );
  }
}

/// Who added a song. The server sends "🥭 Dev"; we show Dev's character next to the name.
class From extends StatelessWidget {
  const From(this.who, {super.key, this.before = '', this.after = '', required this.style});
  final String who, before, after;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final cut = who.indexOf(' ');
    final emoji = cut > 0 && !RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(who.substring(0, cut)) ? who.substring(0, cut) : null;
    return Text.rich(
      TextSpan(
        text: before,
        children: [
          if (emoji != null)
            WidgetSpan(
              alignment: PlaceholderAlignment.middle,
              child: SizedBox(
                width: style.fontSize! * 1.75,
                height: style.fontSize! * 1.3,
                child: OverflowBox(
                  maxWidth: double.infinity,
                  maxHeight: double.infinity,
                  child: Transform.translate(
                    offset: Offset(-style.fontSize! * 0.15, -style.fontSize! * 0.2),
                    child: Character(Cast.nameFor(emoji), width: style.fontSize! * 2.5, still: true),
                  ),
                ),
              ),
            ),
          TextSpan(text: '${emoji == null ? who : who.substring(cut + 1)}$after'),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

class Thumb extends StatelessWidget {
  const Thumb(this.url, {super.key, this.width = 72});
  final String url;
  final double width;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(width * 0.12),
    child: SizedBox(
      width: width,
      height: width * 9 / 16,
      child: url.isEmpty
          ? const ColoredBox(color: C.plumUp)
          : CachedNetworkImage(
              imageUrl: url,
              fit: BoxFit.cover,
              memCacheWidth: (width * 3).round(),
              fadeInDuration: Motion.fast,
              placeholder: (_, _) => const ColoredBox(color: C.plumUp),
              errorWidget: (_, _, _) => const ColoredBox(
                color: C.plumUp,
                child: Icon(Icons.music_note_rounded, color: C.soft, size: 18),
              ),
            ),
    ),
  );
}

/// Arrives once with a short rise. Give neighbours increasing [order]s to stagger them.
class Rise extends StatefulWidget {
  const Rise({super.key, required this.child, this.order = 0, this.from = 26});
  final Widget child;
  final int order;
  final double from;

  @override
  State<Rise> createState() => _RiseState();
}

class _RiseState extends State<Rise> with SingleTickerProviderStateMixin {
  late final _delay = 60 * widget.order;
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 560 + _delay),
  );
  late final _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_delay / (560 + _delay), 1, curve: Motion.enter),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.isDismissed) Motion.reduced(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _t.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: _t,
    child: AnimatedBuilder(
      animation: _t,
      builder: (_, child) => Transform.translate(offset: Offset(0, widget.from * (1 - _t.value)), child: child),
      child: widget.child,
    ),
  );
}

/// Something that pops in with a bounce: a new face in the lobby, a countdown number.
class PopIn extends StatefulWidget {
  const PopIn({super.key, required this.child, this.from = 0});
  final Widget child;
  final double from;

  @override
  State<PopIn> createState() => _PopInState();
}

class _PopInState extends State<PopIn> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this, value: widget.from);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.value != widget.from) return;
    if (Motion.reduced(context)) {
      _c.value = 1;
    } else {
      _c.animateWith(SpringSimulation(const SpringDescription(mass: 1, stiffness: 300, damping: 15), widget.from, 1, 0));
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ScaleTransition(scale: _c, child: widget.child);
}

/// Paint floods the screen from where you tapped.
class FloodRoute<X> extends PageRouteBuilder<X> {
  FloodRoute({required WidgetBuilder builder, this.origin, String? id})
    : super(
        settings: RouteSettings(name: id),
        transitionDuration: Motion.slow,
        reverseTransitionDuration: Motion.medium,
        pageBuilder: (context, _, _) => builder(context),
      );
  final Offset? origin;

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    if (Motion.reduced(context)) return FadeTransition(opacity: animation, child: child);
    final t = CurvedAnimation(parent: animation, curve: Curves.easeInOutCubicEmphasized, reverseCurve: Curves.easeInCubic);
    return ClipPath(clipper: _FloodClip(t, origin), child: child);
  }
}

class _FloodClip extends CustomClipper<Path> {
  _FloodClip(this.t, this.origin) : super(reclip: t);
  final Animation<double> t;
  final Offset? origin;

  @override
  Path getClip(Size size) {
    if (t.value >= 1) return Path()..addRect(Offset.zero & size);
    final from = origin ?? size.center(Offset.zero);
    final far = [
      size.topLeft(Offset.zero),
      size.topRight(Offset.zero),
      size.bottomLeft(Offset.zero),
      size.bottomRight(Offset.zero),
    ].map((c) => (c - from).distance).reduce((a, b) => a > b ? a : b);
    return Path()..addOval(Rect.fromCircle(center: from, radius: far * t.value));
  }

  @override
  bool shouldReclip(_FloodClip old) => old.origin != origin;
}

/// [id] names it in our statistics. Leave it out and it isn't counted.
Future<X?> showPanel<X>(BuildContext context, {required WidgetBuilder builder, String? title, bool tall = false, String? id}) =>
    showModalBottomSheet<X>(
      context: context,
      routeSettings: id == null ? null : RouteSettings(name: id),
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: C.plum,
      barrierColor: const Color(0xB3150A26),
      constraints: const BoxConstraints(maxWidth: 640),
      sheetAnimationStyle: const AnimationStyle(duration: Motion.medium, reverseDuration: Motion.fast, curve: Motion.enter),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: tall ? MediaQuery.sizeOf(context).height * 0.86 : null,
            child: Column(
              mainAxisSize: tall ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 14),
                    child: Semantics(header: true, child: Text(title, style: T.display(26))),
                  ),
                tall ? Expanded(child: builder(context)) : Flexible(child: builder(context)),
              ],
            ),
          ),
        ),
      ),
    );

void toast(BuildContext context, String message, {SnackBarAction? action}) {
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message), action: action, duration: const Duration(seconds: 3)));
}

/// Runs a party command and shows the server's reason if it says no.
Future<bool> act(BuildContext context, Future<void> Function() command) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await command();
    return true;
  } on CommandException catch (e) {
    HapticFeedback.heavyImpact();
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(e.message)));
    return false;
  }
}

/// A yes/no question. Returns true for yes.
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String yes,
  String no = 'Never mind',
  Color color = C.pink,
}) async =>
    await showPanel<bool>(
      context,
      title: title,
      builder: (context) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(body, style: T.body(16, color: C.soft)),
            const SizedBox(height: 24),
            Pill(yes, color: color, onTap: () => Navigator.pop(context, true)),
            const SizedBox(height: 10),
            Pill(no, color: C.plumUp, textColor: C.text, onTap: () => Navigator.pop(context, false)),
          ],
        ),
      ),
    ) ??
    false;

/// A big line break-perfect headline that shrinks on narrow phones instead of wrapping.
class Headline extends StatelessWidget {
  const Headline(this.text, {super.key, this.size = 48, this.color = C.text});
  final String text;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Text(text, softWrap: false, style: T.display(size, width: 122, color: color)),
  );
}

/// Where the last touch landed, so a flood can start there.
Offset? lastTap;
