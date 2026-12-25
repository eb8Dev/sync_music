import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sync_music/brand/brand.dart';
import 'package:sync_music/brand/character.dart';
import 'package:sync_music/brand/kit.dart';
import 'package:sync_music/firebase_options.dart';
import 'package:sync_music/screens/crews.dart';
import 'package:sync_music/screens/home.dart';
import 'package:sync_music/screens/party_flow.dart';
import 'package:sync_music/screens/welcome.dart';
import 'package:sync_music/services/native.dart';
import 'package:sync_music/services/notification_service.dart';
import 'package:sync_music/services/remote_config_service.dart';
import 'package:sync_music/state/me.dart';
import 'package:sync_music/state/party.dart';
import 'package:sync_music/state/user.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(lightOnDark);
  Native.listen();
  final (prefs, _) = await (SharedPreferences.getInstance(), Cast.load()).wait;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    if (!kIsWeb) {
      FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
        return true;
      };
    }
    await RemoteConfigService().initialize();
    unawaited(NotificationService().initialize().catchError((Object e) => debugPrint('Notifications are off: $e')));
  } catch (e) {
    debugPrint('Firebase is off: $e'); // the party still works without it
  }
  runApp(ProviderScope(overrides: [prefsProvider.overrideWithValue(prefs)], child: const SyncMusicApp()));
}

class SyncMusicApp extends ConsumerStatefulWidget {
  const SyncMusicApp({super.key});

  @override
  ConsumerState<SyncMusicApp> createState() => _SyncMusicAppState();
}

class _SyncMusicAppState extends ConsumerState<SyncMusicApp> {
  final _navigator = GlobalKey<NavigatorState>();
  late final AppLifecycleListener _lifecycle;
  late final StreamSubscription<String> _earned;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () => ref.read(partyProvider.notifier).setAway(true),
      onShow: () {
        ref.read(partyProvider.notifier).setAway(false);
        _clearNotification();
      },
      onResume: () {
        ref.read(partyProvider.notifier).wake();
        ref.read(meProvider.notifier).refresh();
        _clearNotification();
      },
    );
    _earned = ref.read(meProvider.notifier).earned.listen((face) {
      final context = _navigator.currentState?.overlay?.context;
      if (context != null && context.mounted && !Native.floating.value) showEarned(context, ref, face);
    });
    // Connecting now wakes a sleeping server while the person is still looking at the home screen.
    ref.read(socketProvider).connect();
  }

  /// They're back, so the line on the lock screen has done its job.
  void _clearNotification() {
    if (ref.read(partyProvider).last case final party?) unawaited(NotificationService().clearParty(party.code));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _earned.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The party decides which screen is up. Screens never push each other for party changes.
    ref.listen(partyProvider.select((s) => s.phase != PartyPhase.none), (was, inParty) {
      final nav = _navigator.currentState;
      if (inParty) {
        nav?.popUntil((r) => r.isFirst);
        nav?.push(FloodRoute<void>(origin: lastTap, builder: (_) => const PartyFlow()));
      } else {
        nav?.popUntil((r) => r.isFirst);
        ref.read(meProvider.notifier).refresh(); // a crew may be new, or on
      }
    });
    final isNew = ref.watch(userProvider.select((u) => u.isNew));
    return MaterialApp(
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      title: 'Sync Music',
      theme: brandTheme(),
      builder: (context, child) => Listener(
        onPointerDown: (e) => lastTap = e.position,
        child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.35, child: child!),
      ),
      home: AnimatedSwitcher(duration: Motion.medium, child: isNew ? const WelcomeScreen() : const HomeScreen()),
    );
  }
}
