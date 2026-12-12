import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'jobs_tab.dart';
import 'worker_list_screen.dart';

/// होम: ऊपर सर्च, फिर नाम-गाँव, फिर पास की ताज़ा पोस्ट
class HomeTab extends StatefulWidget {
  final AppUser me;
  final VoidCallback openWork;
  const HomeTab({super.key, required this.me, required this.openWork});
  @override
  State<HomeTab> createState() => _HomeTabState();
}

class _HomeTabState extends State<HomeTab> {
  final q = TextEditingController();
  String query = '';
  late Future<JobFeed> future;

  @override
  void initState() {
    super.initState();
    future = Db.i.jobFeed(widget.me, wholeState: true);
    jobsTick.addListener(_reload);
  }

  @override
  void dispose() {
    jobsTick.removeListener(_reload);
    q.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() => future = Db.i.jobFeed(widget.me, wholeState: true));
    await future;
  }

  void _openCategory(Category c) => Navigator.push(
      context, MaterialPageRoute(builder: (_) => WorkerListScreen(me: widget.me, category: c)));

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    final searching = query.trim().isNotEmpty;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
            child: TextField(
              controller: q,
              onChanged: (v) => setState(() => query = v),
              decoration: InputDecoration(
                filled: true,
                fillColor: const Color(0xFFF1F1F1),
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
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                enabledBorder:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(30), borderSide: BorderSide.none),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30), borderSide: const BorderSide(color: kGreen, width: 1.5)),
              ),
            ),
          ),
          Expanded(child: searching ? _results() : _feed(me)),
        ]),
      ),
    );
  }

  Widget _results() {
    final results = searchCategories(query);
    return ListView(children: [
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
          onTap: () => _openCategory(c),
        ),
    ]);
  }

  Widget _feed(AppUser me) => FutureBuilder<JobFeed>(
        future: future,
        builder: (context, s) {
          final feed = s.data;
          final open = feed == null ? <JobPost>[] : feed.jobs.where((j) => j.isOpen).take(10).toList();
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(padding: const EdgeInsets.fromLTRB(14, 8, 14, 24), children: [
              Text('नमस्ते, ${me.name.split(' ').first} जी 🙏',
                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: kDark)),
              const SizedBox(height: 2),
              Text('📍 ${me.address.short}', style: const TextStyle(fontSize: 14, color: Colors.black54)),
              const SectionTitle('पास की ताज़ा पोस्ट'),
              if (s.hasError)
                Centered('लोड नहीं हुआ।\n${s.error}')
              else if (feed == null)
                const Padding(padding: EdgeInsets.all(40), child: Centered('लोड हो रहा है…', loading: true))
              else if (open.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('अभी कोई पोस्ट नहीं है।\n"काम" में जाकर पहली पोस्ट आप डालें।',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, height: 1.6)),
                )
              else ...[
                for (final j in open)
                  JobCard(job: j, me: me, owner: feed.owners[j.ownerUid], mine: j.ownerUid == Db.i.uid),
                Center(
                  child: TextButton(
                    onPressed: widget.openWork,
                    child: const Text('सब पोस्ट देखें ›',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: kGreen)),
                  ),
                ),
              ],
            ]),
          );
        },
      );
}
