// Firebase connection settings for project "foodconnectpakistan".
// These are public client identifiers (the same values found in google-services.json /
// GoogleService-Info.plist); access to data is controlled by the Firestore security rules.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions? get currentPlatform {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        return null; // other platforms: the app runs on the bundled starter data
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBwB9_qV6gpCTWIv28dEkv__tHZ9K1so7g',
    appId: '1:284489864624:android:7485c1c330cea5e98db275',
    messagingSenderId: '284489864624',
    projectId: 'foodconnectpakistan',
    storageBucket: 'foodconnectpakistan.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyCzQ_ZF4Bw1h9MRV3kRXSrXE-Qbq_7RyvY',
    appId: '1:284489864624:ios:733518b9bc91b9138db275',
    messagingSenderId: '284489864624',
    projectId: 'foodconnectpakistan',
    storageBucket: 'foodconnectpakistan.firebasestorage.app',
    iosBundleId: 'com.foodconnect.pakistan',
  );
}
