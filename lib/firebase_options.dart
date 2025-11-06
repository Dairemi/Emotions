// firebase_options.dart
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for ios - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.macOS:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for macos - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.windows:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for windows - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAZ88PAXTZaqgyrNLkvc692I55Q0yEmMsg',
    appId: '1:993195666962:android:947f1c4de2b681972ef2cb',
    messagingSenderId: '993195666962',
    projectId: 'autenticacion-ec5c2',
    storageBucket: 'autenticacion-ec5c2.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAZ88PAXTZaqgyrNLkvc692I55Q0yEmMsg',
    authDomain: 'autenticacion-ec5c2.firebaseapp.com',
    projectId: 'autenticacion-ec5c2',
    storageBucket: 'autenticacion-ec5c2.firebasestorage.app',
    messagingSenderId: '993195666962',
    appId: '1:993195666962:web:947f1c4de2b681972ef2cb',
    measurementId: 'G-ZG92001E46',
  );
}
