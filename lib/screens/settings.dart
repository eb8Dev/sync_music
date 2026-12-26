import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/core/socket_api.dart';
import 'package:sync_music/screens/page_frame.dart';
import 'package:sync_music/screens/welcome.dart';
import 'package:sync_music/services/support_service.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';
import 'package:url_launcher/url_launcher.dart';

final appInfoProvider = FutureProvider<PackageInfo>((ref) => PackageInfo.fromPlatform());

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static Future<void> _open(BuildContext context, String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!ok && context.mounted) toast(context, "Couldn't open the link");
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final info = ref.watch(appInfoProvider).value;
    Widget row(IconData icon, String text, VoidCallback onTap) => InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 17),
        child: Row(
          children: [
            Icon(icon, color: C.soft),
            const SizedBox(width: 18),
            Expanded(child: Text(text, style: T.body(18, weight: 650))),
          ],
        ),
      ),
    );
    return PageFrame(
      title: 'Settings',
      children: [
        row(
          Icons.face_rounded,
          'Your name and face',
          () => showPanel<void>(
            context,
            title: 'You',
            builder: (context) => ProfileForm(action: 'Save', onDone: () => Navigator.pop(context)),
          ),
        ),
        row(
          Icons.chat_bubble_outline_rounded,
          'Get help or send an idea',
          () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              settings: const RouteSettings(name: 'support'),
              builder: (_) => const SupportScreen(),
            ),
          ),
        ),
        if (SupportService.hasListing) row(Icons.star_outline_rounded, 'Rate us', SupportService().openStoreListing),
        const SizedBox(height: 18),
        row(Icons.description_outlined, 'Terms', () => _open(context, 'https://sync-music-web.vercel.app/terms')),
        row(Icons.lock_outline_rounded, 'Privacy', () => _open(context, 'https://sync-music-web.vercel.app/privacy')),
        row(Icons.play_circle_outline_rounded, 'YouTube terms', () => _open(context, 'https://www.youtube.com/t/terms')),
        row(Icons.code_rounded, 'Open-source licences', () => showLicensePage(context: context, applicationName: 'Sync Music')),
        const SizedBox(height: 24),
        if (info != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text('Version ${info.version} (${info.buildNumber})', style: T.body(14, color: C.soft)),
          ),
      ],
    );
  }
}

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key});

  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  static const _topics = ['Something broke', 'I have an idea', 'Something else'];
  final _message = TextEditingController();
  int _topic = 0;
  bool _busy = false;

  Future<void> _send() async {
    setState(() => _busy = true);
    final text = _message.text.trim();
    final user = ref.read(userProvider);
    final info = ref.read(appInfoProvider).value;
    final sent = await act(context, () async {
      final SocketApi socket = ref.read(socketProvider);
      await socket.ready();
      await socket.send('SUBMIT_TICKET', {
        'userId': user.id,
        'username': user.name,
        'category': _topics[_topic],
        'subject': text.split('\n').first.characters.take(80).toString(),
        'message': text,
        'appVersion': info == null ? 'unknown' : '${info.version}+${info.buildNumber}',
        'platform': defaultTargetPlatform.name,
      });
    });
    if (!mounted) return;
    setState(() => _busy = false);
    if (sent) {
      Navigator.pop(context);
      toast(context, 'Got it. Thanks for telling us.');
    }
  }

  @override
  void dispose() {
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    title: "What's up?",
    footer: Pill('Send', busy: _busy, onTap: _message.text.trim().isEmpty ? null : _send),
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, t) in _topics.indexed)
                  Press(
                    selected: _topic == i,
                    label: t,
                    onTap: () => setState(() => _topic = i),
                    child: AnimatedContainer(
                      duration: Motion.fast,
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                      decoration: ShapeDecoration(shape: const StadiumBorder(), color: _topic == i ? C.text : C.plumUp),
                      child: Text(t, style: T.body(15, weight: 700, color: _topic == i ? C.ink : C.text)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _message,
              onChanged: (_) => setState(() {}),
              minLines: 6,
              maxLines: 12,
              textCapitalization: TextCapitalization.sentences,
              inputFormatters: [LengthLimitingTextInputFormatter(4000)],
              style: T.body(17),
              decoration: const InputDecoration(hintText: 'Tell us what happened'),
            ),
          ],
        ),
      ),
    ],
  );
}
