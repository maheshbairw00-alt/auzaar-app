import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/app_build.dart';
import '../data/categories.dart';
import '../models/models.dart';
import '../services/app_config.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'admin/admin_screen.dart';
import 'chat_screen.dart';
import 'contact_settings_screen.dart';
import 'feed_tab.dart';
import 'help_screen.dart';
import 'jobs_tab.dart';
import 'policy_screen.dart';
import 'profile_form_screen.dart';
import 'worker_profile_screen.dart';

/// प्रोफ़ाइल: इंस्टाग्राम जैसी। ऊपर तीन बिंदु (⋮) में बाकी सब चीज़ें।
class MeTab extends StatefulWidget {
  final AppUser me;
  const MeTab({super.key, required this.me});
  @override
  State<MeTab> createState() => _MeTabState();
}

class _MeTabState extends State<MeTab> {
  int sec = 0;

  AppUser get me => widget.me;

  void push(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  List<(String, IconData)> get _secs => [
        if (me.isWorker) ('काम की फ़ोटो', Icons.photo_library_outlined),
        ('मेरी पोस्ट', Icons.work_outline),
        ('चैट', Icons.chat_bubble_outline),
        ('मेरे लोग', Icons.people_outline),
      ];

  @override
  Widget build(BuildContext context) {
    final secs = _secs;
    final cur = sec >= secs.length ? secs.length - 1 : sec;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: ListView(padding: EdgeInsets.zero, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 4, 0),
            child: Row(children: [
              Expanded(
                child: Text(me.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
              ),
              _menu(),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
            child: Row(children: [
              Avatar(name: me.name, photo: me.photo, size: 84),
              const SizedBox(width: 16),
              Expanded(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  StreamBuilder<List<JobPost>>(
                    stream: Db.i.myJobs(),
                    builder: (c, s) => _stat('${s.data?.length ?? 0}', 'पोस्ट'),
                  ),
                  StreamBuilder<List<String>>(
                    stream: Db.i.followingIds(),
                    builder: (c, s) => _stat('${s.data?.length ?? 0}', 'मेरे लोग'),
                  ),
                  _stat(me.ratingCount > 0 ? me.rating.toStringAsFixed(1) : '—', 'रेटिंग'),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (me.isWorker)
                Text('${categoryById(me.mainSkill).emoji} ${categoryById(me.mainSkill).name}',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
              Text('📍 ${me.address.short}', style: const TextStyle(fontSize: 14, color: Colors.black54)),
              Text('📞 ${Db.i.myPhone}', style: const TextStyle(fontSize: 14, color: Colors.black54)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(children: [
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => push(ProfileFormScreen(existing: me)),
                  child: const Text('प्रोफ़ाइल बदलें'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => push(const ContactSettingsScreen()),
                  child: const Text('संपर्क'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
                  onPressed: () => shareProfile(me),
                  child: const Text('शेयर'),
                ),
              ),
            ]),
          ),
          if (me.underReview)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFFFEBEE), borderRadius: BorderRadius.circular(12)),
              child: const Text(
                  '⚠️ आपकी प्रोफ़ाइल पर कुछ रिपोर्ट आई हैं, इसलिए जाँच होने तक ये सर्च में नहीं दिख रही। ⋮ में "मदद / शिकायत" से हमसे बात करें।',
                  style: TextStyle(color: kRed)),
            ),
          if (me.isWorker)
            Container(
              margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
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
          Row(children: [
            for (var i = 0; i < secs.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => sec = i),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: i == cur ? kGreen : const Color(0xFFE0E0E0), width: i == cur ? 2.5 : 1),
                      ),
                    ),
                    child: Column(children: [
                      secs[i].$1 == 'चैट'
                          ? StreamBuilder<List<ChatInfo>>(
                              stream: Db.i.myChats(),
                              builder: (c, cs) {
                                final n = (cs.data ?? []).fold<int>(0, (a, x) => a + x.unreadFor(Db.i.uid));
                                return Badge(
                                  isLabelVisible: n > 0,
                                  label: Text('$n'),
                                  child: Icon(secs[i].$2, color: i == cur ? kGreen : Colors.black45),
                                );
                              },
                            )
                          : Icon(secs[i].$2, color: i == cur ? kGreen : Colors.black45),
                      Text(secs[i].$1,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: i == cur ? FontWeight.bold : FontWeight.normal,
                              color: i == cur ? kGreen : Colors.black54)),
                    ]),
                  ),
                ),
              ),
          ]),
          _section(secs[cur].$1),
          const SizedBox(height: 24),
        ]),
      ),
    );
  }

  Widget _stat(String n, String label) => Column(mainAxisSize: MainAxisSize.min, children: [
        Text(n, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold, color: kDark)),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]);

  Widget _section(String name) {
    switch (name) {
      case 'काम की फ़ोटो':
        return StreamBuilder<List<MapEntry<String, String>>>(
          stream: Db.i.photos(me.uid),
          builder: (context, s) {
            final list = s.data ?? [];
            return Column(children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => push(WorkPhotosScreen(me: me)),
                  icon: const Icon(Icons.add_photo_alternate_outlined, color: kGreen),
                  label: const Text('फ़ोटो जोड़ें / हटाएँ', style: TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
                ),
              ),
              if (list.isEmpty)
                const Centered('अपने अच्छे काम की फ़ोटो डालें – ग्राहक भरोसा करते हैं।')
              else
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 3,
                  crossAxisSpacing: 3,
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  children: [for (final p in list) Base64Image(p.value)],
                ),
            ]);
          },
        );
      case 'मेरी पोस्ट':
        return StreamBuilder<List<JobPost>>(
          stream: Db.i.myJobs(),
          builder: (context, s) {
            if (s.hasError) return Centered('लोड नहीं हुआ।\n${s.error}');
            if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final list = s.data!;
            if (list.isEmpty) return const Centered('आपने अभी कोई पोस्ट नहीं डाली।\n"काम" टैब में "+" दबाएँ।');
            return Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              child: Column(children: [for (final j in list) JobCard(job: j, me: me, mine: true)]),
            );
          },
        );
      case 'चैट':
        return ChatList(me: me);
      default:
        return FeedTab(me: me, embedded: true);
    }
  }

  Widget _menu() => StreamBuilder<bool>(
        stream: watchIsAdmin(),
        builder: (context, a) => PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert),
          onSelected: _onMenu,
          itemBuilder: (_) => [
            _mi('help', Icons.help_outline, 'मदद / शिकायत'),
            _mi('policy', Icons.policy_outlined, 'नियम और प्राइवेसी पॉलिसी'),
            _mi('about', Icons.info_outline, 'हमारे बारे में'),
            _mi('blocked', Icons.block, 'ब्लॉक किए लोग'),
            _mi('premium', Icons.workspace_premium_outlined, 'विज्ञापन हटाएँ (प्रीमियम)'),
            if (a.data == true) _mi('admin', Icons.shield_outlined, 'एडमिन पैनल'),
            const PopupMenuDivider(),
            _mi('logout', Icons.logout, 'लॉग आउट', color: kRed),
            _mi('delete', Icons.delete_forever_outlined, 'अकाउंट और डेटा डिलीट करें', color: kRed),
            const PopupMenuDivider(),
            PopupMenuItem<String>(
              enabled: false,
              child: Text('औज़ार v1.0 · बिल्ड $appBuild', style: const TextStyle(fontSize: 12, color: Colors.black45)),
            ),
          ],
        ),
      );

  PopupMenuItem<String> _mi(String v, IconData icon, String text, {Color color = Colors.black87}) =>
      PopupMenuItem<String>(
        value: v,
        child: Row(children: [
          Icon(icon, color: color == Colors.black87 ? Colors.black54 : color, size: 22),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: TextStyle(fontSize: 15, color: color))),
        ]),
      );

  Future<void> _onMenu(String v) async {
    switch (v) {
      case 'help':
        return push(HelpScreen(me: me));
      case 'policy':
        return push(const PolicyScreen());
      case 'about':
        return push(const PolicyScreen(about: true));
      case 'blocked':
        return push(BlockedScreen(me: me));
      case 'admin':
        return push(AdminScreen(me: me));
      case 'premium':
        return showDialog<void>(
          context: context,
          builder: (c) => AlertDialog(
            title: const Text('प्रीमियम – जल्द आ रहा है'),
            content: const Text('विज्ञापन हटाने वाला प्रीमियम जल्द शुरू होगा। अभी ऐप में कोई विज्ञापन नहीं है।'),
            actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('ठीक है'))],
          ),
        );
      case 'logout':
        if (await confirm(context, 'लॉग आउट करें?', 'दोबारा आने के लिए OTP से लॉगिन करना होगा।')) {
          await FirebaseAuth.instance.signOut();
        }
        return;
      case 'delete':
        return _delete(context);
    }
  }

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
