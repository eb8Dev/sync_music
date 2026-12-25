import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';

/// Counts what people do. Never sends song titles, names or party codes.
class Analytics {
  void log(String name, [Map<String, Object>? parameters]) {
    if (Firebase.apps.isEmpty) return;
    FirebaseAnalytics.instance.logEvent(name: name, parameters: parameters).catchError((_) {});
  }
}
