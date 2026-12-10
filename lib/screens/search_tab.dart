import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'worker_list_screen.dart';
import 'worker_profile_screen.dart';

/// होम: सर्च, मेरे लोग, सेक्शन (हर सेक्शन में 4 + "सब देखें")
class SearchTab extends StatefulWidget {
  final AppUser me;
  final VoidCallback openFeed;
  const SearchTab({super.key, required this.me, required this.openFeed});
  @override
  State<SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends State<SearchTab> {
  final q = TextEditingController();
  String query = '';

  void openCategory(Category c) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => WorkerListScreen(me: widget.me, category: c)));

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final results = searchCategories(query);
    return Scaffold(
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Container(
            color: kGreen,
            padding: EdgeInsets.fromLTRB(18, MediaQuery.of(context).padding.top + 16, 18, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('नमस्ते, ${me.name.split(' ').first} जी 🙏',
                  style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              Text('📍 ${me.address.short}', style: const TextStyle(color: Colors.white, fontSize: 14)),
              const SizedBox(height: 12),
              TextField(
                controller: q,
                onChanged: (v) => setState(() => query = v),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: Colors.white,
                  hintText: 'कारीगर या काम खोजें… (जैसे टेंट, ड्राइवर)',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            q.clear();
                            query = '';
                          }),
                        ),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
            ]),
          ),
        ),
        if (query.trim().isNotEmpty)
          SliverList.list(children: [
            if (results.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Text('ऐसा कोई काम नहीं मिला। "अन्य" में देखें।', textAlign: TextAlign.center),
              ),
            for (final c in results)
              ListTile(
                leading: Text(c.emoji, style: const TextStyle(fontSize: 28)),
                title: Text(c.name, style: const TextStyle(fontSize: 17)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openCategory(c),
              ),
          ])
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 20),
            sliver: SliverList.list(children: [
              _MyPeopleRow(me: me, openFeed: widget.openFeed),
              for (final s in sections) ...[
                SectionTitle(
                  '${s.emoji} ${s.name}',
                  trailing: s.items.length > 4
                      ? InkWell(
                          onTap: () => Navigator.push(
                              context, MaterialPageRoute(builder: (_) => SectionScreen(me: me, section: s))),
                          child: Text('सब देखें (${s.items.length}) ›',
                              style: const TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
                        )
                      : null,
                ),
                _grid(s.items.take(4).toList()),
              ],
            ]),
          ),
      ]),
    );
  }

  Widget _grid(List<Category> items) => GridView.count(
        crossAxisCount: 4,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 7,
        childAspectRatio: .82,
        children: [for (final c in items) CategoryTile(c, onTap: () => openCategory(c))],
      );
}

/// होम पर ऊपर "👥 मेरे लोग" – फ़ॉलो किए लोगों की गोल फ़ोटो
class _MyPeopleRow extends StatelessWidget {
  final AppUser me;
  final VoidCallback openFeed;
  const _MyPeopleRow({required this.me, required this.openFeed});

  @override
  Widget build(BuildContext context) => StreamBuilder<List<String>>(
        stream: Db.i.followingIds(),
        builder: (context, snap) {
          final ids = snap.data ?? [];
          if (ids.isEmpty) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SectionTitle('👥 मेरे लोग',
                trailing: InkWell(
                  onTap: openFeed,
                  child: const Text('सब देखें ›', style: TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
                )),
            FutureBuilder<List<AppUser>>(
              future: Db.i.usersByIds(ids.take(15).toList()),
              builder: (context, us) {
                final list = us.data ?? [];
                return SizedBox(
                  height: 86,
                  child: ListView(scrollDirection: Axis.horizontal, children: [
                    for (final u in list)
                      InkWell(
                        onTap: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: me, userId: u.uid))),
                        child: SizedBox(
                          width: 70,
                          child: Column(children: [
                            Container(
                              padding: const EdgeInsets.all(2),
                              decoration: const BoxDecoration(color: kGreen, shape: BoxShape.circle),
                              child: Avatar(name: u.name, photo: u.photo, size: 54, available: u.available),
                            ),
                            const SizedBox(height: 4),
                            Text(u.name.split(' ').first,
                                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                          ]),
                        ),
                      ),
                  ]),
                );
              },
            ),
          ]);
        },
      );
}

/// "सब देखें" दबाने पर पूरे सेक्शन के काम
class SectionScreen extends StatefulWidget {
  final AppUser me;
  final Section section;
  const SectionScreen({super.key, required this.me, required this.section});
  @override
  State<SectionScreen> createState() => _SectionScreenState();
}

class _SectionScreenState extends State<SectionScreen> {
  String q = '';
  @override
  Widget build(BuildContext context) {
    final s = widget.section;
    final items = s.items
        .where((c) => q.isEmpty || c.name.contains(q) || c.keywords.any((k) => k.contains(q)))
        .toList();
    return Scaffold(
      appBar: AppBar(title: Text('${s.emoji} ${s.name}')),
      body: ListView(padding: const EdgeInsets.all(14), children: [
        TextField(
          onChanged: (v) => setState(() => q = v.trim()),
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'इस सेक्शन में खोजें'),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: .95,
          children: [
            for (final c in items)
              CategoryTile(c,
                  emojiSize: 34,
                  onTap: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => WorkerListScreen(me: widget.me, category: c)))),
          ],
        ),
      ]),
    );
  }
}
