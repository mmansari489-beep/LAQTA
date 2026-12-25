import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

/// Public Firebase web config for project laqta-24228.
/// This is the client-side web configuration, not a service account.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    throw UnsupportedError('Firebase is configured for web in this build.');
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDvVnR-Yknco-5Ul3uvc9vT6s3SibQ-eu4',
    authDomain: 'laqta-24228.firebaseapp.com',
    projectId: 'laqta-24228',
    storageBucket: 'laqta-24228.firebasestorage.app',
    messagingSenderId: '725179838335',
    appId: '1:725179838335:web:5b353831d95909269a344a',
    measurementId: 'G-1FF75YG4M9',
  );
}
