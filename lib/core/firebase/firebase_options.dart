import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Generated specifically from verified `google-services.json` credentials
/// for package `in.xweet.wallpapers` under project `xweet-wallpaper`.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not configured for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDZbv83yppVI0yM_OAMm6ORf95PD8RO6pI',
    appId: '1:1017662057151:android:fdba14686cc0bc0f11f40a',
    messagingSenderId: '1017662057151',
    projectId: 'xweet-wallpaper',
    storageBucket: 'xweet-wallpaper.firebasestorage.app',
  );
}
