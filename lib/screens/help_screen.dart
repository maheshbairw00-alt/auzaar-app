import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';

/// मदद / शिकायत फ़ॉर्म + पिछली शिकायतें
class HelpScreen extends StatefulWidget {
  final AppUser? me;
  const HelpScreen({super.key, this.me});
  @override
  State<HelpScreen> createState() => _HelpScreenState();
}

class _HelpScreenState extends State<HelpScreen> {
  static const topics = ['लॉगिन / OTP', 'प्रोफ़ाइल', 'गाँव नहीं मिला', 'कारीगर से शिकायत', 'काम पोस्ट', 'कुछ और'];
  String topic = topics[1];
  final text = TextEditingController();
  String image = '';
  bool busy = false;

  Future<void> _send() async {
    if (text.text.trim().length < 5) return toast(context, 'अपनी परेशानी थोड़ी लिखें');
    setState(() => busy = true);
    try {
      await Db.i.sendComplaint(widget.me, topic, text.text, image);
      text.clear();
      setState(() => image = '');
      if (mounted) toast(context, 'शिकायत भेज दी। जल्दी जवाब देंगे 🙏');
    } catch (e) {
      if (mounted) toast(context, 'नहीं गई: $e');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('मदद / शिकायत')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(14)),
            child: const Text('🙏 कोई भी परेशानी हो तो यहाँ लिखें। हम जल्दी देखकर जवाब देंगे।',
                style: TextStyle(color: kDark)),
          ),
          const SectionTitle('परेशानी किस बारे में है?'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in topics)
              ChoiceChip(
                label: Text(t),
                selected: topic == t,
                selectedColor: kGreen,
                labelStyle: TextStyle(color: topic == t ? Colors.white : Colors.black87),
                onSelected: (_) => setState(() => topic = t),
              ),
          ]),
          const SectionTitle('अपनी परेशानी लिखें'),
          TextField(controller: text, maxLines: 4, maxLength: 500, decoration: const InputDecoration(hintText: 'यहाँ लिखें…')),
          const SizedBox(height: 6),
          image.isEmpty
              ? OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.black54, side: const BorderSide(color: Colors.black26)),
                  onPressed: () async {
                    final p = await pickPhoto(camera: false, maxWidth: 700, quality: 55);
                    if (p != null) setState(() => image = p);
                  },
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: const Text('स्क्रीनशॉट जोड़ें (ज़रूरी नहीं)'),
                )
              : Stack(children: [
                  Base64Image(image, height: 160),
                  Positioned(
                    right: 4,
                    top: 4,
                    child: IconButton.filledTonal(onPressed: () => setState(() => image = ''), icon: const Icon(Icons.close)),
                  ),
                ]),
          const SizedBox(height: 8),
          Text('📞 जवाब आपके नंबर ${Db.i.myPhone} पर आएगा', style: const TextStyle(fontSize: 13, color: Colors.black54)),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: busy ? null : _send,
            child: busy
                ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
                : const Text('शिकायत भेजें'),
          ),
          const SectionTitle('मेरी पिछली शिकायतें'),
          StreamBuilder<List<Complaint>>(
            stream: Db.i.myComplaints(),
            builder: (context, s) {
              final list = s.data ?? [];
              if (list.isEmpty) return const Text('अभी कोई नहीं', style: TextStyle(color: Colors.black45));
              return Column(children: [
                for (final c in list)
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFE6E6E6), width: 1.5),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Expanded(child: Text(c.topic, style: const TextStyle(fontWeight: FontWeight.bold))),
                        c.status == 'resolved'
                            ? const Chip2('✔ हल हो गई', bg: Color(0xFFE3F4E6), fg: Color(0xFF1B5E20))
                            : const Chip2('⏳ देख रहे हैं', bg: Color(0xFFFFF4D6), fg: Color(0xFF7A5200)),
                      ]),
                      Text(c.text, maxLines: 3, overflow: TextOverflow.ellipsis),
                      if (c.reply.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text('जवाब: ${c.reply}', style: const TextStyle(color: kDark)),
                        ),
                      Text(timeAgo(c.at), style: const TextStyle(fontSize: 12, color: Colors.black45)),
                    ]),
                  ),
              ]);
            },
          ),
        ]),
      );
}
