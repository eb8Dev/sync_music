import 'dart:async';
import 'dart:convert';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_music/core/socket_api.dart';

/// Counts what people do, for Firebase and for our own server. Never put names, song titles, search
/// words or messages in here: the privacy policy promises that.
///
/// The server sees everything that happens in a party by itself. This is for what only the phone
/// knows. Events wait on the phone until the server has them, so being offline loses nothing.
class Analytics {
  Analytics({required SharedPreferences prefs, required SocketApi socket, required String userId, String app = ''})
    : _prefs = prefs,
      _socket = socket,
      _userId = userId,
      _app = app {
    _socket.on('connect', (_) => flush());
  }

  static const _key = 'events', _most = 1000, _batch = 50;
  final SharedPreferences _prefs;
  final SocketApi _socket;
  final String _userId, _app;
  late final List<String> _waiting = [...?_prefs.getStringList(_key)];
  Timer? _soon;
  bool _sending = false;

  void log(String name, [Map<String, Object>? parameters]) {
    if (Firebase.apps.isNotEmpty) {
      // Firebase only takes text and numbers.
      final plain = parameters?.map((k, v) => MapEntry(k, v is bool ? '$v' : v));
      FirebaseAnalytics.instance.logEvent(name: name, parameters: plain).catchError((_) {});
    }
    _waiting.add(jsonEncode({'name': name, 'at': DateTime.now().millisecondsSinceEpoch, 'props': ?parameters}));
    if (_waiting.length > _most) _waiting.removeAt(0);
    _save();
    _soon ??= Timer(const Duration(seconds: 3), flush);
  }

  void _save() => unawaited(_prefs.setStringList(_key, _waiting));

  Future<void> flush() async {
    _soon?.cancel();
    _soon = null;
    if (_sending) return;
    _sending = true;
    try {
      while (_waiting.isNotEmpty && _socket.isConnected) {
        final part = _waiting.take(_batch).toList();
        final now = DateTime.now().millisecondsSinceEpoch;
        try {
          await _socket.send('TRACK', {
            'userId': _userId,
            'app': _app,
            'events': [
              for (final e in part.map((s) => jsonDecode(s) as Map))
                {'name': e['name'], 'ago': (now - (e['at'] as int)).clamp(0, 5000000000), 'props': ?e['props']},
            ],
          });
        } on CommandException catch (e) {
          if (e.code != 'BAD_INPUT') break; // offline or busy: they stay for next time
        }
        _waiting.removeWhere(part.contains);
        _save();
      }
    } finally {
      _sending = false;
    }
  }
}

/// Which screens and panels people open, and for how long.
class ScreenWatcher extends NavigatorObserver {
  ScreenWatcher(this._log);
  final void Function(String name, [Map<String, Object>? parameters]) _log;
  final _since = <Route<dynamic>, DateTime>{};

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name case final name? when name != '/') {
      _since[route] = DateTime.now();
      _log('screen_opened', {'screen': name});
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) => _gone(route);

  void _gone(Route<dynamic> route) {
    final since = _since.remove(route);
    if (since == null) return;
    _log('screen_closed', {'screen': route.settings.name!, 'seconds': DateTime.now().difference(since).inSeconds});
  }
}
