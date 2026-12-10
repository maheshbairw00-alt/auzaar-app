import 'package:firebase_core/firebase_core.dart';

/// ⚠️ यहाँ अपने Firebase प्रोजेक्ट की चाबियाँ डालें (README में तरीका लिखा है)।
///
/// Firebase Console → Project settings (⚙️) → Your apps → Android app
/// → "google-services.json" डाउनलोड करें, उसमें से ये 4 चीज़ें कॉपी करें:
///   apiKey            = client[0].api_key[0].current_key
///   appId             = client[0].client_info.mobilesdk_app_id
///   messagingSenderId = project_info.project_number
///   projectId         = project_info.project_id
class DefaultFirebaseOptions {
  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCkAliI5Rv0FjAgys4EILXbGg3fhGHU0uM',
    appId: '1:122737417838:android:e82fed42550e9c20b7107f',
    messagingSenderId: '122737417838',
    projectId: 'auzaar-fc9f6',
    storageBucket: 'auzaar-fc9f6.firebasestorage.app',
  );

  static bool get isConfigured => !android.apiKey.startsWith('PASTE');
}
