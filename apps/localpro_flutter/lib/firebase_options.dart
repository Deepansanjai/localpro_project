import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with the Firebase SDKs.
/// Connected to Firebase Project: LocalPro (localpro-d52bc)
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDiwnXbD5v_hsGZq5suEpz05wPvm7g9pjE',
    appId: '1:451341626389:web:959cc55be8b6afb0fd321c',
    messagingSenderId: '451341626389',
    projectId: 'localpro-d52bc',
    authDomain: 'localpro-d52bc.firebaseapp.com',
    storageBucket: 'localpro-d52bc.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDiwnXbD5v_hsGZq5suEpz05wPvm7g9pjE',
    appId: '1:451341626389:android:959cc55be8b6afb0fd321c',
    messagingSenderId: '451341626389',
    projectId: 'localpro-d52bc',
    storageBucket: 'localpro-d52bc.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDiwnXbD5v_hsGZq5suEpz05wPvm7g9pjE',
    appId: '1:451341626389:ios:959cc55be8b6afb0fd321c',
    messagingSenderId: '451341626389',
    projectId: 'localpro-d52bc',
    storageBucket: 'localpro-d52bc.firebasestorage.app',
    iosBundleId: 'com.company.LocalPro',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyDiwnXbD5v_hsGZq5suEpz05wPvm7g9pjE',
    appId: '1:451341626389:ios:959cc55be8b6afb0fd321c',
    messagingSenderId: '451341626389',
    projectId: 'localpro-d52bc',
    storageBucket: 'localpro-d52bc.firebasestorage.app',
    iosBundleId: 'com.company.LocalPro',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyDiwnXbD5v_hsGZq5suEpz05wPvm7g9pjE',
    appId: '1:451341626389:web:959cc55be8b6afb0fd321c',
    messagingSenderId: '451341626389',
    projectId: 'localpro-d52bc',
    authDomain: 'localpro-d52bc.firebaseapp.com',
    storageBucket: 'localpro-d52bc.firebasestorage.app',
  );
}
