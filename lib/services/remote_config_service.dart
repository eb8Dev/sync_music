import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/foundation.dart';

class RemoteConfigService {
  // 'server_url' belongs to older versions. It leads to the same place, a little slower.
  static const _key = 'api_url';
  static const _defaultServerUrl = 'https://sync-music-api.yellowmeadow-dd4d2683.centralindia.azurecontainerapps.io';

  /// Uses the values fetched last time and refreshes them in the background, so opening the app
  /// never waits for the network.
  Future<void> initialize() async {
    try {
      final config = FirebaseRemoteConfig.instance;
      await config.setConfigSettings(
        RemoteConfigSettings(fetchTimeout: const Duration(seconds: 10), minimumFetchInterval: const Duration(hours: 1)),
      );
      await config.setDefaults({_key: _defaultServerUrl});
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
    final url = FirebaseRemoteConfig.instance.getString(_key);
    return url.isEmpty ? _defaultServerUrl : url.replaceAll(RegExp(r'/$'), '');
  }
}
