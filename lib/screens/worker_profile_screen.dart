import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'chat_screen.dart';

const kPlayLink = 'https://play.google.com/store/apps/details?id=com.auzaar.app';

Future<void> shareProfile(AppUser u) async {
  final text = 'औज़ार ऐप पर ${u.name} – ${u.isWorker ? categoryById(u.mainSkill).name : 'ग्राहक'}, '
      '${u.address.short}।\nकारीगर, मज़दूर, ठेकेदार – सब एक जगह। ऐप डाउनलोड करें: $kPlayLink';
  await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
      mode: LaunchMode.externalApplication);
}

class WorkerProfileScreen extends StatelessWidget {
  final AppUser me;
  final String userId;
  const WorkerProfileScreen({super.key, required this.me, required this.userId});

  bool get isSelf => userId == Db.i.uid;

  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
        stream: isSelf ? Stream.value(false) : Db.i.haveIBlocked(userId),
        builder: (context, blockedSnap) {
          final iBlocked = blockedSnap.data ?? false;
          return StreamBuilder<AppUser?>(
            stream: Db.i.watchUser(userId),
            builder: (context, snap) {
              if (snap.hasError) {
                return Scaffold(appBar: AppBar(), body: const Centered('ये प्रोफ़ाइल उपलब्ध नहीं है'));
              }
              if (!snap.hasData && snap.connectionState == ConnectionState.waiting) {
                return Scaffold(appBar: AppBar(), body: const Centered('लोड हो रहा है…', loading: true));
              }
              final u = snap.data;
              if (u == null || u.hiddenFrom.contains(Db.i.uid) || (u.banned && !isSelf)) {
                return Scaffold(appBar: AppBar(), body: const Centered('ये प्रोफ़ाइल उपलब्ध नहीं है'));
              }
              if (iBlocked) return _BlockedView(user: u);
              return _ProfileBody(me: me, u: u, isSelf: isSelf);
            },
          );
        },
      );
}

/// जिसे मैंने ब्लॉक किया – उसकी आईडी दिखे ताकि अनब्लॉक कर सकूँ
class _BlockedView extends StatelessWidget {
  final AppUser user;
  const _BlockedView({required this.user});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('प्रोफ़ाइल')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Avatar(name: user.name, photo: user.photo, size: 90),
              const SizedBox(height: 12),
              Text(user.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('🚫 आपने इन्हें ब्लॉक किया है', style: TextStyle(color: kRed, fontSize: 16)),
              const SizedBox(height: 20),
              OutlinedButton(
                onPressed: () async {
                  await Db.i.unblock(user.uid);
                  if (context.mounted) toast(context, 'अनब्लॉक कर दिया');
                },
                child: const Text('अनब्लॉक करें'),
              ),
            ]),
          ),
        ),
      );
}

class _ProfileBody extends StatelessWidget {
  final AppUser me, u;
  final bool isSelf;
  const _ProfileBody({required this.me, required this.u, required this.isSelf});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isSelf ? 'मेरी प्रोफ़ाइल' : (u.isWorker ? 'कारीगर की प्रोफ़ाइल' : 'प्रोफ़ाइल')),
        actions: [
          IconButton(icon: const Icon(Icons.share), onPressed: () => shareProfile(u)),
          if (!isSelf)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'report') showReportDialog(context, u);
                if (v == 'block') showBlockDialog(context, u);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'report', child: Text('🚩 रिपोर्ट करें', style: TextStyle(color: kRed))),
                PopupMenuItem(value: 'block', child: Text('🚫 ब्लॉक करें', style: TextStyle(color: kRed))),
              ],
            ),
        ],
      ),
      body: ListView(children: [
        Container(
          color: kSoft,
          padding: const EdgeInsets.fromLTRB(16, 22, 16, 18),
          child: Column(children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
              child: Avatar(name: u.name, photo: u.photo, size: 96),
            ),
            const SizedBox(height: 10),
            Text(u.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
            if (u.isWorker)
              Text('${categoryById(u.mainSkill).emoji} ${categoryById(u.mainSkill).name} · ${u.experience} साल का अनुभव',
                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.black87)),
            Text('📍 ${u.address.short}', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 10),
            Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
              if (u.isWorker) StatusChip(u.available),
              if (u.ratingCount > 0)
                Chip2('⭐ ${u.rating.toStringAsFixed(1)} (${u.ratingCount})',
                    bg: const Color(0xFFFFF4D6), fg: const Color(0xFF7A5200)),
              if (u.verified) const Chip2('✔ Verified', bg: Colors.white, fg: kDark),
            ]),
            const SizedBox(height: 8),
            Text('${u.followerCount} फ़ॉलोअर · ${u.ratingCount} रिव्यू',
                style: const TextStyle(fontSize: 14, color: Colors.black87)),
            if (!isSelf) ...[
              const SizedBox(height: 12),
              _FollowButton(userId: u.uid),
            ],
          ]),
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (!isSelf) ...[
              ContactButtons(
                otherUid: u.uid,
                user: u,
                onChat: () => openChat(context, me, u.uid),
                message: 'नमस्ते ${u.name} जी, औज़ार ऐप से आपका नंबर मिला। काम के बारे में बात करनी है।',
              ),
              _ContactInfo(u: u),
              const SizedBox(height: 12),
              const WarningBox(),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                    (u.canCall || u.canWa)
                        ? '🔒 पूरा नंबर तभी खुलता है जब आप कॉल या WhatsApp दबाते हैं'
                        : '🔒 इन्होंने नंबर नहीं जोड़ा – चैट से बात करें',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 12, color: Colors.black45)),
              ),
            ],
            if (u.isWorker) ...[
              const SectionTitle('रेट / दिहाड़ी'),
              Container(
                decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(14)),
                child: Column(children: [
                  for (final s in [u.mainSkill, ...u.skills.where((x) => x != u.mainSkill)])
                    ListTile(
                      dense: true,
                      leading: Text(categoryById(s).emoji, style: const TextStyle(fontSize: 22)),
                      title: Text(categoryById(s).name + (s == u.mainSkill ? '  ⭐' : ''),
                          style: const TextStyle(fontSize: 15)),
                      trailing: Text('₹${u.rates[s] ?? 0} रोज़',
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: kDark)),
                    ),
                ]),
              ),
            ],
            if (u.about.isNotEmpty) ...[
              const SectionTitle('इनके बारे में'),
              Text(u.about, style: const TextStyle(fontSize: 15, height: 1.5, color: Colors.black87)),
            ],
            if (u.isWorker) _Photos(userId: u.uid),
            if (u.isWorker) _Reviews(me: me, u: u, isSelf: isSelf),
            if (!isSelf) ...[
              const SizedBox(height: 14),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                TextButton(
                  onPressed: () => showReportDialog(context, u),
                  child: const Text('🚩 रिपोर्ट करें', style: TextStyle(color: kRed)),
                ),
                const Text('·'),
                TextButton(
                  onPressed: () => showBlockDialog(context, u),
                  child: const Text('🚫 ब्लॉक करें', style: TextStyle(color: kRed)),
                ),
              ]),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _FollowButton extends StatelessWidget {
  final String userId;
  const _FollowButton({required this.userId});
  @override
  Widget build(BuildContext context) => StreamBuilder<bool>(
        stream: Db.i.isFollowing(userId),
        builder: (context, s) {
          final on = s.data ?? false;
          return SizedBox(
            width: 190,
            height: 44,
            child: on
                ? OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(minimumSize: const Size(190, 44), shape: const StadiumBorder()),
                    onPressed: () => Db.i.follow(userId, false),
                    icon: const Icon(Icons.check),
                    label: const Text('फ़ॉलो किया'),
                  )
                : FilledButton.icon(
                    style: FilledButton.styleFrom(minimumSize: const Size(190, 44), shape: const StadiumBorder()),
                    onPressed: () async {
                      await Db.i.follow(userId, true);
                      if (context.mounted) toast(context, 'फ़ॉलो कर लिया – "मेरे लोग" में दिखेंगे');
                    },
                    icon: const Icon(Icons.add),
                    label: const Text('फ़ॉलो करें'),
                  ),
          );
        },
      );
}

class _Photos extends StatelessWidget {
  final String userId;
  const _Photos({required this.userId});
  @override
  Widget build(BuildContext context) => StreamBuilder<List<MapEntry<String, String>>>(
        stream: Db.i.photos(userId),
        builder: (context, s) {
          final list = s.data ?? [];
          if (list.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const SectionTitle('काम की फ़ोटो'),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: [
                for (final p in list)
                  GestureDetector(
                    onTap: () => showDialog(
                      context: context,
                      builder: (_) => Dialog(
                        insetPadding: const EdgeInsets.all(12),
                        child: InteractiveViewer(child: Base64Image(p.value)),
                      ),
                    ),
                    child: Base64Image(p.value),
                  ),
              ],
            ),
          ]);
        },
      );
}

class _Reviews extends StatelessWidget {
  final AppUser me, u;
  final bool isSelf;
  const _Reviews({required this.me, required this.u, required this.isSelf});

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SectionTitle('रिव्यू'),
        StreamBuilder<List<Review>>(
          stream: Db.i.reviews(u.uid),
          builder: (context, s) {
            final list = s.data ?? [];
            if (list.isEmpty) {
              return const Text('अभी कोई रिव्यू नहीं', style: TextStyle(color: Colors.black45));
            }
            return Column(children: [
              for (final r in list)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEEEEE)))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(r.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(width: 6),
                      Stars(r.stars.toDouble(), size: 15),
                      const Spacer(),
                      Text(timeAgo(r.at), style: const TextStyle(fontSize: 12, color: Colors.black45)),
                    ]),
                    if (r.text.isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 3), child: Text(r.text)),
                  ]),
                ),
            ]);
          },
        ),
        if (!isSelf) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () async {
              final ok = await Db.i.haveContacted(u.uid);
              if (!context.mounted) return;
              if (!ok) {
                toast(context, 'रेटिंग देने के लिए पहले ऐप से कॉल या WhatsApp करें');
                return;
              }
              showRateDialog(context, me, u);
            },
            icon: const Icon(Icons.star_rounded, color: kGold),
            label: const Text('रेटिंग दें'),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text('सिर्फ़ वही रेटिंग दे सकते हैं जिन्होंने ऐप से संपर्क किया हो',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Colors.black45)),
          ),
        ],
      ]);
}

// ───────────── रेटिंग पॉप-अप ─────────────
Future<void> showRateDialog(BuildContext context, AppUser me, AppUser u) async {
  final old = await Db.i.myReview(u.uid);
  if (!context.mounted) return;
  var stars = old?.stars ?? 0;
  final text = TextEditingController(text: old?.text ?? '');
  const labels = ['', 'बहुत खराब', 'ठीक नहीं', 'ठीक-ठाक', 'अच्छा काम', 'बहुत बढ़िया'];
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text('${u.name} को रेटिंग दें', textAlign: TextAlign.center),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 1; i <= 5; i++)
              IconButton(
                iconSize: 40,
                padding: EdgeInsets.zero,
                onPressed: () => set(() => stars = i),
                icon: Icon(i <= stars ? Icons.star_rounded : Icons.star_outline_rounded, color: kGold),
              ),
          ]),
          Text(stars == 0 ? 'स्टार चुनें' : '$stars स्टार – ${labels[stars]}'),
          const SizedBox(height: 12),
          TextField(
            controller: text,
            maxLines: 3,
            maxLength: 200,
            decoration: const InputDecoration(hintText: 'कुछ लिखना हो तो लिखें (ज़रूरी नहीं)'),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('रद्द')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
            onPressed: stars == 0
                ? null
                : () async {
                    try {
                      await Db.i.rate(u.uid, me.name, stars, text.text);
                      if (c.mounted) Navigator.pop(c);
                      if (context.mounted) toast(context, 'धन्यवाद! रेटिंग भेज दी');
                    } catch (e) {
                      if (context.mounted) toast(context, 'रेटिंग नहीं गई: $e');
                    }
                  },
            child: const Text('रेटिंग भेजें'),
          ),
        ],
      ),
    ),
  );
}

// ───────────── रिपोर्ट पॉप-अप ─────────────
const reportReasons = [
  'नंबर गलत है / बंद है',
  'फ़र्ज़ी प्रोफ़ाइल है',
  'गलत बर्ताव किया',
  'पैसे लेकर काम नहीं किया',
  'कुछ और',
];

Future<void> showReportDialog(BuildContext context, AppUser u) async {
  var reason = reportReasons.first;
  final note = TextEditingController();
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: const Text('🚩 रिपोर्ट करें', style: TextStyle(color: kRed)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('इस प्रोफ़ाइल में क्या गलत है?'),
            for (final r in reportReasons)
              RadioListTile<String>(
                contentPadding: EdgeInsets.zero,
                value: r,
                groupValue: reason,
                activeColor: kGreen,
                title: Text(r),
                onChanged: (v) => set(() => reason = v ?? reason),
              ),
            TextField(controller: note, decoration: const InputDecoration(hintText: 'और कुछ बताना हो (ज़रूरी नहीं)')),
          ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('रद्द')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed, minimumSize: const Size(120, 44)),
            onPressed: () async {
              await Db.i.report(u.uid, reason, note.text);
              if (c.mounted) Navigator.pop(c);
              if (context.mounted) toast(context, 'रिपोर्ट भेज दी। हम जाँच करेंगे।');
            },
            child: const Text('रिपोर्ट भेजें'),
          ),
        ],
      ),
    ),
  );
}

// ───────────── ब्लॉक पॉप-अप ─────────────
Future<void> showBlockDialog(BuildContext context, AppUser u) async {
  var alsoReport = true;
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        title: Text('🚫 ${u.name} को ब्लॉक करें?', style: const TextStyle(color: kRed)),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text.rich(TextSpan(children: [
            TextSpan(text: 'ब्लॉक करने के बाद इन्हें आपका '),
            TextSpan(text: 'कुछ भी नहीं दिखेगा', style: TextStyle(fontWeight: FontWeight.bold)),
            TextSpan(text: ':\n'
                '• ना आपकी आईडी, ना प्रोफ़ाइल, ना नंबर\n'
                '• सर्च, लिस्ट, फ़ीड, काम – कहीं नहीं\n'
                '• ये आपको ऐप से कॉल / WhatsApp नहीं कर पाएँगे\n'
                '• ये आपको रेटिंग या फ़ॉलो भी नहीं कर पाएँगे'),
          ]), style: TextStyle(height: 1.5)),
          const SizedBox(height: 8),
          const Text('आपको "ब्लॉक किए लोग" में इनकी आईडी दिखेगी – वहीं से कभी भी अनब्लॉक कर सकते हैं। इन्हें पता नहीं चलेगा।',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 4),
          const Text('ध्यान दें: अगर इन्होंने पहले आपका नंबर अपने फ़ोन में सेव कर लिया है, तो फ़ोन की ब्लॉक सेटिंग से भी ब्लॉक करें।',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: alsoReport,
            activeColor: kGreen,
            title: const Text('साथ में रिपोर्ट भी करें'),
            onChanged: (v) => set(() => alsoReport = v ?? false),
          ),
        ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('रद्द')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kRed, minimumSize: const Size(120, 44)),
            onPressed: () async {
              try {
                await Db.i.block(u);
                if (alsoReport) await Db.i.report(u.uid, 'ब्लॉक किया', '');
                if (c.mounted) Navigator.pop(c);
                if (context.mounted) toast(context, '${u.name} को ब्लॉक कर दिया');
              } catch (e) {
                if (context.mounted) toast(context, 'ब्लॉक नहीं हुआ: $e');
              }
            },
            child: const Text('ब्लॉक करें'),
          ),
        ],
      ),
    ),
  );
}


/// "संपर्क": जो नंबर/ईमेल उस आदमी ने जोड़े हैं (नंबर आधा छुपा हो सकता है)
class _ContactInfo extends StatelessWidget {
  final AppUser u;
  const _ContactInfo({required this.u});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      if (u.contactSet && u.hasCall && u.callShown.isNotEmpty)
        ListTile(
          dense: true,
          leading: const Icon(Icons.call, color: kGreen),
          title: const Text('कॉल'),
          subtitle: Text(u.callShown),
          trailing: TextButton(
              onPressed: () => contactUser(context, u.uid, whatsapp: false), child: const Text('कॉल करें')),
        ),
      if (u.contactSet && u.hasWa && u.waShown.isNotEmpty)
        ListTile(
          dense: true,
          leading: const Icon(Icons.chat, color: Color(0xFF128C3E)),
          title: const Text('WhatsApp'),
          subtitle: Text(u.waShown),
          trailing: TextButton(
              onPressed: () => contactUser(context, u.uid, whatsapp: true), child: const Text('खोलें')),
        ),
      if (u.canMail)
        ListTile(
          dense: true,
          leading: const Icon(Icons.mail_outline, color: kGreen),
          title: const Text('बिज़नेस ईमेल'),
          trailing: TextButton(onPressed: () => emailUser(context, u.uid), child: const Text('ईमेल भेजें')),
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const SectionTitle('संपर्क'),
      Container(
        decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(14)),
        child: Column(children: rows),
      ),
    ]);
  }
}
