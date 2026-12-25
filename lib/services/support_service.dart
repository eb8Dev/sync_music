import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportService {
  static const _listing = 'https://play.google.com/store/apps/details?id=com.eb.sync_music';

  /// Google decides whether the prompt actually shows.
  Future<void> requestReview() async {
    try {
      final review = InAppReview.instance;
      if (await review.isAvailable()) await review.requestReview();
    } catch (e) {
      debugPrint('Review: $e');
    }
  }

  Future<void> openStoreListing() async {
    await launchUrl(Uri.parse(_listing), mode: LaunchMode.externalApplication).catchError((_) => false);
  }
}
