import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'models/models.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/profile_form_screen.dart';
import 'services/db.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (DefaultFirebaseOptions.isConfigured) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.android);
  }
  runApp(const AuzaarApp());
}

class AuzaarApp extends StatelessWidget {
  const AuzaarApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'औज़ार',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        home: DefaultFirebaseOptions.isConfigured ? const AuthGate() : const _NotConfigured(),
      );
}

/// लॉगिन नहीं → लॉगिन स्क्रीन; प्रोफ़ाइल नहीं → आईडी बनाओ; वरना होम
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) => StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Scaffold(body: Centered('औज़ार', loading: true));
          }
          if (snap.data == null) return const LoginScreen();
          return StreamBuilder<AppUser?>(
            key: ValueKey(snap.data!.uid),
            stream: Db.i.watchMe(),
            builder: (context, me) {
              if (me.hasError) {
                return Scaffold(
                  body: Centered('कुछ गड़बड़ हुई। इंटरनेट देखें।\n\n${me.error}'),
                );
              }
              if (me.connectionState == ConnectionState.waiting && !me.hasData) {
                return const Scaffold(body: Centered('लोड हो रहा है…', loading: true));
              }
              final user = me.data;
              if (user == null) return const ProfileFormScreen();
              return HomeShell(me: user);
            },
          );
        },
      );
}

class _NotConfigured extends StatelessWidget {
  const _NotConfigured();
  @override
  Widget build(BuildContext context) => const Scaffold(
        body: Centered(
            '⚙️ Firebase की चाबियाँ अभी नहीं डाली गईं।\n\nlib/firebase_options.dart फ़ाइल में अपनी चाबियाँ डालें, फिर APK दोबारा बनाएँ।\n(README.md देखें)'),
      );
}
