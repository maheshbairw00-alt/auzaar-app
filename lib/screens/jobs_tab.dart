import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import '../widgets/location_picker.dart';
import 'worker_profile_screen.dart';

/// काम टैब: "सभी काम" (मेरे ज़िले के) और "मेरे डाले काम"
class JobsTab extends StatelessWidget {
  final AppUser me;
  const JobsTab({super.key, required this.me});

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('💼 काम'),
            bottom: const TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.white,
              tabs: [Tab(text: 'सभी काम'), Tab(text: 'मेरे डाले काम')],
            ),
          ),
          body: TabBarView(children: [_AllJobs(me: me), _MyJobs(me: me)]),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: kGreen,
            foregroundColor: Colors.white,
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => PostJobScreen(me: me))),
            icon: const Icon(Icons.add),
            label: const Text('काम पोस्ट करो', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ),
      );
}

class _AllJobs extends StatefulWidget {
  final AppUser me;
  const _AllJobs({required this.me});
  @override
  State<_AllJobs> createState() => _AllJobsState();
}

class _AllJobsState extends State<_AllJobs> with AutomaticKeepAliveClientMixin {
  late Future<List<JobPost>> future;
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    future = Db.i.openJobs(widget.me);
  }

  Future<void> _reload() async {
    setState(() => future = Db.i.openJobs(widget.me));
    await future;
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<List<JobPost>>(
      future: future,
      builder: (context, s) {
        if (s.hasError) return Centered('लोड नहीं हुआ।\n${s.error}');
        if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
        final list = s.data!.where((j) => j.ownerUid != Db.i.uid).toList();
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
            Text('${widget.me.address.districtName} ज़िले के खुले काम · ${list.length}',
                style: const TextStyle(fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 8),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Text('अभी कोई काम नहीं है। नीचे खींचकर ताज़ा करें।',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.black54)),
              ),
            for (final j in list) JobCard(job: j, me: widget.me),
          ]),
        );
      },
    );
  }
}

class JobCard extends StatelessWidget {
  final JobPost job;
  final AppUser me;
  final bool mine;
  const JobCard({super.key, required this.job, required this.me, this.mine = false});

  @override
  Widget build(BuildContext context) {
    final c = categoryById(job.category);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFFE6E6E6), width: 1.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Opacity(
        opacity: job.isOpen ? 1 : .65,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Chip2('${c.emoji} ${c.name}', bg: kSoft, fg: kDark),
            const Spacer(),
            if (mine)
              job.isOpen
                  ? const Chip2('🟢 चालू', bg: Color(0xFFE3F4E6), fg: Color(0xFF1B5E20))
                  : const Chip2('✔ भर गया')
            else
              Text(timeAgo(job.createdAt), style: const TextStyle(fontSize: 12, color: Colors.black45)),
          ]),
          const SizedBox(height: 8),
          Text(job.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          if (job.details.isNotEmpty)
            Padding(padding: const EdgeInsets.only(top: 2), child: Text(job.details, style: const TextStyle(color: Colors.black87))),
          const SizedBox(height: 4),
          Text(
            '👥 ${job.workersNeeded} लोग · 💰 ₹${job.rate} रोज़${job.date.isNotEmpty ? ' · 📅 ${job.date}' : ''}\n📍 ${job.address.short}',
            style: const TextStyle(fontSize: 14, color: Colors.black54, height: 1.5),
          ),
          if (!mine) ...[
            const SizedBox(height: 4),
            InkWell(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: me, userId: job.ownerUid))),
              child: Text('डाला: ${job.ownerName} ›', style: const TextStyle(color: kGreen, fontSize: 13)),
            ),
            const SizedBox(height: 10),
            ContactButtons(
              otherUid: job.ownerUid,
              height: 46,
              message: 'नमस्ते ${job.ownerName} जी, औज़ार ऐप पर आपका काम देखा: "${job.title}"। मैं ये काम कर सकता हूँ।',
            ),
          ] else if (job.isOpen) ...[
            const SizedBox(height: 10),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: kRed, side: const BorderSide(color: kRed, width: 2)),
              onPressed: () async {
                if (await confirm(context, 'काम बंद करें?', 'लोग पूरे हो गए? बंद करने पर ये काम किसी को नहीं दिखेगा।',
                    yes: 'बंद करें', color: kRed)) {
                  await Db.i.closeJob(job.id);
                }
              },
              child: const Text('काम भर गया – बंद करें'),
            ),
          ] else
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () async {
                  if (await confirm(context, 'हटाएँ?', 'ये काम हमेशा के लिए हट जाएगा।', yes: 'हटाएँ', color: kRed)) {
                    await Db.i.deleteJob(job.id);
                  }
                },
                child: const Text('हटाएँ', style: TextStyle(color: kRed)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _MyJobs extends StatelessWidget {
  final AppUser me;
  const _MyJobs({required this.me});
  @override
  Widget build(BuildContext context) => StreamBuilder<List<JobPost>>(
        stream: Db.i.myJobs(),
        builder: (context, s) {
          if (s.hasError) return Centered('लोड नहीं हुआ।\n${s.error}');
          if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
          final list = s.data!;
          if (list.isEmpty) {
            return const Centered('आपने अभी कोई काम नहीं डाला।\nनीचे "काम पोस्ट करो" दबाएँ।');
          }
          return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
            for (final j in list) JobCard(job: j, me: me, mine: true),
          ]);
        },
      );
}

/// नया काम डालना
class PostJobScreen extends StatefulWidget {
  final AppUser me;
  const PostJobScreen({super.key, required this.me});
  @override
  State<PostJobScreen> createState() => _PostJobScreenState();
}

class _PostJobScreenState extends State<PostJobScreen> {
  String? category;
  final title = TextEditingController();
  final details = TextEditingController();
  final workers = TextEditingController(text: '1');
  final rate = TextEditingController();
  final date = TextEditingController();
  late Address? address = widget.me.address.isComplete ? widget.me.address : null;
  bool busy = false;

  Future<void> _pickCategory() async {
    final c = await showModalBottomSheet<Category>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .85,
        builder: (c, sc) => ListView(controller: sc, children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('किस काम के लिए आदमी चाहिए?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ),
          for (final s in sections) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
              child: Text('${s.emoji} ${s.name}', style: const TextStyle(color: kDark, fontWeight: FontWeight.bold)),
            ),
            for (final cat in s.items)
              ListTile(
                leading: Text(cat.emoji, style: const TextStyle(fontSize: 24)),
                title: Text(cat.name),
                onTap: () => Navigator.pop(c, cat),
              ),
          ],
        ]),
      ),
    );
    if (c != null) {
      setState(() {
        category = c.id;
        if (title.text.isEmpty) title.text = '${c.name} चाहिए';
      });
    }
  }

  Future<void> _post() async {
    final w = int.tryParse(workers.text.trim()) ?? 0;
    final r = int.tryParse(rate.text.trim()) ?? 0;
    if (category == null) return toast(context, 'काम चुनें');
    if (title.text.trim().length < 3) return toast(context, 'काम का नाम लिखें');
    if (w <= 0) return toast(context, 'कितने लोग चाहिए?');
    if (r <= 0) return toast(context, 'रेट डालें');
    if (address == null) return toast(context, 'जगह चुनें');
    setState(() => busy = true);
    try {
      await Db.i.postJob(widget.me,
          category: category!,
          title: title.text,
          details: details.text,
          workers: w,
          rate: r,
          date: date.text,
          address: address!);
      if (mounted) {
        toast(context, 'काम पोस्ट हो गया! लोग खुद कॉल करेंगे।');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toast(context, 'पोस्ट नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = category == null ? null : categoryById(category!);
    return Scaffold(
      appBar: AppBar(title: const Text('काम पोस्ट करो')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        InkWell(
          onTap: _pickCategory,
          child: InputDecorator(
            decoration: const InputDecoration(labelText: 'किस काम के लिए? *', suffixIcon: Icon(Icons.arrow_drop_down)),
            child: Text(c == null ? 'काम चुनें' : '${c.emoji} ${c.name}', style: const TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(controller: title, decoration: const InputDecoration(labelText: 'काम का नाम * (जैसे: 10 मज़दूर – मकान की छत)')),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: TextField(
                controller: workers,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'कितने लोग *')),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
                controller: rate,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'रेट *', prefixText: '₹ ', suffixText: '/दिन')),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(controller: date, decoration: const InputDecoration(labelText: 'कब से? (जैसे: कल सुबह, 15 दिसंबर)')),
        const SizedBox(height: 12),
        TextField(
          controller: details,
          maxLines: 3,
          maxLength: 300,
          decoration: const InputDecoration(labelText: 'और जानकारी (ज़रूरी नहीं)', alignLabelWithHint: true),
        ),
        const SectionTitle('काम कहाँ है? *'),
        LocationPicker(initial: address, onChanged: (a) => address = a),
        const SizedBox(height: 14),
        const WarningBox(),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : _post,
          child: busy
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
              : const Text('पोस्ट करें'),
        ),
      ]),
    );
  }
}
