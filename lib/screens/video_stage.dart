import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/core/room.dart';
import 'package:sync_music/core/sync_engine.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/player.dart';

/// Swapped out in tests, where there is no web view.
final videoStageProvider = Provider<Widget Function()>(
  (ref) =>
      () => const VideoStage(),
);

/// One YouTube player for the whole party. It stays loaded between songs and follows the server's
/// clock. YouTube's own touch controls stay reachable, so people can skip ads.
class VideoStage extends ConsumerStatefulWidget {
  const VideoStage({super.key});

  @override
  ConsumerState<VideoStage> createState() => _VideoStageState();
}

class _VideoStageState extends ConsumerState<VideoStage> {
  static const _unplayable = {2, 5, 100, 101, 150};

  InAppWebViewController? _web;
  final _engine = SyncEngine();
  late final PlayerNotifier _status;
  late final AppLifecycleListener _lifecycle;
  bool _ready = false;
  String? _loadedTrack, _endedTrack;

  /// The player's own state: 1 playing, 2 paused, 3 buffering, 0 ended.
  int _playerState = -1;
  bool _away = false;

  @override
  void initState() {
    super.initState();
    _status = ref.read(playerProvider.notifier);
    _status.resume = _resumeHere;
    _lifecycle = AppLifecycleListener(
      onHide: () {
        // YouTube doesn't allow playing where nobody can see the player.
        _away = true;
        _js('player.pauseVideo()');
      },
      onShow: () {
        _away = false;
        // The web view needs a moment before it takes commands again.
        Future<void>.delayed(const Duration(milliseconds: 400), () {
          if (!mounted || _away) return;
          _engine.reset();
          _apply();
        });
      },
    );
  }

  @override
  void dispose() {
    _status.resume = null;
    _lifecycle.dispose();
    super.dispose();
  }

  Room? get _room => ref.read(partyProvider).room;
  int get _serverNow => ref.read(clockProvider).now;
  void _js(String code) => _web?.evaluateJavascript(source: code);

  void _resumeHere() {
    _engine.reset();
    _set(ref.read(playerProvider).copyWith(pausedHere: false));
    final room = _room;
    if (room == null || !room.playback.isPlaying) return;
    _seekTo(room.playback.positionAt(_serverNow).inMilliseconds + _engine.leadMs);
    _js('player.playVideo()');
  }

  void _seekTo(int ms) => _js('player.seekTo(${ms / 1000}, true)');

  void _set(PlayerStatus next) {
    if (mounted) _status.set(next);
  }

  /// Makes the player match the room.
  void _apply() {
    if (!_ready || !mounted || _away) return;
    final room = _room;
    final track = room?.current;
    if (room == null || track == null) {
      if (_loadedTrack != null) _js('player.stopVideo()');
      _loadedTrack = null;
      _set(const PlayerStatus());
      return;
    }
    final at = room.playback.positionAt(_serverNow).inMilliseconds / 1000;
    if (_loadedTrack != track.id) {
      _loadedTrack = track.id;
      _engine.reset();
      _set(PlayerStatus(duration: track.durationMs == null ? null : Duration(milliseconds: track.durationMs!)));
      final args = jsonEncode({'videoId': track.videoId, 'startSeconds': at});
      _js('player.${room.playback.isPlaying ? 'loadVideoById' : 'cueVideoById'}($args)');
    } else if (room.playback.isPlaying) {
      if (_playerState != 1 && _playerState != 3) {
        _engine.reset();
        _seekTo((at * 1000).round() + _engine.leadMs);
        _js('player.playVideo()');
      }
    } else {
      _js('player.pauseVideo()');
      _seekTo((at * 1000).round());
    }
  }

  void _onState(int state) {
    _playerState = state;
    final room = _room;
    if (room == null) return;
    switch (state) {
      case 0:
        _ended(failed: false);
      case 1:
        if (!room.playback.isPlaying) {
          _js('player.pauseVideo()');
        } else {
          _set(ref.read(playerProvider).copyWith(pausedHere: false, failed: false));
        }
      case 2:
        if (!room.playback.isPlaying || _away) return;
        // YouTube pauses for a blink around seeks and at the end, so wait before believing it.
        Future<void>.delayed(const Duration(milliseconds: 900), () {
          if (mounted && _playerState == 2 && !_away && (_room?.playback.isPlaying ?? false)) {
            _set(ref.read(playerProvider).copyWith(pausedHere: true, inSync: false));
          }
        });
    }
  }

  void _ended({required bool failed}) {
    final track = _loadedTrack;
    if (track == null || track == _endedTrack || track != _room?.current?.id) return;
    _endedTrack = track;
    ref.read(partyProvider.notifier).trackEnded(track, failed: failed);
    // If nobody acted on it, for example while offline, allow another try.
    Future<void>.delayed(const Duration(seconds: 6), () {
      if (!mounted || _room?.current?.id != track) return;
      _endedTrack = null;
      if (_playerState == 0) _ended(failed: failed);
    });
  }

  void _onTime(double seconds, double duration) {
    final room = _room;
    if (room == null || _playerState != 1 || !room.playback.isPlaying) return;
    final now = _serverNow;
    final target = room.playback.positionAt(now).inMilliseconds;
    var status = ref.read(playerProvider);
    if (duration > 0) status = status.copyWith(duration: Duration(milliseconds: (duration * 1000).round()));
    if (duration <= 0 || target < duration * 1000 - 1500) {
      final seek = _engine.check(targetMs: target, actualMs: (seconds * 1000).round(), now: now);
      if (seek != null) _seekTo(seek);
      status = status.copyWith(driftMs: _engine.driftMs, inSync: _engine.inSync);
    }
    _set(status);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(partyProvider.select((s) => (s.room?.current?.id, s.room?.playback)), (_, _) => _apply());
    return ColoredBox(
      color: Colors.black,
      child: InAppWebView(
        initialData: InAppWebViewInitialData(data: _page, baseUrl: WebUri('https://www.youtube-nocookie.com')),
        gestureRecognizers: const <Factory<OneSequenceGestureRecognizer>>{},
        initialSettings: InAppWebViewSettings(
          mediaPlaybackRequiresUserGesture: false,
          allowsInlineMediaPlayback: true,
          transparentBackground: true,
          supportZoom: false,
          disableContextMenu: true,
          useShouldOverrideUrlLoading: true,
        ),
        // Links out of the player open YouTube properly instead of replacing it.
        shouldOverrideUrlLoading: (_, action) async =>
            action.isForMainFrame && '${action.request.url}'.startsWith('http') && !'${action.request.url}'.contains('youtube-nocookie.com')
            ? NavigationActionPolicy.CANCEL
            : NavigationActionPolicy.ALLOW,
        onWebViewCreated: (web) {
          _web = web;
          web
            ..addJavaScriptHandler(
              handlerName: 'ready',
              callback: (_) {
                _ready = true;
                _loadedTrack = null;
                _apply();
              },
            )
            ..addJavaScriptHandler(handlerName: 'state', callback: (a) => _onState((a.first as num).toInt()))
            ..addJavaScriptHandler(handlerName: 'time', callback: (a) => _onTime((a[0] as num).toDouble(), (a[1] as num).toDouble()))
            ..addJavaScriptHandler(
              handlerName: 'error',
              callback: (a) {
                debugPrint('YouTube error ${a.first}');
                _set(ref.read(playerProvider).copyWith(failed: true, inSync: false));
                ref.read(analyticsProvider).log('video_error', {'code': '${a.first}'});
                // Error 153 and friends are about this phone, not the video, so they never skip.
                if (_unplayable.contains((a.first as num).toInt())) _ended(failed: true);
              },
            );
        },
      ),
    );
  }

  static final _page = '''
<!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="referrer" content="strict-origin-when-cross-origin">
<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}iframe,#p{width:100%;height:100%;border:0}</style></head>
<body><div id="p"></div><script>
var player;
function send(){window.flutter_inappwebview.callHandler.apply(null,arguments)}
function onYouTubeIframeAPIReady(){player=new YT.Player('p',{width:'100%',height:'100%',
host:'https://www.youtube-nocookie.com',
playerVars:{controls:0,playsinline:1,rel:0,fs:0,disablekb:1,iv_load_policy:3},
events:{onReady:function(){send('ready')},onStateChange:function(e){send('state',e.data)},onError:function(e){send('error',e.data)}}});
setInterval(function(){if(player.getCurrentTime&&player.getPlayerState()===1)send('time',player.getCurrentTime(),player.getDuration()||0)},500)}
</script><script src="https://www.youtube.com/iframe_api"></script></body></html>
''';
}

/// Shown where the player goes when there's nothing to play.
class EmptyStage extends StatelessWidget {
  const EmptyStage({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: C.ink,
    child: Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Character.duo(width: 190, mood: Mood.waiting),
              Text(text, style: T.display(26)),
            ],
          ),
        ),
      ),
    ),
  );
}
