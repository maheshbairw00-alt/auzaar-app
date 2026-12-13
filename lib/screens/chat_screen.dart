import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'worker_profile_screen.dart';

/// दो लोगों की चैट। नंबर किसी को नहीं दिखता।
class ChatScreen extends StatefulWidget {
  final AppUser me;
  final String otherUid;
  final String draft; // पहले से लिखा संदेश (पोस्ट से आए तो)
  const ChatScreen({super.key, required this.me, required this.otherUid, this.draft = ''});
  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final TextEditingController input = TextEditingController(text: widget.draft);
  bool sending = false;

  @override
  void initState() {
    super.initState();
    Db.i.markChatRead(widget.otherUid);
  }

  @override
  void dispose() {
    Db.i.markChatRead(widget.otherUid);
    input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final t = input.text.trim();
    if (t.isEmpty || sending) return;
    setState(() => sending = true);
    try {
      await Db.i.sendMessage(widget.otherUid, t);
      input.clear();
    } catch (_) {
      if (mounted) toast(context, 'संदेश नहीं भेजा जा सका');
    }
    if (mounted) setState(() => sending = false);
  }

  String _time(DateTime? t) {
    if (t == null) return '';
    final l = t.toLocal();
    final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
    final m = l.minute.toString().padLeft(2, '0');
    return '$h:$m ${l.hour < 12 ? 'सुबह' : 'शाम'}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          titleSpacing: 0,
          title: StreamBuilder<AppUser?>(
            stream: Db.i.watchUser(widget.otherUid),
            builder: (context, s) {
              final u = s.data;
              return InkWell(
                onTap: u == null
                    ? null
                    : () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: widget.me, userId: u.uid))),
                child: Row(children: [
                  Avatar(name: u?.name ?? '', photo: u?.photo ?? '', size: 38),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(u?.name ?? 'चैट',
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 18)),
                  ),
                ]),
              );
            },
          ),
        ),
        body: Column(children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: Db.i.chatMessages(widget.otherUid),
              builder: (context, s) {
                if (s.hasError) return const Centered('चैट नहीं खुल सकी');
                final list = s.data;
                if (list == null) return const Centered('लोड हो रहा है…', loading: true);
                if (list.isEmpty) {
                  return const Centered('अभी कोई संदेश नहीं।\nनीचे लिखकर पहला संदेश भेजें।\n\n🔒 आपका नंबर किसी को नहीं दिखेगा।');
                }
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(10, 10, 10, 6),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final m = list[i];
                    final mine = m.from == Db.i.uid;
                    return Align(
                      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * .78),
                        margin: const EdgeInsets.symmetric(vertical: 3),
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 6),
                        decoration: BoxDecoration(
                          color: mine ? kSoft : const Color(0xFFF1F1F1),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(14),
                            topRight: const Radius.circular(14),
                            bottomLeft: Radius.circular(mine ? 14 : 2),
                            bottomRight: Radius.circular(mine ? 2 : 14),
                          ),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                          Align(
                              alignment: Alignment.centerLeft,
                              child: Text(m.text, style: const TextStyle(fontSize: 16, height: 1.35))),
                          const SizedBox(height: 2),
                          Text(_time(m.at), style: const TextStyle(fontSize: 11, color: Colors.black45)),
                        ]),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: input,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    textInputAction: TextInputAction.newline,
                    decoration: InputDecoration(
                      hintText: 'संदेश लिखें…',
                      counterText: '',
                      filled: true,
                      fillColor: const Color(0xFFF1F1F1),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  style: IconButton.styleFrom(backgroundColor: kGreen, minimumSize: const Size(48, 48)),
                  onPressed: sending ? null : _send,
                  icon: const Icon(Icons.send),
                ),
              ]),
            ),
          ),
        ]),
      );
}

/// प्रोफ़ाइल के "चैट" हिस्से में: मेरी सारी चैट की सूची
class ChatList extends StatelessWidget {
  final AppUser me;
  const ChatList({super.key, required this.me});

  String _ago(DateTime? t) {
    if (t == null) return '';
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'अभी';
    if (d.inMinutes < 60) return '${d.inMinutes} मिनट';
    if (d.inHours < 24) return '${d.inHours} घंटे';
    return '${d.inDays} दिन';
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<List<ChatInfo>>(
        stream: Db.i.myChats(),
        builder: (context, s) {
          if (s.hasError) return const Centered('चैट लोड नहीं हुई');
          final list = s.data;
          if (list == null) return const Centered('लोड हो रहा है…', loading: true);
          if (list.isEmpty) {
            return const Centered('अभी कोई चैट नहीं।\nकिसी की पोस्ट या प्रोफ़ाइल पर "चैट" दबाकर बात शुरू करें।');
          }
          final ids = [for (final c in list) c.other(Db.i.uid)].where((x) => x.isNotEmpty).toList();
          return FutureBuilder<List<AppUser>>(
            future: Db.i.usersByIds(ids),
            builder: (context, us) {
              final byId = {for (final u in us.data ?? <AppUser>[]) u.uid: u};
              return Column(children: [
                for (final c in list)
                  Builder(builder: (context) {
                    final other = c.other(Db.i.uid);
                    final u = byId[other];
                    final un = c.unreadFor(Db.i.uid);
                    return ListTile(
                      leading: InkWell(
                        onTap: () => Navigator.push(context,
                            MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: me, userId: other))),
                        child: Avatar(name: u?.name ?? '', photo: u?.photo ?? '', size: 48),
                      ),
                      title: Text(u?.name ?? 'उपयोगकर्ता',
                          style: TextStyle(fontWeight: un > 0 ? FontWeight.bold : FontWeight.w500)),
                      subtitle: Text(
                        '${c.lastBy == Db.i.uid ? 'आप: ' : ''}${c.last}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: un > 0 ? Colors.black87 : Colors.black54,
                            fontWeight: un > 0 ? FontWeight.bold : FontWeight.normal),
                      ),
                      trailing: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text(_ago(c.lastAt), style: const TextStyle(fontSize: 12, color: Colors.black45)),
                        if (un > 0)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(color: kGreen, borderRadius: BorderRadius.circular(10)),
                            child: Text('$un', style: const TextStyle(color: Colors.white, fontSize: 12)),
                          ),
                      ]),
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => ChatScreen(me: me, otherUid: other))),
                    );
                  }),
              ]);
            },
          );
        },
      );
}

/// बाक़ी जगहों से चैट खोलने का छोटा रास्ता
void openChat(BuildContext context, AppUser me, String otherUid, {String draft = ''}) {
  Navigator.push(context, MaterialPageRoute(builder: (_) => ChatScreen(me: me, otherUid: otherUid, draft: draft)));
}
