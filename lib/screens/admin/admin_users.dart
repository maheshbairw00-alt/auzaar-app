import 'package:flutter/material.dart';

import '../../data/categories.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../services/app_config.dart';
import '../../widgets/common.dart';

/// लिस्ट की एक लाइन – किसी भी आदमी के लिए
class AdminUserTile extends StatelessWidget {
  final AppUser u;
  final Widget? trailing;
  const AdminUserTile(this.u, {super.key, this.trailing});

  @override
  Widget build(BuildContext context) {
    final tags = <String>[
      if (u.banned) '🚫 बैन',
      if (u.verified) '✔ वेरिफ़ाइड',
      if (u.reportCount > 0) '🚩 ${u.reportCount}',
      if (u.ratingCount > 0) '⭐ ${u.rating.toStringAsFixed(1)} (${u.ratingCount})',
    ];
    return ListTile(
      leading: Avatar(name: u.name, photo: u.photo, size: 44),
      title: Text(u.name.isEmpty ? '(बिना नाम)' : u.name, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text([
        u.isWorker ? categoryById(u.mainSkill).name : 'ग्राहक',
        if (u.address.villageName.isNotEmpty) u.address.short,
        ...tags,
      ].join(' · ')),
      trailing: trailing ?? const Icon(Icons.chevron_right),
      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => AdminUserScreen(uid: u.uid))),
    );
  }
}

/// किसी एक आदमी के सारे एडमिन बटन
class AdminUserScreen extends StatelessWidget {
  final String uid;
  const AdminUserScreen({super.key, required this.uid});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('आदमी की जानकारी')),
        body: StreamBuilder<AppUser?>(
          stream: AdminDb.i.userStream(uid),
          builder: (context, snap) {
            if (!snap.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final u = snap.data;
            if (u == null) return const Centered('ये अकाउंट अब नहीं है (डिलीट हो चुका)');
            return ListView(padding: const EdgeInsets.all(16), children: [
              Center(child: Avatar(name: u.name, photo: u.photo, size: 90)),
              const SizedBox(height: 8),
              Center(
                  child: Text(u.name, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold))),
              Center(child: Text(u.isWorker ? '🔨 कारीगर · ⭐ ${categoryById(u.mainSkill).name}' : '🙋 ग्राहक')),
              Center(child: Text('📍 ${u.address.full}', textAlign: TextAlign.center)),
              const SizedBox(height: 4),
              FutureBuilder<String>(
                future: AdminDb.i.phoneOf(u.uid),
                builder: (_, p) => Center(
                    child: SelectableText('📞 ${p.data ?? '…'}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
              ),
              Center(
                  child: SelectableText('ID: ${u.uid}', style: const TextStyle(fontSize: 11, color: Colors.black45))),
              const SizedBox(height: 10),
              Wrap(alignment: WrapAlignment.center, spacing: 6, runSpacing: 6, children: [
                if (u.banned) const Chip2('🚫 बैन है', bg: Color(0xFFFFEBEE), fg: kRed),
                if (u.verified) const Chip2('✔ वेरिफ़ाइड', bg: kSoft, fg: kDark),
                Chip2('🚩 रिपोर्ट ${u.reportCount}'),
                Chip2('⭐ ${u.rating.toStringAsFixed(1)} (${u.ratingCount})'),
                Chip2('👥 फ़ॉलोअर ${u.followerCount}'),
                if (u.createdAt != null) Chip2('जुड़े: ${timeAgo(u.createdAt)}'),
              ]),
              if (u.about.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(u.about),
              ],
              const Divider(height: 32),
              if (u.isWorker)
                SwitchListTile(
                  value: u.verified,
                  activeColor: kGreen,
                  title: const Text('✔ वेरिफ़ाइड कारीगर'),
                  subtitle: const Text('नाम के आगे टिक; रिपोर्ट से अपने-आप नहीं छिपेगा'),
                  onChanged: (v) => AdminDb.i.setVerified(u.uid, v),
                ),
              if (u.reportCount > 0)
                ListTile(
                  leading: const Icon(Icons.flag, color: kGold),
                  title: Text('रिपोर्ट देखें (${u.reportCount})'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => UserReportsScreen(user: u))),
                ),
              ListTile(
                leading: const Icon(Icons.star_outline, color: kGold),
                title: const Text('रिव्यू देखें / फ़र्ज़ी हटाएँ'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () =>
                    Navigator.push(context, MaterialPageRoute(builder: (_) => UserReviewsScreen(user: u))),
              ),
              if (u.photo.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.no_photography_outlined, color: kRed),
                  title: const Text('प्रोफ़ाइल फ़ोटो हटाएँ'),
                  onTap: () async {
                    if (await confirm(context, 'फ़ोटो हटाएँ?', 'इनकी प्रोफ़ाइल फ़ोटो मिट जाएगी।',
                        yes: 'हटाएँ', color: kRed)) {
                      await AdminDb.i.removeAvatar(u.uid);
                      if (context.mounted) toast(context, 'फ़ोटो हटा दी');
                    }
                  },
                ),
              const SizedBox(height: 12),
              if (!u.banned)
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: kRed, minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.block),
                  label: const Text('बैन करें'),
                  onPressed: () async {
                    if (await confirm(context, '${u.name} को बैन करें?',
                        'ये ऐप में लॉगिन नहीं कर पाएँगे और इनकी प्रोफ़ाइल, काम की पोस्ट किसी को नहीं दिखेंगी। बाद में हटा सकते हैं।',
                        yes: 'बैन करें', color: kRed)) {
                      await AdminDb.i.setBanned(u.uid, true);
                      if (context.mounted) toast(context, 'बैन कर दिया');
                    }
                  },
                )
              else
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.lock_open),
                  label: const Text('बैन हटाएँ'),
                  onPressed: () async {
                    await AdminDb.i.setBanned(u.uid, false);
                    if (context.mounted) toast(context, 'बैन हटा दिया');
                  },
                ),
              if (isOwner && !u.banned) ...[
                const SizedBox(height: 10),
                _MakeAdminButton(user: u),
              ],
            ]);
          },
        ),
      );
}

class _MakeAdminButton extends StatelessWidget {
  final AppUser user;
  const _MakeAdminButton({required this.user});
  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
        future: AdminDb.i.isAdminUid(user.uid),
        builder: (context, s) {
          if (s.data == null) return const SizedBox();
          final isA = s.data!;
          return OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
            icon: Icon(isA ? Icons.remove_moderator_outlined : Icons.add_moderator_outlined),
            label: Text(isA ? 'एडमिन / हेल्पर से हटाएँ' : 'एडमिन / हेल्पर बनाएँ'),
            onPressed: () async {
              if (isA) {
                await AdminDb.i.removeAdmin(user.uid);
                if (context.mounted) toast(context, 'हेल्पर से हटा दिया');
              } else {
                if (!await confirm(context, '${user.name} को हेल्पर बनाएँ?',
                    'इन्हें भी एडमिन पैनल मिल जाएगा: शिकायत, रिपोर्ट, बैन, फ़ोटो जाँच, घोषणा। (दूसरे एडमिन सिर्फ़ आप बना सकते हैं)')) {
                  return;
                }
                await AdminDb.i.addAdmin(user, await AdminDb.i.phoneOf(user.uid));
                if (context.mounted) toast(context, 'हेल्पर बना दिया – उन्हें ऐप दोबारा खोलना होगा');
              }
              if (context.mounted) Navigator.pop(context);
            },
          );
        },
      );
}

/// एक आदमी पर आई सारी रिपोर्ट
class UserReportsScreen extends StatelessWidget {
  final AppUser user;
  const UserReportsScreen({super.key, required this.user});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${user.name} – रिपोर्ट')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: AdminDb.i.reportsFor(user.uid),
          builder: (context, snap) {
            if (!snap.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final l = snap.data!;
            return ListView(padding: const EdgeInsets.all(12), children: [
              if (l.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('कोई रिपोर्ट नहीं मिली')),
              for (final r in l)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.flag, color: kGold),
                    title: Text((r['reason'] ?? '').toString()),
                    subtitle: Text([
                      if ((r['note'] ?? '').toString().isNotEmpty) r['note'].toString(),
                      'रिपोर्ट करने वाला: ${r['byUid']}',
                    ].join('\n')),
                  ),
                ),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kGreen, minimumSize: const Size.fromHeight(50)),
                icon: const Icon(Icons.check),
                label: const Text('जाँच हो गई – सब ठीक, प्रोफ़ाइल वापस दिखाओ'),
                onPressed: () async {
                  await AdminDb.i.clearReports(user.uid);
                  if (context.mounted) {
                    toast(context, 'रिपोर्ट हटा दीं');
                    Navigator.pop(context);
                  }
                },
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: kRed, minimumSize: const Size.fromHeight(50)),
                icon: const Icon(Icons.block),
                label: const Text('बैन करें'),
                onPressed: () async {
                  if (await confirm(context, 'बैन करें?', '${user.name} ऐप इस्तेमाल नहीं कर पाएँगे।',
                      yes: 'बैन करें', color: kRed)) {
                    await AdminDb.i.setBanned(user.uid, true);
                    if (context.mounted) {
                      toast(context, 'बैन कर दिया');
                      Navigator.pop(context);
                    }
                  }
                },
              ),
            ]);
          },
        ),
      );
}

/// रिव्यू – फ़र्ज़ी हटाओ
class UserReviewsScreen extends StatefulWidget {
  final AppUser user;
  const UserReviewsScreen({super.key, required this.user});
  @override
  State<UserReviewsScreen> createState() => _UserReviewsScreenState();
}

class _UserReviewsScreenState extends State<UserReviewsScreen> {
  late Future<List<Review>> _f = AdminDb.i.reviewsOf(widget.user.uid);

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('${widget.user.name} – रिव्यू')),
        body: FutureBuilder<List<Review>>(
          future: _f,
          builder: (context, snap) {
            if (!snap.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final l = snap.data!;
            if (l.isEmpty) return const Centered('अभी कोई रिव्यू नहीं');
            return ListView(children: [
              for (final r in l)
                ListTile(
                  leading: Stars(r.stars.toDouble()),
                  title: Text(r.name),
                  subtitle: Text('${r.text.isEmpty ? '(बिना लिखे)' : r.text}\n${timeAgo(r.at)}'),
                  isThreeLine: true,
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: kRed),
                    onPressed: () async {
                      if (!await confirm(context, 'ये रिव्यू हटाएँ?', 'रेटिंग की गिनती भी ठीक हो जाएगी।',
                          yes: 'हटाएँ', color: kRed)) {
                        return;
                      }
                      await AdminDb.i.deleteReview(widget.user.uid, r);
                      setState(() => _f = AdminDb.i.reviewsOf(widget.user.uid));
                    },
                  ),
                ),
            ]);
          },
        ),
      );
}

/// नाम से खोजें + सबसे नए लोग
class UserSearchScreen extends StatefulWidget {
  const UserSearchScreen({super.key});
  @override
  State<UserSearchScreen> createState() => _UserSearchScreenState();
}

class _UserSearchScreenState extends State<UserSearchScreen> {
  final _c = TextEditingController();
  Future<List<AppUser>>? _res;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('लोग खोजें')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _c,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'नाम का शुरू का हिस्सा लिखें',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.arrow_forward),
                  onPressed: () => setState(() => _res = AdminDb.i.searchUsers(_c.text)),
                ),
              ),
              onSubmitted: (t) => setState(() => _res = AdminDb.i.searchUsers(t)),
            ),
          ),
          Expanded(
            child: _res == null
                ? StreamBuilder<List<AppUser>>(
                    stream: AdminDb.i.newestUsers(),
                    builder: (context, s) {
                      if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
                      return ListView(children: [
                        const Padding(
                            padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
                            child: Text('सबसे नए जुड़े लोग', style: TextStyle(fontWeight: FontWeight.bold))),
                        for (final u in s.data!) AdminUserTile(u),
                      ]);
                    },
                  )
                : FutureBuilder<List<AppUser>>(
                    future: _res,
                    builder: (context, s) {
                      if (!s.hasData) return const Centered('खोज रहे हैं…', loading: true);
                      if (s.data!.isEmpty) return const Centered('इस नाम से कोई नहीं मिला');
                      return ListView(children: [for (final u in s.data!) AdminUserTile(u)]);
                    },
                  ),
          ),
        ]),
      );
}

class BannedUsersScreen extends StatelessWidget {
  const BannedUsersScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('बैन किए लोग')),
        body: StreamBuilder<List<AppUser>>(
          stream: AdminDb.i.bannedUsers(),
          builder: (context, s) {
            if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
            if (s.data!.isEmpty) return const Centered('कोई बैन नहीं है 👍');
            return ListView(children: [
              for (final u in s.data!)
                AdminUserTile(u,
                    trailing: TextButton(
                      onPressed: () => AdminDb.i.setBanned(u.uid, false),
                      child: const Text('बैन हटाएँ'),
                    )),
            ]);
          },
        ),
      );
}

/// वेरिफ़ाई: कारीगर जो अभी वेरिफ़ाई नहीं (सबसे ज़्यादा रिव्यू वाले ऊपर)
class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key});
  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  late Future<List<AppUser>> _f = AdminDb.i.unverifiedWorkers();
  final _done = <String>{};

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('वेरिफ़ाई करें')),
        body: FutureBuilder<List<AppUser>>(
          future: _f,
          builder: (context, s) {
            if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
            if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final l = s.data!;
            if (l.isEmpty) return const Centered('सब कारीगर वेरिफ़ाई हो चुके 👍');
            return RefreshIndicator(
              onRefresh: () async => setState(() => _f = AdminDb.i.unverifiedWorkers()),
              child: ListView(children: [
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                      'जिन्हें आप जानते हैं या जिनका काम अच्छा है, उन्हें ✔ टिक दें। पहले आदमी पर दबाकर पूरी जानकारी देख सकते हैं।',
                      style: TextStyle(color: Colors.black54)),
                ),
                for (final u in l)
                  AdminUserTile(u,
                      trailing: _done.contains(u.uid)
                          ? const Icon(Icons.verified, color: kGreen)
                          : FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: kGreen),
                              onPressed: () async {
                                await AdminDb.i.setVerified(u.uid, true);
                                setState(() => _done.add(u.uid));
                              },
                              child: const Text('✔ टिक'),
                            )),
              ]),
            );
          },
        ),
      );
}

/// दूसरे एडमिन / हेल्पर – सिर्फ़ मालिक
class AdminsScreen extends StatelessWidget {
  const AdminsScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('एडमिन / हेल्पर')),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: AdminDb.i.admins(),
          builder: (context, s) {
            final l = s.data ?? [];
            return ListView(padding: const EdgeInsets.all(12), children: [
              const Card(
                color: kSoft,
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Text(
                      'नया हेल्पर बनाने के लिए: "लोग खोजें" में उस आदमी को खोलें → नीचे "एडमिन / हेल्पर बनाएँ"।\n\nहेल्पर शिकायत, रिपोर्ट, बैन, फ़ोटो जाँच और घोषणा कर सकते हैं, पर दूसरे एडमिन नहीं बना सकते।'),
                ),
              ),
              const SizedBox(height: 8),
              const ListTile(
                leading: Icon(Icons.workspace_premium, color: kGold),
                title: Text('आप (मालिक)'),
                subtitle: Text('हमेशा एडमिन'),
              ),
              if (s.hasData && l.isEmpty)
                const Padding(padding: EdgeInsets.all(16), child: Text('अभी कोई हेल्पर नहीं')),
              for (final a in l)
                ListTile(
                  leading: const Icon(Icons.shield_outlined, color: kGreen),
                  title: Text((a['name'] ?? '').toString()),
                  subtitle: Text((a['phone'] ?? '').toString()),
                  trailing: IconButton(
                    icon: const Icon(Icons.remove_circle_outline, color: kRed),
                    onPressed: () async {
                      if (await confirm(context, 'हेल्पर से हटाएँ?', '${a['name']} को एडमिन पैनल नहीं मिलेगा।',
                          yes: 'हटाएँ', color: kRed)) {
                        await AdminDb.i.removeAdmin(a['uid'] as String);
                      }
                    },
                  ),
                ),
            ]);
          },
        ),
      );
}
