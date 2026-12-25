import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Our own Android code, in MainActivity.kt. Quietly does nothing on other platforms.
abstract final class Native {
  static const _channel = MethodChannel('syncmusic/native');

  /// True while the app is shrunk to a small window over other apps.
  static final floating = ValueNotifier(false);

  static bool get canMakeVideo => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static void listen() => _channel.setMethodCallHandler((call) async {
    if (call.method == 'floating') floating.value = call.arguments == true;
  });

  /// Whether leaving the app should shrink it to a window instead of hiding it.
  static Future<void> allowFloating(bool on) async {
    try {
      await _channel.invokeMethod('float', on);
    } on MissingPluginException {
      // Android only.
    }
  }

  static Future<void> videoStart({
    required String path,
    required int width,
    required int height,
    required int fps,
    required Uint8List sound,
    required int rate,
  }) => _channel.invokeMethod('videoStart', {'path': path, 'width': width, 'height': height, 'fps': fps, 'sound': sound, 'rate': rate});
  static Future<void> videoFrame(Uint8List rgba) => _channel.invokeMethod('videoFrame', rgba);
  static Future<void> videoFinish() => _channel.invokeMethod('videoFinish');
  static Future<void> videoCancel() => _channel.invokeMethod('videoCancel');
}
