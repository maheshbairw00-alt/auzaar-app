import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import '../widgets/location_picker.dart';
import 'chat_screen.dart';
import 'search_tab.dart';
import 'worker_profile_screen.dart';

const _kBlue = Color(0xFF1565C0);
const _kBlueSoft = Color(0xFFE3F0FC);

/// पोस्ट बदलने पर बढ़ता है – होम और काम की लिस्ट दोबारा लोड होती हैं
final jobsTick = ValueNotifier<int>(0);

/// काम टैब: "काम पोस्ट" (कारीगर चाहिए / मैं खाली हूँ) और "कारीगर खोजें"
class JobsTab extends StatefulWidget {
  final AppUser me;
  const JobsTab({super.key, required this.me});
  @override
  State<JobsTab> createState() => _JobsTabState();
}

class _JobsTabState extends State<JobsTab> {
  Future<void> _newPost() async {
    final me = widget.me;
    if (me.name.trim().isEmpty || !me.address.isComplete) {
      toast(context, 'पहले अपनी प्रोफ़ाइल पूरी करें (नाम और गाँव)');
      return;
    }
    final kind = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('नई पोस्ट', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            _choice(c, 'hire', Icons.groups_outlined, kGreen, kSoft, 'मुझे कारीगर चाहिए',
                'काम करवाना है – कितने आदमी, रेट, फ़ोटो'),
            const SizedBox(height: 10),
            _choice(c, 'available', Icons.back_hand_outlined, _kBlue, _kBlueSoft, 'मैं खाली हूँ, काम चाहिए',
                'कोई मुझे काम पर रख ले – मेरा काम और रेट'),
          ]),
        ),
      ),
    );
    if (kind == null || !mounted) return;
    final ok = await Navigator.push<bool>(
        context, MaterialPageRoute(builder: (_) => PostJobScreen(me: me, kind: kind)));
    if (ok == true) jobsTick.value++;
  }

  Widget _choice(BuildContext c, String kind, IconData icon, Color fg, Color bg, String t, String s) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => Navigator.pop(c, kind),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            Icon(icon, color: fg, size: 30),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: fg)),
                Text(s, style: const TextStyle(fontSize: 13, color: Colors.black54)),
              ]),
            ),
            Icon(Icons.chevron_right, color: fg),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('काम'),
            actions: [
              IconButton(
                tooltip: 'नई पोस्ट',
                icon: const Icon(Icons.add_box_outlined, size: 28),
                onPressed: _newPost,
              ),
            ],
            bottom: const TabBar(
              labelColor: Colors.white,
              unselectedLabelColor: Colors.white70,
              indicatorColor: Colors.white,
              tabs: [Tab(text: 'काम पोस्ट'), Tab(text: 'कारीगर खोजें')],
            ),
          ),
          body: TabBarView(children: [_AllJobs(me: widget.me, tick: jobsTick), FindWorkers(me: widget.me)]),
        ),
      );
}

class _AllJobs extends StatefulWidget {
  final AppUser me;
  final ValueNotifier<int> tick;
  const _AllJobs({required this.me, required this.tick});
  @override
  State<_AllJobs> createState() => _AllJobsState();
}

class _AllJobsState extends State<_AllJobs> with AutomaticKeepAliveClientMixin {
  late Future<JobFeed> future;
  bool whole = true;
  String kind = 'all';
  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    future = Db.i.jobFeed(widget.me, wholeState: whole);
    widget.tick.addListener(_reload);
  }

  @override
  void dispose() {
    widget.tick.removeListener(_reload);
    super.dispose();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    setState(() => future = Db.i.jobFeed(widget.me, wholeState: whole));
    await future;
  }

  Widget _pill(String label, bool on, VoidCallback f) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          label: Text(label),
          selected: on,
          selectedColor: kSoft,
          onSelected: (_) => f(),
        ),
      );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return FutureBuilder<JobFeed>(
      future: future,
      builder: (context, s) {
        if (s.hasError) return Centered('लोड नहीं हुआ।\n${s.error}');
        final feed = s.data;
        final list = feed == null
            ? <JobPost>[]
            : feed.jobs.where((j) => kind == 'all' || j.kind == kind).toList();
        return RefreshIndicator(
          onRefresh: _reload,
          child: ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 30), children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                _pill('मेरा ज़िला', !whole, () {
                  whole = false;
                  _reload();
                }),
                _pill('पूरा राजस्थान', whole, () {
                  whole = true;
                  _reload();
                }),
                Container(width: 1, height: 24, color: Colors.black12, margin: const EdgeInsets.only(right: 8)),
                _pill('सब', kind == 'all', () => setState(() => kind = 'all')),
                _pill('कारीगर चाहिए', kind == 'hire', () => setState(() => kind = 'hire')),
                _pill('काम चाहिए', kind == 'available', () => setState(() => kind = 'available')),
              ]),
            ),
            const SizedBox(height: 6),
            if (feed == null)
              const Padding(padding: EdgeInsets.all(40), child: Centered('लोड हो रहा है…', loading: true))
            else if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Text('अभी कोई पोस्ट नहीं है।\nऊपर "+" से पहली पोस्ट आप डालें।',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.black54, height: 1.6)),
              )
            else
              for (final j in list)
                JobCard(job: j, me: widget.me, owner: feed.owners[j.ownerUid], mine: j.ownerUid == Db.i.uid),
          ]),
        );
      },
    );
  }
}

Widget _gray(Widget w, bool on) => on
    ? ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          .33, .33, .33, 0, 0, //
          .33, .33, .33, 0, 0,
          .33, .33, .33, 0, 0,
          0, 0, 0, .55, 0,
        ]),
        child: w)
    : w;

/// इंस्टाग्राम जैसी पोस्ट
class JobCard extends StatelessWidget {
  final JobPost job;
  final AppUser me;
  final AppUser? owner;
  final bool mine;
  const JobCard({super.key, required this.job, required this.me, this.owner, this.mine = false});

  String get _doneText {
    if (job.closeReason == 'cancelled') return 'काम रद्द हो गया';
    return job.isAvailableKind ? 'काम मिल गया' : 'काम पूरा हो गया';
  }

  @override
  Widget build(BuildContext context) {
    final c = categoryById(job.category);
    final avail = job.isAvailableKind;
    final accent = avail ? _kBlue : kGreen;
    final soft = avail ? _kBlueSoft : kSoft;
    final done = !job.isOpen;
    final name = mine ? '${job.ownerName} (आप)' : job.ownerName;
    final a = job.address;

    Widget media;
    if (job.images.isEmpty) {
      media = Container(
        height: 120,
        width: double.infinity,
        color: soft,
        alignment: Alignment.center,
        child: Text(c.emoji, style: const TextStyle(fontSize: 52)),
      );
    } else if (job.images.length == 1) {
      media = GestureDetector(
        onTap: () => _zoom(context, job.images.first),
        child: Base64Image(job.images.first, height: 220),
      );
    } else {
      media = SizedBox(
        height: 200,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          itemCount: job.images.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, k) => GestureDetector(
            onTap: () => _zoom(context, job.images[k]),
            child: SizedBox(width: 260, child: Base64Image(job.images[k], height: 200)),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE6E6E6)),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          onTap: mine
              ? null
              : () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: me, userId: job.ownerUid))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 6, 8),
            child: Row(children: [
              Avatar(name: job.ownerName, photo: owner?.photo ?? (mine ? me.photo : ''), size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  Text('📍 गाँव ${a.villageName}, तहसील ${a.tehsilName}, ${a.districtName}',
                      style: const TextStyle(fontSize: 12, color: Colors.black54, height: 1.3)),
                  Text(timeAgo(job.createdAt), style: const TextStyle(fontSize: 11, color: Colors.black38)),
                ]),
              ),
              if (mine)
                PopupMenuButton<String>(
                  onSelected: (v) async {
                    if (v == 'del' &&
                        await confirm(context, 'पोस्ट हटाएँ?', 'ये पोस्ट हमेशा के लिए हट जाएगी।',
                            yes: 'हटाएँ', color: kRed)) {
                      await Db.i.deleteJob(job.id);
                      jobsTick.value++;
                    }
                  },
                  itemBuilder: (_) => const [PopupMenuItem(value: 'del', child: Text('हटाएँ'))],
                )
              else
                const SizedBox(width: 6),
            ]),
          ),
        ),
        _gray(media, done),
        if (done)
          Container(
            width: double.infinity,
            color: job.closeReason == 'cancelled' ? Colors.grey.shade600 : kGreen,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(children: [
              Icon(job.closeReason == 'cancelled' ? Icons.cancel_outlined : Icons.check_circle, color: Colors.white),
              const SizedBox(width: 8),
              Text(_doneText, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
            ]),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 6, runSpacing: 4, children: [
              Chip2(avail ? '🙋 खाली हूँ, काम चाहिए' : '🔎 कारीगर चाहिए', bg: soft, fg: accent),
              Chip2('${c.emoji} ${c.name}'),
            ]),
            const SizedBox(height: 8),
            Text(job.title,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: done ? Colors.black45 : Colors.black87,
                  decoration: done ? TextDecoration.lineThrough : null,
                )),
            if (job.details.isNotEmpty)
              Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(job.details, style: const TextStyle(color: Colors.black87, height: 1.4))),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              if (!avail) Chip2('👥 ${job.workersNeeded} आदमी', bg: soft, fg: kDark),
              Chip2(job.rate > 0 ? '💰 ₹${job.rate} रोज़' : '💰 रेट बातचीत से', bg: soft, fg: kDark),
              if (job.date.isNotEmpty) Chip2('📅 ${job.date}', bg: soft, fg: kDark),
            ]),
            const SizedBox(height: 10),
            _PostActions(job: job, me: me, owner: owner, mine: mine),
            if (mine) ...[const SizedBox(height: 6), ..._ownerActions(context)] else if (!job.isOpen) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(color: const Color(0xFFF1F1F1), borderRadius: BorderRadius.circular(12)),
                child: const Text('अब आवेदन बंद है', style: TextStyle(color: Colors.black54)),
              ),
            ],
          ]),
        ),
      ]),
    );
  }

  List<Widget> _ownerActions(BuildContext context) {
    if (job.isOpen) {
      return [
        if (job.isStale)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFFF4D6), borderRadius: BorderRadius.circular(10)),
            child: const Text('⏰ ये पोस्ट 15 दिन से पुरानी है, इसलिए दूसरों को नहीं दिख रही। काम हो गया हो तो नीचे बटन दबाएँ।',
                style: TextStyle(fontSize: 13)),
          ),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: job.isAvailableKind ? _kBlue : kGreen),
          icon: const Icon(Icons.check_circle_outline),
          label: Text(job.isAvailableKind ? 'काम मिल गया' : 'काम पूरा हुआ'),
          onPressed: () => _complete(context),
        ),
        if (job.isStale)
          TextButton(onPressed: _reopen, child: const Text('अभी भी चालू है – फिर से दिखाएँ')),
      ];
    }
    return [
      OutlinedButton(
        onPressed: _reopen,
        child: const Text('फिर से चालू करें'),
      ),
    ];
  }

  Future<void> _reopen() async {
    await Db.i.reopenJob(job.id);
    jobsTick.value++;
  }

  Future<void> _complete(BuildContext context) async {
    final avail = job.isAvailableKind;
    final r = await showModalBottomSheet<String>(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Padding(
            padding: EdgeInsets.all(16),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text('कैसे पूरा हुआ?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          ),
          ListTile(
            leading: const Icon(Icons.verified_outlined, color: kGreen),
            title: Text(avail ? 'औज़ार ऐप से काम मिला' : 'औज़ार ऐप से कारीगर मिल गए'),
            onTap: () => Navigator.pop(c, 'here'),
          ),
          ListTile(
            leading: const Icon(Icons.groups_outlined),
            title: Text(avail ? 'कहीं और से काम मिला' : 'कहीं और से मिल गए'),
            onTap: () => Navigator.pop(c, 'elsewhere'),
          ),
          ListTile(
            leading: const Icon(Icons.cancel_outlined, color: kRed),
            title: Text(avail ? 'अब काम नहीं चाहिए' : 'काम रद्द हो गया'),
            onTap: () => Navigator.pop(c, 'cancelled'),
          ),
        ]),
      ),
    );
    if (r == null) return;
    await Db.i.completeJob(job.id, r);
    jobsTick.value++;
    if (context.mounted) toast(context, r == 'cancelled' ? 'पोस्ट बंद कर दी' : 'बहुत बढ़िया! पोस्ट पर "पूरा हुआ" दिखेगा');
  }

  void _zoom(BuildContext context, String data) => showDialog(
        context: context,
        builder: (_) => Dialog(
          backgroundColor: Colors.black,
          insetPadding: const EdgeInsets.all(8),
          child: InteractiveViewer(child: Base64Image(data)),
        ),
      );
}

/// पोस्ट के नीचे: लाइक, चैट, (नंबर जोड़ा हो तो) WhatsApp, शेयर
class _PostActions extends StatefulWidget {
  final JobPost job;
  final AppUser me;
  final AppUser? owner;
  final bool mine;
  const _PostActions({required this.job, required this.me, required this.owner, required this.mine});
  @override
  State<_PostActions> createState() => _PostActionsState();
}

class _PostActionsState extends State<_PostActions> {
  late int count = widget.job.likeCount;
  bool? liked;
  bool busy = false;

  @override
  void didUpdateWidget(covariant _PostActions old) {
    super.didUpdateWidget(old);
    if (old.job.likeCount != widget.job.likeCount) count = widget.job.likeCount;
  }

  Future<void> _like(bool now) async {
    if (busy) return;
    busy = true;
    setState(() {
      liked = now;
      count = count + (now ? 1 : -1);
      if (count < 0) count = 0;
    });
    try {
      await Db.i.setLike(widget.job.id, now);
    } catch (_) {
      if (mounted) {
        setState(() {
          liked = !now;
          count = count + (now ? -1 : 1);
        });
        toast(context, 'लाइक नहीं हो सका');
      }
    }
    busy = false;
  }

  Future<void> _share() async {
    final j = widget.job;
    final text = '${j.isAvailableKind ? 'काम चाहिए' : 'कारीगर चाहिए'}: ${j.title}\n'
        '${j.ownerName}, ${j.address.short}\n'
        'औज़ार ऐप पर देखें: $kPlayLink';
    await launchUrl(Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}'),
        mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final j = widget.job;
    final avail = j.isAvailableKind;
    final canTalk = !widget.mine && j.isOpen;
    final canWa = canTalk && (widget.owner?.canWa ?? false);
    return StreamBuilder<bool>(
      stream: Db.i.watchLiked(j.id),
      builder: (context, s) {
        final isLiked = liked ?? (s.data ?? false);
        return Row(children: [
          InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => _like(!isLiked),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
              child: Row(children: [
                Icon(isLiked ? Icons.favorite : Icons.favorite_border, color: isLiked ? kRed : Colors.black54),
                const SizedBox(width: 4),
                Text('$count', style: const TextStyle(fontSize: 15, color: Colors.black87)),
              ]),
            ),
          ),
          const SizedBox(width: 6),
          if (canTalk)
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                onPressed: () => openChat(context, widget.me, j.ownerUid,
                    draft: avail
                        ? 'नमस्ते ${j.ownerName} जी, औज़ार ऐप पर आपकी पोस्ट देखी: "${j.title}"। मेरे पास आपके लिए काम है।'
                        : 'नमस्ते ${j.ownerName} जी, औज़ार ऐप पर आपका काम देखा: "${j.title}"। मैं ये काम कर सकता हूँ।'),
                icon: const Icon(Icons.chat_bubble_outline),
                label: const Text('चैट करें'),
              ),
            )
          else
            const Spacer(),
          if (canWa) ...[
            const SizedBox(width: 6),
            IconButton.outlined(
              tooltip: 'WhatsApp',
              style: IconButton.styleFrom(
                  minimumSize: const Size(44, 44), side: const BorderSide(color: Color(0xFF25D366), width: 2)),
              onPressed: () => contactUser(context, j.ownerUid,
                  whatsapp: true,
                  message: avail
                      ? 'नमस्ते ${j.ownerName} जी, औज़ार ऐप पर आपकी पोस्ट देखी: "${j.title}"। मेरे पास आपके लिए काम है।'
                      : 'नमस्ते ${j.ownerName} जी, औज़ार ऐप पर आपका काम देखा: "${j.title}"। मैं ये काम कर सकता हूँ।'),
              icon: const Icon(Icons.phone_in_talk_outlined, color: Color(0xFF128C3E)),
            ),
          ],
          const SizedBox(width: 6),
          IconButton.outlined(
            tooltip: 'शेयर',
            style: IconButton.styleFrom(minimumSize: const Size(44, 44)),
            onPressed: _share,
            icon: const Icon(Icons.share_outlined),
          ),
        ]);
      },
    );
  }
}

int _words(String s) => s.trim().isEmpty ? 0 : s.trim().split(RegExp(r'\s+')).length;

/// नई पोस्ट: kind = 'hire' (कारीगर चाहिए) या 'available' (मैं खाली हूँ)
class PostJobScreen extends StatefulWidget {
  final AppUser me;
  final String kind;
  const PostJobScreen({super.key, required this.me, required this.kind});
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
  final images = <String>[];
  late Address? address = widget.me.address.isComplete ? widget.me.address : null;
  bool busy = false;

  bool get avail => widget.kind == 'available';

  Future<void> _pickCategory() async {
    final c = await showModalBottomSheet<Category>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .85,
        builder: (c, sc) => ListView(controller: sc, children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(avail ? 'आप कौन सा काम करते हैं?' : 'किस काम के लिए आदमी चाहिए?',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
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
        if (title.text.isEmpty) title.text = avail ? '${c.name} खाली हूँ, काम चाहिए' : '${c.name} चाहिए';
      });
    }
  }

  int get _imgSize => images.fold(0, (a, b) => a + b.length);

  Future<void> _addPhotos(bool camera) async {
    if (images.length >= 4) return toast(context, 'ज़्यादा से ज़्यादा 4 फ़ोटो');
    try {
      final got = camera
          ? [if (await pickPhoto(camera: true, maxWidth: 700, quality: 50) case final p?) p]
          : await pickManyPhotos(maxWidth: 700, quality: 50);
      for (final p in got) {
        if (images.length >= 4) break;
        if (_imgSize + p.length > 850000) {
          if (mounted) toast(context, 'फ़ोटो बहुत भारी हैं, कम फ़ोटो चुनें');
          break;
        }
        images.add(p);
      }
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) toast(context, 'फ़ोटो नहीं मिली');
    }
  }

  Future<void> _post() async {
    final w = avail ? 1 : (int.tryParse(workers.text.trim()) ?? 0);
    final r = int.tryParse(rate.text.trim()) ?? 0;
    if (category == null) return toast(context, 'काम चुनें');
    if (title.text.trim().length < 3) return toast(context, 'शीर्षक लिखें');
    if (w <= 0) return toast(context, 'कितने आदमी चाहिए?');
    if (_words(details.text) > 200) return toast(context, 'जानकारी 200 शब्द से ज़्यादा है');
    if (address == null) return toast(context, 'जगह चुनें');
    setState(() => busy = true);
    try {
      await Db.i.postJob(widget.me,
          kind: widget.kind,
          category: category!,
          title: title.text,
          details: details.text,
          workers: w,
          rate: r,
          date: date.text,
          address: address!,
          images: images);
      if (mounted) {
        toast(context, 'पोस्ट हो गई! लोग खुद कॉल करेंगे।');
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) toast(context, 'पोस्ट नहीं हुई: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = category == null ? null : categoryById(category!);
    final wc = _words(details.text);
    return Scaffold(
      appBar: AppBar(title: Text(avail ? 'मैं खाली हूँ, काम चाहिए' : 'कारीगर चाहिए')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SizedBox(
          height: 92,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (var k = 0; k < images.length; k++)
              Stack(children: [
                Container(
                  width: 92,
                  margin: const EdgeInsets.only(right: 8),
                  child: Base64Image(images[k], height: 92),
                ),
                Positioned(
                  right: 10,
                  top: 2,
                  child: InkWell(
                    onTap: () => setState(() => images.removeAt(k)),
                    child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 15, color: Colors.white)),
                  ),
                ),
              ]),
            if (images.length < 4) ...[
              _addBox(Icons.photo_library_outlined, 'गैलरी', () => _addPhotos(false)),
              _addBox(Icons.photo_camera_outlined, 'कैमरा', () => _addPhotos(true)),
            ],
          ]),
        ),
        const Padding(
          padding: EdgeInsets.only(top: 4, bottom: 12),
          child: Text('फ़ोटो डालना ज़रूरी नहीं (4 तक)। अपनी या काम की, कोई भी।',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
        ),
        InkWell(
          onTap: _pickCategory,
          child: InputDecorator(
            decoration: InputDecoration(
                labelText: avail ? 'आप कौन सा काम करते हैं? *' : 'किस काम के लिए? *',
                suffixIcon: const Icon(Icons.arrow_drop_down)),
            child: Text(c == null ? 'काम चुनें' : '${c.emoji} ${c.name}', style: const TextStyle(fontSize: 16)),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: title,
          maxLength: 90,
          decoration: InputDecoration(
              labelText: avail ? 'शीर्षक * (जैसे: बेलदार खाली हूँ, काम चाहिए)' : 'शीर्षक * (जैसे: 5 राजमिस्त्री चाहिए, मकान की चिनाई)'),
        ),
        Row(children: [
          if (!avail) ...[
            Expanded(
              child: TextField(
                  controller: workers,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'कितने आदमी')),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
                controller: rate,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'रोज़ का रेट', prefixText: '₹ ')),
          ),
        ]),
        const SizedBox(height: 12),
        TextField(
            controller: date,
            decoration: InputDecoration(
                labelText: avail ? 'कब से खाली हूँ? (जैसे: कल से)' : 'कब से, कितने दिन? (जैसे: कल से, 10 दिन)')),
        const SizedBox(height: 12),
        TextField(
          controller: details,
          maxLines: 6,
          minLines: 3,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'काम की पूरी जानकारी (ज़रूरी नहीं)',
            alignLabelWithHint: true,
            helperText: '$wc / 200 शब्द',
            helperStyle: TextStyle(color: wc > 200 ? kRed : Colors.black54),
          ),
        ),
        const SectionTitle('जगह *'),
        LocationPicker(initial: address, onChanged: (a) => address = a),
        const SizedBox(height: 14),
        const WarningBox(),
        const SizedBox(height: 16),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: avail ? _kBlue : kGreen),
          onPressed: busy ? null : _post,
          child: busy
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
              : const Text('पोस्ट करें'),
        ),
      ]),
    );
  }

  Widget _addBox(IconData i, String t, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(
          width: 92,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: avail ? _kBlueSoft : kSoft,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: avail ? _kBlue : kGreen),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, color: avail ? _kBlue : kGreen),
            Text(t, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      );
}
