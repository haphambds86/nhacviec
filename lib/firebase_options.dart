import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform => kIsWeb ? web : android;

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyAjPqwBSiC8Hvy0Qr1KJDkr7PzMKnyLQZU',
    appId: '1:790957735978:web:87d71719df536a55788353',
    messagingSenderId: '790957735978',
    projectId: 'nhacviec-769bc',
    authDomain: 'nhacviec-769bc.firebaseapp.com',
    storageBucket: 'nhacviec-769bc.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyAohDkLJrT6zv8ubiEvrnwQKdxy5pE7eMQ',
    appId: '1:790957735978:android:2eb379130f187391788353',
    messagingSenderId: '790957735978',
    projectId: 'nhacviec-769bc',
    storageBucket: 'nhacviec-769bc.firebasestorage.app',
  );
}
