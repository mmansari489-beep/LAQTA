import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb;

/// Public Firebase web config for project laqta-f433a.
/// This is the client-side web configuration, not a service account.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    throw UnsupportedError('Firebase is configured for web in this build.');
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAUSIIrcE4ZAxyuZtKC5qJ0mwSQqPNjZ2I',
    authDomain: 'laqta-f433a.firebaseapp.com',
    projectId: 'laqta-f433a',
    storageBucket: 'laqta-f433a.firebasestorage.app',
    messagingSenderId: '626243430559',
    appId: '1:626243430559:web:e5a9ec3971374bb87e1aaa',
    measurementId: 'G-9VX2CQ0FFL',
  );
}
