import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../widgets/common.dart';
import 'worker_list_screen.dart';

/// काम → "कारीगर खोजें": सर्च + सारे सेक्शन (हर सेक्शन में 3 + "सब देखें")
class FindWorkers extends StatefulWidget {
  final AppUser me;
  const FindWorkers({super.key, required this.me});
  @override
  State<FindWorkers> createState() => _FindWorkersState();
}

class _FindWorkersState extends State<FindWorkers> with AutomaticKeepAliveClientMixin {
  final q = TextEditingController();
  String query = '';
  @override
  bool get wantKeepAlive => true;

  void openCategory(Category c) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => WorkerListScreen(me: widget.me, category: c)));

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final me = widget.me;
    final results = searchCategories(query);
    return ListView(padding: const EdgeInsets.fromLTRB(14, 12, 14, 24), children: [
      TextField(
        controller: q,
        onChanged: (v) => setState(() => query = v),
        decoration: InputDecoration(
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
        ),
      ),
      if (query.trim().isNotEmpty) ...[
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
      ] else
        for (final s in sections) ...[
          SectionTitle(
            '${s.emoji} ${s.name}',
            trailing: s.items.length > 3
                ? InkWell(
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => SectionScreen(me: me, section: s))),
                    child: Text('सब देखें (${s.items.length}) ›',
                        style: const TextStyle(color: kGreen, fontWeight: FontWeight.bold)),
                  )
                : null,
          ),
          _grid(s.items.take(3).toList()),
        ],
    ]);
  }

  Widget _grid(List<Category> items) => GridView.count(
        crossAxisCount: 3,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 1.05,
        children: [for (final c in items) CategoryTile(c, onTap: () => openCategory(c))],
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
