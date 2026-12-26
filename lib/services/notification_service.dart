import 'dart:async';
import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

@pragma('vm:entry-point')
Future<void> _inBackground(RemoteMessage message) async {} // the system shows it by itself

/// Notifications. The server sends them; this only sets up the channels, asks for permission and
/// says which party was tapped.
class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  // Read late: without Firebase set up, touching it throws.
  FirebaseMessaging get _messaging => FirebaseMessaging.instance;
  final _local = FlutterLocalNotificationsPlugin();
  final _taps = StreamController<String>.broadcast();
  String? _waiting;
  bool _ready = false;

  /// Calls back with the party of every tapped notification, including one from before anyone listened.
  StreamSubscription<String> onTap(void Function(String code) open) {
    if (_waiting case final code?) scheduleMicrotask(() => open(code));
    _waiting = null;
    return _taps.stream.listen(open);
  }

  static const _party = AndroidNotificationChannel(
    'party_live',
    'Party still on',
    description: "The song and who's in, after you leave the app.",
    importance: Importance.low,
  );
  static const _crew = AndroidNotificationChannel(
    'crew',
    'Your crews',
    description: 'When someone in your crew starts a party or calls you in.',
    importance: Importance.high,
  );
  static const _news = AndroidNotificationChannel('high_importance_channel', 'News', description: 'Updates about Sync Music.');

  Future<void> initialize() async {
    if (_ready) return;
    _ready = true;
    await _local.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
      ),
      onDidReceiveNotificationResponse: (r) => _tapped(r.payload),
    );
    final android = _local.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    for (final c in [_party, _crew, _news]) {
      await android?.createNotificationChannel(c);
    }
    FirebaseMessaging.onBackgroundMessage(_inBackground);
    FirebaseMessaging.onMessage.listen(_showHere);
    FirebaseMessaging.onMessageOpenedApp.listen((m) => _tapped(m.data['code'] as String?));
    _tapped((await _messaging.getInitialMessage())?.data['code'] as String?);
    await _subscribe();
  }

  void _tapped(String? code) {
    if (code == null || code.isEmpty) return;
    _taps.hasListener ? _taps.add(code) : _waiting = code;
  }

  /// An iPhone has no push address until Apple hands one out, which can be after the prompt.
  Future<void> _subscribe() async {
    if (Platform.isIOS && await _messaging.getAPNSToken() == null) return;
    await _messaging.subscribeToTopic('all_users');
    await _messaging.subscribeToTopic('campaigns');
  }

  /// Shows the system prompt. Call it once someone has been in a party, not at first launch.
  Future<void> requestPermission() async {
    if (Firebase.apps.isEmpty) return;
    await _messaging.requestPermission();
    if (Platform.isIOS) await _subscribe();
  }

  /// This phone's push address. Empty when notifications are off, so the server stops trying.
  Future<String> token() async {
    if (Firebase.apps.isEmpty) return '';
    try {
      final settings = await _messaging.getNotificationSettings();
      if (settings.authorizationStatus != AuthorizationStatus.authorized) return '';
      return await _messaging.getToken().timeout(const Duration(seconds: 8)) ?? '';
    } catch (e) {
      debugPrint('No push address: $e');
      return '';
    }
  }

  /// Takes a party's line off the lock screen.
  Future<void> clearParty(String code) async {
    if (_ready) await _local.cancel(0, tag: 'party-$code');
  }

  /// The system stays quiet while the app is open, so we show it ourselves.
  Future<void> _showHere(RemoteMessage m) async {
    final n = m.notification;
    if (n == null || n.android?.channelId == _party.id) return; // they're looking at the party
    final channel = n.android?.channelId == _crew.id ? _crew : _news;
    await _local.show(
      0,
      n.title,
      n.body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          channel.id,
          channel.name,
          tag: n.android?.tag,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      payload: m.data['code'] as String?,
    );
  }
}
