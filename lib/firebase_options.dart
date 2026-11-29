// File generated with real Firebase configuration for AgriRental
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyBsRhX50F7Gtb8rUpbOA9rXiDwiHgE-f9Q',
    appId: '1:1055293561093:web:12490590fe1b3e20bf7f6c',
    messagingSenderId: '1055293561093',
    projectId: 'agrirental-34f06',
    authDomain: 'agrirental-34f06.firebaseapp.com',
    storageBucket: 'agrirental-34f06.firebasestorage.app',
    measurementId: 'G-QFW5DJGGFE',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBsRhX50F7Gtb8rUpbOA9rXiDwiHgE-f9Q',
    appId: '1:1055293561093:android:12490590fe1b3e20bf7f6c',
    messagingSenderId: '1055293561093',
    projectId: 'agrirental-34f06',
    storageBucket: 'agrirental-34f06.firebasestorage.app',
  );
}
