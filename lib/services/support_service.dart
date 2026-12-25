import 'package:flutter/foundation.dart';
import 'package:in_app_review/in_app_review.dart';
import 'package:url_launcher/url_launcher.dart';

class SupportService {
  static const _listing = 'https://play.google.com/store/apps/details?id=com.eb.sync_music';

  /// The number in the App Store link. Empty until the iPhone app has a page there.
  static const _appStoreId = '';
  static bool get hasListing => defaultTargetPlatform != TargetPlatform.iOS || _appStoreId.isNotEmpty;

  /// The store decides whether the prompt actually shows.
  Future<void> requestReview() async {
    try {
      final review = InAppReview.instance;
      if (await review.isAvailable()) await review.requestReview();
    } catch (e) {
      debugPrint('Review: $e');
    }
  }

  Future<void> openStoreListing() async {
    final page = defaultTargetPlatform == TargetPlatform.iOS ? 'https://apps.apple.com/app/id$_appStoreId?action=write-review' : _listing;
    await launchUrl(Uri.parse(page), mode: LaunchMode.externalApplication).catchError((_) => false);
  }
}
