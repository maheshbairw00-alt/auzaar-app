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
    apiKey: 'PASTE_API_KEY_HERE',
    appId: 'PASTE_APP_ID_HERE',
    messagingSenderId: 'PASTE_SENDER_ID_HERE',
    projectId: 'PASTE_PROJECT_ID_HERE',
  );

  static bool get isConfigured => !android.apiKey.startsWith('PASTE');
}
