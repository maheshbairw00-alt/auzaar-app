import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'models/models.dart';
import 'screens/home_shell.dart';
import 'screens/login_screen.dart';
import 'screens/profile_form_screen.dart';
import 'data/app_build.dart';
import 'screens/help_screen.dart';
import 'services/app_config.dart';
import 'services/db.dart';
import 'package:url_launcher/url_launcher.dart';
import 'widgets/common.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // गड़बड़ होने पर ख़ाली धूसर डिब्बे की जगह कारण दिखे (जाँच के लिए)
  ErrorWidget.builder = (d) => Container(
        color: const Color(0xFFFFEBEE),
        padding: const EdgeInsets.all(8),
        child: Text('⚠ ${d.exceptionAsString()}',
            maxLines: 6,
            overflow: TextOverflow.ellipsis,
            textDirection: TextDirection.ltr,
            style: const TextStyle(fontSize: 11, color: Color(0xFFC62828))),
      );
  if (DefaultFirebaseOptions.isConfigured) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.android);
    startConfigListeners();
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
              return StreamBuilder<bool>(
                stream: watchIsAdmin(),
                builder: (context, adm) => ValueListenableBuilder<AppConfig>(
                  valueListenable: appConfig,
                  builder: (context, cfg, _) {
                    final admin = adm.data == true;
                    if (!admin) {
                      if (cfg.maintenance) return _Blocked.maintenance(cfg.maintenanceMsg);
                      if (cfg.minBuild > 0 && appBuild > 0 && appBuild < cfg.minBuild) {
                        return _Blocked.update(cfg.updateMsg, cfg.updateUrl);
                      }
                      if (user != null && user.banned) return _Blocked.banned(user);
                    }
                    if (user == null) return const ProfileFormScreen();
                    return HomeShell(me: user);
                  },
                ),
              );
            },
          );
        },
      );
}

/// मेंटेनेंस / ज़रूरी अपडेट / बैन – पूरी स्क्रीन
class _Blocked extends StatelessWidget {
  final String emoji, title, body;
  final String url;
  final AppUser? user;
  const _Blocked(this.emoji, this.title, this.body, {this.url = '', this.user});

  factory _Blocked.maintenance(String msg) => _Blocked('🚧', 'थोड़ी देर रुकिए',
      msg.isEmpty ? 'ऐप पर काम चल रहा है। कृपया कुछ देर बाद खोलें। 🙏' : msg);
  factory _Blocked.update(String msg, String url) => _Blocked('⬆️', 'नया वर्ज़न डालें',
      msg.isEmpty ? 'ऐप का नया वर्ज़न आ गया है। आगे चलाने के लिए अपडेट करें।' : msg,
      url: url.isEmpty ? 'https://github.com/maheshbairw00-alt/auzaar-app/releases/latest' : url);
  factory _Blocked.banned(AppUser u) => _Blocked('🚫', 'आपका अकाउंट रोक दिया गया है',
      'नियम तोड़ने की शिकायतों की वजह से ये अकाउंट बंद है। अगर आपको लगता है ये गलती है, तो "मदद / शिकायत" से हमें लिखें।',
      user: u);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(emoji, textAlign: TextAlign.center, style: const TextStyle(fontSize: 64)),
              const SizedBox(height: 16),
              Text(title, textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: kDark)),
              const SizedBox(height: 12),
              Text(body, textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, height: 1.5)),
              const SizedBox(height: 28),
              if (url.isNotEmpty)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kGreen, minimumSize: const Size.fromHeight(52)),
                  icon: const Icon(Icons.download),
                  label: const Text('अपडेट डाउनलोड करें'),
                  onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                ),
              if (user != null) ...[
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kGreen, minimumSize: const Size.fromHeight(52)),
                  icon: const Icon(Icons.help_outline),
                  label: const Text('मदद / शिकायत'),
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => HelpScreen(me: user!))),
                ),
                const SizedBox(height: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                  onPressed: () => FirebaseAuth.instance.signOut(),
                  child: const Text('लॉग आउट'),
                ),
              ],
            ]),
          ),
        ),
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
