import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/app_config.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'admin/admin_screen.dart';
import 'help_screen.dart';
import 'policy_screen.dart';
import 'profile_form_screen.dart';
import 'worker_profile_screen.dart';

class MeTab extends StatelessWidget {
  final AppUser me;
  const MeTab({super.key, required this.me});

  @override
  Widget build(BuildContext context) {
    void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    return Scaffold(
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          color: kGreen,
          padding: EdgeInsets.fromLTRB(16, MediaQuery.of(context).padding.top + 24, 16, 22),
          child: Column(children: [
            Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Avatar(name: me.name, photo: me.photo, size: 88),
            ),
            const SizedBox(height: 10),
            Text(me.name, style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold)),
            Text(
              '${me.isWorker ? '${categoryById(me.mainSkill).emoji} ${categoryById(me.mainSkill).name} · ' : ''}📍 ${me.address.short}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
            Text(
              '📞 ${Db.i.myPhone}${me.ratingCount > 0 ? ' · ⭐ ${me.rating.toStringAsFixed(1)} (${me.ratingCount})' : ''}',
              style: const TextStyle(color: Colors.white, fontSize: 14),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            if (me.underReview)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: const Color(0xFFFFEBEE), borderRadius: BorderRadius.circular(12)),
                child: const Text(
                    '⚠️ आपकी प्रोफ़ाइल पर कुछ रिपोर्ट आई हैं, इसलिए जाँच होने तक ये सर्च में नहीं दिख रही। "मदद / शिकायत" से हमसे बात करें।',
                    style: TextStyle(color: kRed)),
              ),
            if (me.isWorker)
              Container(
                decoration: BoxDecoration(
                  color: me.available ? kSoft : const Color(0xFFF5F5F5),
                  border: Border.all(color: me.available ? kGreen : const Color(0xFFDDDDDD), width: 2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: SwitchListTile(
                  value: me.available,
                  activeColor: kGreen,
                  onChanged: (v) => Db.i.setAvailable(me, v),
                  title: Text(me.available ? '✅ आज खाली हूँ' : '⏸️ अभी व्यस्त हूँ',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                  subtitle: const Text('खाली होने पर ग्राहकों को आप ऊपर दिखेंगे'),
                ),
              ),
            const SizedBox(height: 12),
            _Stats(me: me),
            const SizedBox(height: 8),
            _row(Icons.visibility_outlined, 'मेरी प्रोफ़ाइल देखें', () => push(WorkerProfileScreen(me: me, userId: me.uid))),
            _row(Icons.edit_outlined, 'प्रोफ़ाइल बदलें', () => push(ProfileFormScreen(existing: me))),
            if (me.isWorker) _row(Icons.photo_library_outlined, 'काम की फ़ोटो', () => push(WorkPhotosScreen(me: me))),
            _row(Icons.share_outlined, 'WhatsApp पर प्रोफ़ाइल शेयर करें', () => shareProfile(me), color: const Color(0xFF128C3E)),
            _row(Icons.block, 'ब्लॉक किए लोग', () => push(BlockedScreen(me: me))),
            StreamBuilder<bool>(
              stream: watchIsAdmin(),
              builder: (context, a) => a.data == true
                  ? _row(Icons.shield_outlined, '🛡️ एडमिन पैनल', () => push(AdminScreen(me: me)), color: kDark)
                  : const SizedBox.shrink(),
            ),
            _row(Icons.help_outline, 'मदद / शिकायत', () => push(HelpScreen(me: me)), color: kGreen),
            _row(Icons.policy_outlined, 'नियम और प्राइवेसी पॉलिसी', () => push(const PolicyScreen())),
            _row(Icons.info_outline, 'हमारे बारे में', () => push(const PolicyScreen(about: true))),
            _row(Icons.logout, 'लॉग आउट', () async {
              if (await confirm(context, 'लॉग आउट करें?', 'दोबारा आने के लिए OTP से लॉगिन करना होगा।')) {
                await FirebaseAuth.instance.signOut();
              }
            }, color: kRed),
            _row(Icons.delete_forever_outlined, 'अकाउंट डिलीट करें', () => _delete(context), color: kRed),
            const SizedBox(height: 20),
            const Text('औज़ार · हर काम का औज़ार · v1.0', style: TextStyle(color: Colors.black38, fontSize: 12)),
          ]),
        ),
      ]),
    );
  }

  Widget _row(IconData icon, String text, VoidCallback onTap, {Color color = Colors.black87}) => Container(
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF0F0F0)))),
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
          leading: Icon(icon, color: color == Colors.black87 ? Colors.black54 : color),
          title: Text(text, style: TextStyle(fontSize: 16, color: color)),
          trailing: const Icon(Icons.chevron_right, color: Colors.black26),
          onTap: onTap,
        ),
      );

  Future<void> _delete(BuildContext context) async {
    final ok = await confirm(
      context,
      'अकाउंट डिलीट करें?',
      'आपकी प्रोफ़ाइल, फ़ोटो, डाले हुए काम, फ़ॉलो और ब्लॉक लिस्ट – सब हमेशा के लिए मिट जाएगा। ये वापस नहीं आएगा।',
      yes: 'हाँ, डिलीट करें',
      color: kRed,
    );
    if (!ok || !context.mounted) return;
    final nav = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const AlertDialog(content: Centered('डिलीट हो रहा है…', loading: true)));
    try {
      await Db.i.deleteMyData();
      nav.pop();
      try {
        await FirebaseAuth.instance.currentUser?.delete();
      } on FirebaseAuthException {
        // बहुत पुराना लॉगिन हो तो Firebase मना करता है – डेटा मिट चुका है, बस लॉग आउट कर दो
      }
      await FirebaseAuth.instance.signOut();
    } catch (e) {
      if (nav.canPop()) nav.pop();
      messenger.showSnackBar(SnackBar(content: Text('डिलीट नहीं हुआ: $e')));
    }
  }
}

class _Stats extends StatelessWidget {
  final AppUser me;
  const _Stats({required this.me});
  @override
  Widget build(BuildContext context) => FutureBuilder<int>(
        future: Db.i.countCallers(),
        builder: (context, s) => Row(children: [
          _box('${me.followerCount}', 'फ़ॉलोअर'),
          const SizedBox(width: 8),
          _box('${s.data ?? 0}', 'संपर्क आए'),
          const SizedBox(width: 8),
          _box('${me.ratingCount}', 'रिव्यू'),
        ]),
      );

  Widget _box(String n, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(color: const Color(0xFFF6F6F6), borderRadius: BorderRadius.circular(14)),
          child: Column(children: [
            Text(n, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: kDark)),
            Text(label, style: const TextStyle(fontSize: 13, color: Colors.black54)),
          ]),
        ),
      );
}

/// ब्लॉक किए लोग – यहाँ आईडी दिखती है ताकि अनब्लॉक कर सकें
class BlockedScreen extends StatelessWidget {
  final AppUser me;
  const BlockedScreen({super.key, required this.me});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('🚫 ब्लॉक किए लोग')),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: Db.i.blockedList(),
          builder: (context, s) {
            if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final list = s.data!;
            if (list.isEmpty) return const Centered('आपने किसी को ब्लॉक नहीं किया');
            return ListView(padding: const EdgeInsets.all(12), children: [
              const Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: Text('इन लोगों को आपकी आईडी, प्रोफ़ाइल और नंबर नहीं दिखता, और ये आपको ऐप से कॉल नहीं कर सकते।',
                    style: TextStyle(color: Colors.black54)),
              ),
              for (final b in list)
                ListTile(
                  leading: Avatar(name: (b['name'] ?? '') as String, photo: (b['photo'] ?? '') as String, size: 44),
                  title: Text((b['name'] ?? '') as String),
                  trailing: OutlinedButton(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(100, 40)),
                    onPressed: () async {
                      if (await confirm(context, 'अनब्लॉक करें?', '${b['name']} फिर से आपको देख और कॉल कर सकेंगे।')) {
                        await Db.i.unblock(b['uid'] as String);
                        if (context.mounted) toast(context, 'अनब्लॉक कर दिया');
                      }
                    },
                    child: const Text('अनब्लॉक'),
                  ),
                ),
            ]);
          },
        ),
      );
}

/// अपने काम की फ़ोटो जोड़ें / हटाएँ
class WorkPhotosScreen extends StatelessWidget {
  final AppUser me;
  const WorkPhotosScreen({super.key, required this.me});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('काम की फ़ोटो')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: kGreen,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add_photo_alternate),
          label: const Text('फ़ोटो जोड़ें'),
          onPressed: () async {
            final list = await pickManyPhotos();
            if (list.isEmpty) return;
            await Db.i.addPhotos(me, list);
            if (context.mounted) toast(context, '${list.length} फ़ोटो जुड़ गईं');
          },
        ),
        body: StreamBuilder<List<MapEntry<String, String>>>(
          stream: Db.i.photos(me.uid),
          builder: (context, s) {
            final list = s.data ?? [];
            if (list.isEmpty) {
              return const Centered('अपने अच्छे काम की फ़ोटो डालें – ग्राहक भरोसा करते हैं।\n(एक बार में 6 तक, कुल 12 दिखेंगी)');
            }
            return GridView.count(
              padding: const EdgeInsets.all(10),
              crossAxisCount: 3,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: [
                for (final p in list)
                  Stack(fit: StackFit.expand, children: [
                    Base64Image(p.value),
                    Positioned(
                      right: 2,
                      top: 2,
                      child: InkWell(
                        onTap: () async {
                          if (await confirm(context, 'फ़ोटो हटाएँ?', '', yes: 'हटाएँ', color: kRed)) {
                            await Db.i.deletePhoto(p.key);
                          }
                        },
                        child: const CircleAvatar(
                            radius: 14, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 16, color: Colors.white)),
                      ),
                    ),
                  ]),
              ],
            );
          },
        ),
      );
}
