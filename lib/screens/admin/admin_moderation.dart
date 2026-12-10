import 'package:flutter/material.dart';

import '../../data/categories.dart';
import '../../data/districts.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../widgets/common.dart';
import 'admin_users.dart';

// ───────────── शिकायतें ─────────────

class ComplaintsAdminScreen extends StatefulWidget {
  const ComplaintsAdminScreen({super.key});
  @override
  State<ComplaintsAdminScreen> createState() => _ComplaintsAdminScreenState();
}

class _ComplaintsAdminScreenState extends State<ComplaintsAdminScreen> {
  bool _openOnly = true;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('शिकायतें')),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.all(10),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: true, label: Text('खुली')),
                ButtonSegment(value: false, label: Text('सब')),
              ],
              selected: {_openOnly},
              onSelectionChanged: (s) => setState(() => _openOnly = s.first),
            ),
          ),
          Expanded(
            child: StreamBuilder<List<AdminComplaint>>(
              stream: AdminDb.i.complaints(openOnly: _openOnly),
              builder: (context, s) {
                if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
                if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
                if (s.data!.isEmpty) return const Centered('कोई शिकायत नहीं 👍');
                return ListView(children: [for (final c in s.data!) _tile(c)]);
              },
            ),
          ),
        ]),
      );

  Widget _tile(AdminComplaint c) => Card(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(c.topic, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16))),
              Chip2(c.status == 'open' ? '🟠 खुली' : (c.status == 'replied' ? '💬 जवाब दिया' : '✅ बंद')),
            ]),
            const SizedBox(height: 4),
            Text('${c.name} · ${c.phone} · ${timeAgo(c.at)}', style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 8),
            Text(c.text),
            if (c.image.isNotEmpty) ...[
              const SizedBox(height: 8),
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Base64Image(c.image, height: 180)),
            ],
            if (c.reply.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(10)),
                child: Text('आपका जवाब: ${c.reply}'),
              ),
            ],
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: kGreen),
                icon: const Icon(Icons.reply, size: 18),
                label: const Text('जवाब दें'),
                onPressed: () => _reply(c),
              ),
              if (c.uid.isNotEmpty)
                OutlinedButton(
                  onPressed: () =>
                      Navigator.push(context, MaterialPageRoute(builder: (_) => AdminUserScreen(uid: c.uid))),
                  child: const Text('आदमी देखें'),
                ),
              if (c.status == 'open')
                TextButton(
                  onPressed: () => AdminDb.i.replyComplaint(c.id, c.reply),
                  child: const Text('बंद करें'),
                ),
            ]),
          ]),
        ),
      );

  Future<void> _reply(AdminComplaint c) async {
    final t = TextEditingController(text: c.reply);
    var close = true;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('जवाब लिखें'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: t, maxLines: 4, maxLength: 500, decoration: const InputDecoration(hintText: 'जवाब…')),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: close,
              title: const Text('शिकायत बंद कर दें'),
              onChanged: (v) => set(() => close = v ?? true),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('रद्द')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('भेजें')),
          ],
        ),
      ),
    );
    if (ok == true && t.text.trim().isNotEmpty) {
      await AdminDb.i.replyComplaint(c.id, t.text, close: close);
      if (mounted) toast(context, 'जवाब भेज दिया – उन्हें "मदद" में दिखेगा');
    }
  }
}

// ───────────── रिपोर्ट हुई प्रोफ़ाइल ─────────────

class ReportsAdminScreen extends StatelessWidget {
  const ReportsAdminScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('रिपोर्ट हुई प्रोफ़ाइल')),
        body: StreamBuilder<List<AppUser>>(
          stream: AdminDb.i.reportedUsers(),
          builder: (context, s) {
            if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
            if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
            if (s.data!.isEmpty) return const Centered('कोई रिपोर्ट नहीं 👍');
            return ListView(children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('3 या ज़्यादा रिपोर्ट वाली प्रोफ़ाइल अपने-आप छिप जाती है (वेरिफ़ाइड को छोड़कर)। जाँच करके वापस लाएँ या बैन करें।',
                    style: TextStyle(color: Colors.black54)),
              ),
              for (final u in s.data!)
                AdminUserTile(u,
                    trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Text('🚩 ${u.reportCount}', style: const TextStyle(fontWeight: FontWeight.bold, color: kRed)),
                      if (u.underReview) const Text('छिपी', style: TextStyle(fontSize: 11)),
                    ])),
            ]);
          },
        ),
      );
}

// ───────────── फ़ोटो जाँच ─────────────

class PhotoReviewScreen extends StatelessWidget {
  const PhotoReviewScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('फ़ोटो जाँच')),
        body: StreamBuilder<List<Map<String, dynamic>>>(
          stream: AdminDb.i.photoQueue(),
          builder: (context, s) {
            if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
            if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final l = s.data!;
            if (l.isEmpty) return const Centered('सब फ़ोटो देख ली गईं 👍');
            return Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
                child: Row(children: [
                  const Expanded(child: Text('गलत / गंदी फ़ोटो को "हटाएँ" दबाएँ। बाकी सब "ठीक है"।')),
                  TextButton(
                    onPressed: () async {
                      if (await confirm(context, 'सब ठीक हैं?', 'इस पेज की सारी ${l.length} फ़ोटो ठीक मान ली जाएँगी।')) {
                        await AdminDb.i.approveAllPhotos([for (final p in l) p['id'] as String]);
                      }
                    },
                    child: const Text('सब ठीक'),
                  ),
                ]),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.all(10),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: .72),
                  itemCount: l.length,
                  itemBuilder: (context, k) {
                    final p = l[k];
                    final at = p['at'];
                    return Card(
                      clipBehavior: Clip.antiAlias,
                      margin: EdgeInsets.zero,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => showDialog(
                                context: context,
                                builder: (_) => Dialog(child: Base64Image((p['data'] ?? '') as String, height: 420))),
                            child: Base64Image((p['data'] ?? '') as String, height: 150),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
                          child: Text(
                            '${p['name'] ?? ''}${p['photoId'] == 'avatar' ? ' · प्रोफ़ाइल' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Text(at is DateTime ? timeAgo(at) : timeAgo(_ts(at)),
                              style: const TextStyle(fontSize: 11, color: Colors.black45)),
                        ),
                        Row(children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => AdminDb.i.approvePhoto(p['id'] as String),
                              child: const Text('✔ ठीक'),
                            ),
                          ),
                          Expanded(
                            child: TextButton(
                              style: TextButton.styleFrom(foregroundColor: kRed),
                              onPressed: () async {
                                if (await confirm(context, 'फ़ोटो हटाएँ?', 'ये फ़ोटो प्रोफ़ाइल और फ़ीड से मिट जाएगी।',
                                    yes: 'हटाएँ', color: kRed)) {
                                  await AdminDb.i.removePhoto(p);
                                  if (context.mounted) toast(context, 'हटा दी');
                                }
                              },
                              child: const Text('✖ हटाएँ'),
                            ),
                          ),
                        ]),
                      ]),
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      );
}

DateTime? _ts(dynamic v) {
  try {
    return v == null ? null : (v as dynamic).toDate() as DateTime;
  } catch (_) {
    return null;
  }
}

// ───────────── काम की पोस्ट ─────────────

class JobsAdminScreen extends StatelessWidget {
  const JobsAdminScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('काम की पोस्ट')),
        body: StreamBuilder<List<JobPost>>(
          stream: AdminDb.i.recentJobs(),
          builder: (context, s) {
            if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
            if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
            if (s.data!.isEmpty) return const Centered('अभी कोई पोस्ट नहीं');
            return ListView(children: [
              for (final j in s.data!)
                Card(
                  margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                  child: ListTile(
                    title: Text('${categoryById(j.category).emoji} ${j.title}',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text([
                      j.ownerName,
                      j.address.short,
                      if (j.rate > 0) '₹${j.rate}/दिन',
                      j.isOpen ? '🟢 खुला' : '⚪ बंद',
                      timeAgo(j.createdAt),
                      if (j.details.isNotEmpty) '\n${j.details}',
                    ].join(' · ')),
                    isThreeLine: j.details.isNotEmpty,
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => AdminUserScreen(uid: j.ownerUid))),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: kRed),
                      onPressed: () async {
                        if (await confirm(context, 'ये पोस्ट हटाएँ?', '"${j.title}" सबके लिए मिट जाएगी।',
                            yes: 'हटाएँ', color: kRed)) {
                          await AdminDb.i.deleteJob(j.id);
                          if (context.mounted) toast(context, 'पोस्ट हटा दी');
                        }
                      },
                    ),
                  ),
                ),
              const SizedBox(height: 20),
            ]);
          },
        ),
      );
}

// ───────────── तहसील / गाँव ─────────────

class PlacesAdminScreen extends StatelessWidget {
  const PlacesAdminScreen({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('नई तहसील / गाँव'),
            bottom: const TabBar(tabs: [Tab(text: 'गाँव'), Tab(text: 'तहसील')]),
          ),
          body: const TabBarView(children: [_PlaceList('villages'), _PlaceList('tehsils')]),
        ),
      );
}

class _PlaceList extends StatelessWidget {
  final String coll;
  const _PlaceList(this.coll);

  String _where(Map<String, dynamic> p) {
    final d = districts.where((x) => x.id == p['districtId']).map((x) => x.name).join();
    final t = (p['tehsilId'] ?? '').toString();
    final tName = t.contains('__') ? t.split('__').last : '';
    return [d, if (coll == 'villages' && tName.isNotEmpty) tName].join(' › ');
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<Map<String, dynamic>>>(
        stream: AdminDb.i.recentPlaces(coll),
        builder: (context, s) {
          if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
          if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
          if (s.data!.isEmpty) return const Centered('अभी कुछ नहीं जोड़ा गया');
          return ListView(children: [
            for (final p in s.data!)
              ListTile(
                title: Text((p['name'] ?? '').toString(), style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${_where(p)} · ${timeAgo(_ts(p['createdAt']))}'),
                trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () async {
                      final t = TextEditingController(text: (p['name'] ?? '').toString());
                      final ok = await showDialog<bool>(
                        context: context,
                        builder: (d) => AlertDialog(
                          title: const Text('सही नाम लिखें'),
                          content: TextField(controller: t, maxLength: 40, autofocus: true),
                          actions: [
                            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('रद्द')),
                            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('सेव')),
                          ],
                        ),
                      );
                      if (ok == true && t.text.trim().length >= 2) {
                        await AdminDb.i.renamePlace(coll, p['id'] as String, t.text);
                        if (context.mounted) {
                          toast(context, 'नाम बदल दिया (पहले से चुने लोगों की प्रोफ़ाइल में पुराना नाम रहेगा)');
                        }
                      }
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: kRed),
                    onPressed: () async {
                      if (await confirm(context, 'हटाएँ?',
                          '"${p['name']}" लिस्ट से हट जाएगा। जिन्होंने इसे चुन रखा है उनकी प्रोफ़ाइल नहीं बदलेगी।',
                          yes: 'हटाएँ', color: kRed)) {
                        await AdminDb.i.deletePlace(coll, p['id'] as String);
                      }
                    },
                  ),
                ]),
              ),
          ]);
        },
      );
}

// ───────────── जगह वार गिनती ─────────────

class RegionStatsScreen extends StatefulWidget {
  const RegionStatsScreen({super.key});
  @override
  State<RegionStatsScreen> createState() => _RegionStatsScreenState();
}

class _RegionStatsScreenState extends State<RegionStatsScreen> {
  late final Future<List<Map<String, dynamic>>> _f = AdminDb.i.districtCounts();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('जगह वार गिनती')),
        body: FutureBuilder<List<Map<String, dynamic>>>(
          future: _f,
          builder: (context, s) {
            if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
            if (!s.hasData) return const Centered('41 ज़िले गिन रहे हैं…', loading: true);
            final l = s.data!;
            final max = l.fold<int>(1, (m, e) => (e['users'] as int) > m ? e['users'] as int : m);
            return ListView(children: [
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text('ज़िले पर दबाएँ → वहाँ की तहसीलें और कौन सा काम कम है।',
                    style: TextStyle(color: Colors.black54)),
              ),
              for (final d in l)
                ListTile(
                  title: Row(children: [
                    Expanded(child: Text(d['name'] as String, style: const TextStyle(fontWeight: FontWeight.w600))),
                    Text('${_n(d['users'])} लोग · ${_n(d['workers'])} कारीगर',
                        style: const TextStyle(fontSize: 13)),
                  ]),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: LinearProgressIndicator(
                      value: (d['users'] as int) <= 0 ? 0 : (d['users'] as int) / max,
                      minHeight: 6,
                      color: kGreen,
                      backgroundColor: kSoft,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => DistrictStatsScreen(id: d['id'] as String, name: d['name'] as String))),
                ),
              const SizedBox(height: 20),
            ]);
          },
        ),
      );
}

String _n(dynamic v) => (v is int && v >= 0) ? '$v' : '–';

class DistrictStatsScreen extends StatelessWidget {
  final String id, name;
  const DistrictStatsScreen({super.key, required this.id, required this.name});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text(name),
            bottom: const TabBar(tabs: [Tab(text: 'काम वार कारीगर'), Tab(text: 'तहसील वार लोग')]),
          ),
          body: TabBarView(children: [
            FutureBuilder<List<MapEntry<Category, int>>>(
              future: AdminDb.i.categoryCounts(id),
              builder: (context, s) {
                if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
                if (!s.hasData) return const Centered('गिन रहे हैं…', loading: true);
                return ListView(children: [
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text('सबसे कम वाले ऊपर – यहाँ इन कामों के कारीगर जोड़ने की ज़रूरत है।',
                        style: TextStyle(color: Colors.black54)),
                  ),
                  for (final e in s.data!)
                    ListTile(
                      dense: true,
                      leading: Text(e.key.emoji, style: const TextStyle(fontSize: 22)),
                      title: Text(e.key.name),
                      trailing: Text(_n(e.value),
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16, color: e.value == 0 ? kRed : kDark)),
                    ),
                ]);
              },
            ),
            FutureBuilder<List<MapEntry<String, int>>>(
              future: AdminDb.i.tehsilCounts(id),
              builder: (context, s) {
                if (s.hasError) return Centered('लोड नहीं हुआ: ${s.error}');
                if (!s.hasData) return const Centered('गिन रहे हैं…', loading: true);
                if (s.data!.isEmpty) return const Centered('इस ज़िले में अभी कोई तहसील नहीं जुड़ी');
                return ListView(children: [
                  for (final e in s.data!)
                    ListTile(
                      title: Text(e.key),
                      trailing: Text(_n(e.value), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                ]);
              },
            ),
          ]),
        ),
      );
}
