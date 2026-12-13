import 'package:flutter/material.dart';

import '../services/db.dart';
import '../widgets/common.dart';

/// मेरा संपर्क: कॉल नंबर, WhatsApp नंबर, बिज़नेस ईमेल – सब मेरी मर्ज़ी से
class ContactSettingsScreen extends StatefulWidget {
  const ContactSettingsScreen({super.key});
  @override
  State<ContactSettingsScreen> createState() => _ContactSettingsScreenState();
}

class _ContactSettingsScreenState extends State<ContactSettingsScreen> {
  bool loading = true, saving = false;
  bool callOn = false, waOn = false, mailOn = false;
  String callMask = 'full', waMask = 'full';
  final call = TextEditingController();
  final wa = TextEditingController();
  final mail = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    call.dispose();
    wa.dispose();
    mail.dispose();
    super.dispose();
  }

  String _digits(String n) => n.startsWith('+91') ? n.substring(3) : n;

  Future<void> _load() async {
    final d = await Db.i.getMyContact();
    final set = d['contactSet'] == true;
    final login = _digits(Db.i.myPhone);
    if (set) {
      final c = (d['callNumber'] ?? '') as String;
      final w = (d['waNumber'] ?? '') as String;
      final e = (d['email'] ?? '') as String;
      callOn = c.isNotEmpty;
      waOn = w.isNotEmpty;
      mailOn = e.isNotEmpty;
      call.text = c.isEmpty ? login : _digits(c);
      wa.text = w.isEmpty ? login : _digits(w);
      mail.text = e;
      callMask = (d['callMask'] ?? 'full') as String;
      waMask = (d['waMask'] ?? 'full') as String;
    } else {
      // पुराना खाता: अभी कॉल और WhatsApp बटन चालू हैं, नंबर लिखा नहीं दिखता
      callOn = true;
      waOn = true;
      call.text = login;
      wa.text = login;
    }
    if (mounted) setState(() => loading = false);
  }

  bool _validMail(String e) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(e.trim());

  String _preview(String raw, String mask) {
    final n = Db.normNumber(raw);
    return n.isEmpty ? '—' : Db.maskNumber(n, mask);
  }

  Future<void> _save() async {
    if (callOn && Db.normNumber(call.text).isEmpty) {
      toast(context, 'कॉल का नंबर 10 अंक का डालें');
      return;
    }
    if (waOn && Db.normNumber(wa.text).isEmpty) {
      toast(context, 'WhatsApp का नंबर 10 अंक का डालें');
      return;
    }
    if (mailOn && !_validMail(mail.text)) {
      toast(context, 'ईमेल सही डालें');
      return;
    }
    final lines = <String>[
      if (callOn) 'कॉल: ${_preview(call.text, callMask)}',
      if (waOn) 'WhatsApp: ${_preview(wa.text, waMask)}',
      if (mailOn) 'ईमेल: ${mail.text.trim()}',
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('आपका संपर्क ऐसे दिखेगा'),
        content: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            if (lines.isEmpty)
              const Text('आपने कोई संपर्क नहीं जोड़ा। लोग सिर्फ़ चैट से बात कर पाएँगे। आपका नंबर किसी को नहीं खुलेगा।')
            else ...[
              for (final l in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(l, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              const SizedBox(height: 10),
              const Text('ऐसे काम करेगा:\n'
                  '• आपकी प्रोफ़ाइल पर कॉल / WhatsApp / ईमेल के बटन आएँगे।\n'
                  '• नंबर के कुछ अंक छुपे हों, तब भी कोई बटन दबाए तो उसके फ़ोन में पूरा नंबर खुल जाता है।\n'
                  '• पूरा नंबर सचमुच छुपा रखना हो तो नंबर मत जोड़ें। तब लोग सिर्फ़ चैट से बात करेंगे।'),
            ],
            const SizedBox(height: 10),
            const Text('रखना चाहते हैं?', style: TextStyle(fontWeight: FontWeight.bold)),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('बदलें')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('हाँ, रखें')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => saving = true);
    try {
      await Db.i.saveContact(
        call: callOn ? call.text : '',
        callMask: callMask,
        wa: waOn ? wa.text : '',
        waMask: waMask,
        email: mailOn ? mail.text : '',
      );
      if (!mounted) return;
      toast(context, 'संपर्क सेव हो गया');
      Navigator.pop(context);
    } catch (e) {
      if (mounted) {
        setState(() => saving = false);
        toast(context, 'सेव नहीं हुआ: $e');
      }
    }
  }

  Widget _maskChoice(String value, void Function(String) on, String raw) => Column(children: [
        for (final m in const [
          ('full', 'पूरा नंबर दिखे'),
          ('front', 'आगे के 6 अंक छुपें'),
          ('back', 'पीछे के 6 अंक छुपें'),
        ])
          RadioListTile<String>(
            dense: true,
            contentPadding: EdgeInsets.zero,
            activeColor: kGreen,
            value: m.$1,
            groupValue: value,
            onChanged: (v) => setState(() => on(v ?? 'full')),
            title: Text(m.$2),
            subtitle: Text(_preview(raw, m.$1), style: const TextStyle(color: Colors.black54)),
          ),
      ]);

  Widget _card(String title, IconData icon, bool on, void Function(bool) setOn, List<Widget> body) => Card(
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
            side: const BorderSide(color: Color(0xFFE6E6E6), width: 1.5), borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              activeColor: kGreen,
              secondary: Icon(icon, color: kGreen),
              value: on,
              onChanged: (v) => setState(() => setOn(v)),
              title: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
              subtitle: Text(on ? 'जुड़ा है' : 'नहीं जुड़ा'),
            ),
            if (on) ...body,
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('मेरा संपर्क')),
        body: loading
            ? const Centered('लोड हो रहा है…', loading: true)
            : ListView(padding: const EdgeInsets.all(14), children: [
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text(
                      'जो जोड़ेंगे, वही आपकी प्रोफ़ाइल और पोस्ट पर बटन बनकर दिखेगा। जो नहीं जोड़ेंगे, उससे लोग सिर्फ़ चैट कर पाएँगे।',
                      style: TextStyle(color: Colors.black54, height: 1.4)),
                ),
                _card('कॉल नंबर', Icons.call, callOn, (v) => callOn = v, [
                  TextField(
                    controller: call,
                    keyboardType: TextInputType.phone,
                    maxLength: 13,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: '10 अंक का नंबर', counterText: ''),
                  ),
                  _maskChoice(callMask, (v) => callMask = v, call.text),
                ]),
                _card('WhatsApp नंबर', Icons.chat, waOn, (v) => waOn = v, [
                  TextField(
                    controller: wa,
                    keyboardType: TextInputType.phone,
                    maxLength: 13,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(labelText: '10 अंक का नंबर', counterText: ''),
                  ),
                  _maskChoice(waMask, (v) => waMask = v, wa.text),
                ]),
                _card('बिज़नेस ईमेल', Icons.mail_outline, mailOn, (v) => mailOn = v, [
                  TextField(
                    controller: mail,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'ईमेल'),
                  ),
                ]),
                const SizedBox(height: 4),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: saving ? null : _save,
                  child: Text(saving ? 'सेव हो रहा है…' : 'सेव करें'),
                ),
              ]),
      );
}
