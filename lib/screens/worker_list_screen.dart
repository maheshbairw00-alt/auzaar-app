import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'worker_profile_screen.dart';

/// किसी एक काम के सारे लोग – जिनका ये मुख्य काम है और जो "ये काम भी करते हैं"
class WorkerListScreen extends StatefulWidget {
  final AppUser me;
  final Category category;
  const WorkerListScreen({super.key, required this.me, required this.category});
  @override
  State<WorkerListScreen> createState() => _WorkerListScreenState();
}

class _WorkerListScreenState extends State<WorkerListScreen> {
  late Future<List<AppUser>> future;
  String q = '';
  bool onlyFree = false;

  @override
  void initState() {
    super.initState();
    future = Db.i.findWorkers(widget.category.id, widget.me);
  }

  Future<void> _reload() async {
    setState(() => future = Db.i.findWorkers(widget.category.id, widget.me));
    await future;
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.category;
    return Scaffold(
      appBar: AppBar(title: Text('${c.emoji} ${c.name}')),
      body: FutureBuilder<List<AppUser>>(
        future: future,
        builder: (context, snap) {
          if (snap.hasError) return Centered('लोड नहीं हुआ। इंटरनेट देखें।\n${snap.error}');
          if (!snap.hasData) return const Centered('खोज रहे हैं…', loading: true);
          final all = snap.data!;
          final list = all
              .where((u) =>
                  (!onlyFree || u.available) &&
                  (q.isEmpty || u.name.contains(q) || u.address.villageName.contains(q)))
              .toList();
          return RefreshIndicator(
            onRefresh: _reload,
            child: ListView(padding: const EdgeInsets.all(14), children: [
              TextField(
                onChanged: (v) => setState(() => q = v.trim()),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'नाम या गाँव से खोजें'),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Text('${widget.me.address.tehsilName} और ${widget.me.address.districtName} · ${all.length} लोग',
                      style: const TextStyle(fontSize: 13, color: Colors.black54)),
                ),
                FilterChip(
                  label: const Text('🟢 सिर्फ़ खाली'),
                  selected: onlyFree,
                  onSelected: (v) => setState(() => onlyFree = v),
                ),
              ]),
              const SizedBox(height: 8),
              if (list.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text(
                    'अभी आपके इलाक़े में इस काम का कोई नहीं मिला।\n\nआप "काम" टैब में काम पोस्ट कर सकते हैं – लोग खुद कॉल करेंगे।',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.black54, fontSize: 15),
                  ),
                ),
              for (final u in list) WorkerCard(me: widget.me, user: u, category: c.id),
            ]),
          );
        },
      ),
    );
  }
}

class WorkerCard extends StatelessWidget {
  final AppUser me;
  final AppUser user;
  final String category;
  const WorkerCard({super.key, required this.me, required this.user, required this.category});

  @override
  Widget build(BuildContext context) {
    final u = user;
    final alsoDoes = u.mainSkill != category;
    final others = u.skills.where((s) => s != u.mainSkill).map((s) => categoryById(s).name).take(4).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: me, userId: u.uid))),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFE6E6E6), width: 1.5),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Avatar(name: u.name, photo: u.photo, size: 56),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Flexible(
                    child: Text(u.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  ),
                  if (u.verified) const Padding(padding: EdgeInsets.only(left: 4), child: Icon(Icons.verified, color: kGreen, size: 18)),
                ]),
                Text('⭐ ${categoryById(u.mainSkill).name}', style: const TextStyle(fontSize: 13)),
                if (others.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Wrap(spacing: 4, runSpacing: 3, children: [for (final o in others) Chip2(o)]),
                  ),
                if (alsoDoes)
                  const Padding(
                    padding: EdgeInsets.only(top: 3),
                    child: Text('✔ ये काम भी करते हैं', style: TextStyle(fontSize: 12, color: kGreen)),
                  ),
                const SizedBox(height: 4),
                Text(
                    '📍 ${u.address.villageName}${u.ratingCount > 0 ? ' · ⭐ ${u.rating.toStringAsFixed(1)} (${u.ratingCount})' : ''}',
                    style: const TextStyle(fontSize: 13, color: Colors.black54)),
                const SizedBox(height: 4),
                Row(children: [
                  Expanded(
                    child: Text('${categoryById(category).name}: ₹${u.rateFor(category)}/दिन',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: kDark)),
                  ),
                  StatusChip(u.available),
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            Material(
              color: kGreen,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => contactUser(context, u.uid, whatsapp: false),
                child: const Padding(padding: EdgeInsets.all(11), child: Icon(Icons.call, color: Colors.white)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
