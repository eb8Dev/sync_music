import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

class RemoteConfigService {
  static const _defaultServerUrl = 'https://sync-music-server.onrender.com';

  /// Uses the values fetched last time and refreshes them in the background, so opening the app
  /// never waits for the network.
  Future<void> initialize() async {
    try {
      final config = FirebaseRemoteConfig.instance;
      await config.setConfigSettings(
        RemoteConfigSettings(fetchTimeout: const Duration(seconds: 10), minimumFetchInterval: const Duration(hours: 1)),
      );
      await config.setDefaults({'server_url': _defaultServerUrl});
      await config.activate();
      config.fetch().catchError((Object e) => debugPrint('Remote config: $e'));
    } catch (e) {
      debugPrint('Remote config: $e');
    }
  }

  String get serverUrl {
    const override = String.fromEnvironment('SERVER_URL');
    if (override.isNotEmpty) return override;
    if (Firebase.apps.isEmpty) return _defaultServerUrl;
    final url = FirebaseRemoteConfig.instance.getString('server_url');
    return url.isEmpty ? _defaultServerUrl : url.replaceAll(RegExp(r'/$'), '');
  }
}
