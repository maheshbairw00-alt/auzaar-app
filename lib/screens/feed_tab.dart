import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'chat_screen.dart';
import 'worker_profile_screen.dart';

/// "मेरे लोग": फ़ॉलो किए लोगों की ख़बरें – कौन खाली हुआ, नया काम, नई फ़ोटो
/// embedded = true हो तो प्रोफ़ाइल के अंदर बिना AppBar के दिखता है
class FeedTab extends StatefulWidget {
  final AppUser me;
  final bool embedded;
  const FeedTab({super.key, required this.me, this.embedded = false});
  @override
  State<FeedTab> createState() => _FeedTabState();
}

class _FeedData {
  final List<AppUser> people;
  final List<Activity> items;
  _FeedData(this.people, this.items);
}

class _FeedTabState extends State<FeedTab> {
  String filter = 'all'; // all / free / job
  List<String>? lastIds;
  Future<_FeedData>? future;

  Future<_FeedData> _load(List<String> ids) async {
    final people = await Db.i.usersByIds(ids);
    final visible = people.map((u) => u.uid).toSet();
    final items = (await Db.i.feed(ids)).where((a) => visible.contains(a.uid)).toList();
    return _FeedData(people, items);
  }

  @override
  Widget build(BuildContext context) {
    final body = StreamBuilder<List<String>>(
          stream: Db.i.followingIds(),
          builder: (context, idsSnap) {
            if (!idsSnap.hasData) return const Centered('लोड हो रहा है…', loading: true);
            final ids = idsSnap.data!;
            if (ids.isEmpty) {
              return const Centered(
                  'आपने अभी किसी को फ़ॉलो नहीं किया।\n\nकिसी कारीगर की प्रोफ़ाइल खोलें और "➕ फ़ॉलो करें" दबाएँ – फिर उनकी ख़बरें यहाँ आएँगी।');
            }
            if (lastIds == null || lastIds!.join() != ids.join()) {
              lastIds = ids;
              future = _load(ids);
            }
            return FutureBuilder<_FeedData>(
              future: future,
              builder: (context, s) {
                if (s.hasError) return Centered('लोड नहीं हुआ।\n${s.error}');
                if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
                final d = s.data!;
                final byId = {for (final u in d.people) u.uid: u};
                return RefreshIndicator(
                  onRefresh: () async {
                    setState(() => future = _load(ids));
                    await future;
                  },
                  child: ListView(
                      shrinkWrap: widget.embedded,
                      physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
                      padding: const EdgeInsets.all(14),
                      children: [
                    Wrap(spacing: 8, children: [
                      for (final f in const [('all', 'सब'), ('free', '🟢 अभी खाली'), ('job', '💼 काम')])
                        ChoiceChip(
                          label: Text(f.$2),
                          selected: filter == f.$1,
                          selectedColor: kGreen,
                          labelStyle: TextStyle(color: filter == f.$1 ? Colors.white : Colors.black87),
                          onSelected: (_) => setState(() => filter = f.$1),
                        ),
                    ]),
                    const SizedBox(height: 10),
                    ..._body(d, byId),
                  ]),
                );
              },
            );
          },
        );
    if (widget.embedded) return body;
    return Scaffold(appBar: AppBar(title: const Text('👥 मेरे लोग')), body: body);
  }

  List<Widget> _body(_FeedData d, Map<String, AppUser> byId) {
    if (filter == 'free') {
      final free = d.people.where((u) => u.available && u.isWorker).toList();
      if (free.isEmpty) return [const Centered('अभी आपके लोगों में से कोई खाली नहीं है')];
      return [for (final u in free) _personCard(u)];
    }
    final items = d.items.where((a) => filter == 'all' || a.type == 'job').toList();
    if (items.isEmpty) {
      return [
        const Centered('अभी कोई नई ख़बर नहीं'),
        const SectionTitle('जिन्हें आप फ़ॉलो करते हैं'),
        for (final u in d.people) _personCard(u),
      ];
    }
    return [for (final a in items) _activityCard(a, byId[a.uid])];
  }

  Widget _personCard(AppUser u) => Card(
        elevation: 0,
        shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFFE6E6E6), width: 1.5), borderRadius: BorderRadius.circular(16)),
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Avatar(name: u.name, photo: u.photo, size: 46),
              title: Text(u.name, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(u.isWorker ? '⭐ ${categoryById(u.mainSkill).name} · ${u.address.villageName}' : u.address.villageName),
              trailing: u.isWorker ? StatusChip(u.available) : null,
              onTap: () => _open(u.uid),
            ),
            ContactButtons(
                otherUid: u.uid, user: u, onChat: () => openChat(context, widget.me, u.uid), height: 44),
          ]),
        ),
      );

  Widget _activityCard(Activity a, AppUser? u) {
    Widget? body;
    if (a.type == 'photos' && a.images.isNotEmpty) {
      body = Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Row(children: [
          for (final img in a.images.take(3))
            Expanded(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 3), child: Base64Image(img, height: 80))),
        ]),
      );
    } else if (a.type == 'available' && u != null && u.isWorker) {
      body = Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(u.skills.map((s) => categoryById(s).name).join(' · '),
            style: const TextStyle(fontSize: 13, color: Colors.black54)),
      );
    }
    final text = a.type == 'available' ? 'अब खाली हैं' : a.text;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE6E6E6), width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: () => _open(a.uid),
          child: Row(children: [
            Avatar(name: a.name, photo: u?.photo ?? a.photo, size: 44),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text.rich(TextSpan(children: [
                  TextSpan(text: u?.name ?? a.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                  TextSpan(text: ' $text'),
                ]), style: const TextStyle(fontSize: 15)),
                Text(timeAgo(a.at), style: const TextStyle(fontSize: 12, color: Colors.black45)),
              ]),
            ),
            if (u != null && u.isWorker) StatusChip(u.available),
          ]),
        ),
        if (body != null) body,
        const SizedBox(height: 10),
        ContactButtons(
            otherUid: a.uid, user: u, onChat: () => openChat(context, widget.me, a.uid), height: 44),
      ]),
    );
  }

  void _open(String uid) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: widget.me, userId: uid)));
}
