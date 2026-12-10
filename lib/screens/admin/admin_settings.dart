import 'package:flutter/material.dart';

import '../../data/app_build.dart';
import '../../data/categories.dart';
import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../services/app_config.dart';
import '../../widgets/common.dart';

const kReleasesUrl = 'https://github.com/maheshbairw00-alt/auzaar-app/releases/latest';

/// 📢 घोषणा · ⬆️ ज़रूरी अपडेट · 🚧 मेंटेनेंस
class AppControlScreen extends StatefulWidget {
  const AppControlScreen({super.key});
  @override
  State<AppControlScreen> createState() => _AppControlScreenState();
}

class _AppControlScreenState extends State<AppControlScreen> {
  late AppConfig c = appConfig.value;
  late bool annOn = c.announcementOn;
  late final ann = TextEditingController(text: c.announcement);
  late bool forceOn = c.minBuild > 0;
  late final updMsg = TextEditingController(
      text: c.updateMsg.isEmpty ? 'ऐप का नया वर्ज़न आ गया है। आगे चलाने के लिए अपडेट करें।' : c.updateMsg);
  late final updUrl = TextEditingController(text: c.updateUrl.isEmpty ? kReleasesUrl : c.updateUrl);
  late final minBuild = TextEditingController(text: c.minBuild > 0 ? '${c.minBuild}' : '$appBuild');
  late bool maint = c.maintenance;
  late final maintMsg = TextEditingController(
      text: c.maintenanceMsg.isEmpty ? 'ऐप पर थोड़ी देर काम चल रहा है। कृपया कुछ देर बाद खोलें। 🙏' : c.maintenanceMsg);
  bool _saving = false;

  Future<void> _save() async {
    if (maint && !c.maintenance) {
      if (!await confirm(context, 'ऐप रोकें?',
          'एडमिन को छोड़कर कोई भी ऐप नहीं चला पाएगा, जब तक आप इसे बंद न करें।',
          yes: 'हाँ, रोकें', color: kRed)) {
        return;
      }
    }
    final mb = int.tryParse(minBuild.text.trim()) ?? 0;
    if (forceOn && mb > appBuild) {
      if (!await confirm(context, 'ध्यान दें',
          'आपका अपना ऐप बिल्ड $appBuild है और आप $mb माँग रहे हैं। आम लोगों को अपडेट स्क्रीन दिखेगी (एडमिन को नहीं)। पक्का?')) {
        return;
      }
    }
    setState(() => _saving = true);
    try {
      await AdminDb.i.saveConfig({
        'announcementOn': annOn && ann.text.trim().isNotEmpty,
        'announcement': ann.text.trim(),
        'minBuild': forceOn ? mb : 0,
        'updateMsg': updMsg.text.trim(),
        'updateUrl': updUrl.text.trim(),
        'maintenance': maint,
        'maintenanceMsg': maintMsg.text.trim(),
      });
      if (mounted) {
        toast(context, 'सेव हो गया – सबके ऐप पर तुरंत लागू');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toast(context, 'सेव नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ऐप कंट्रोल')),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          _card(
            '📢 सबको घोषणा',
            'सबके ऐप में ऊपर एक पट्टी दिखेगी (जैसे: "होली पर 2 दिन ऐप बंद रहेगा", "नया फ़ीचर आया")',
            [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: annOn,
                activeColor: kGreen,
                title: const Text('घोषणा चालू'),
                onChanged: (v) => setState(() => annOn = v),
              ),
              TextField(
                controller: ann,
                maxLines: 3,
                maxLength: 200,
                decoration: const InputDecoration(hintText: 'घोषणा लिखें…'),
              ),
            ],
          ),
          _card(
            '⬆️ ज़रूरी अपडेट',
            'पुराने ऐप वालों को "नया वर्ज़न डालें" स्क्रीन दिखेगी, बिना अपडेट ऐप नहीं चलेगा।\nआपका अभी का बिल्ड: $appBuild',
            [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: forceOn,
                activeColor: kGreen,
                title: const Text('अपडेट ज़रूरी करें'),
                onChanged: (v) => setState(() => forceOn = v),
              ),
              if (forceOn) ...[
                TextField(
                  controller: minBuild,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'कम से कम बिल्ड नंबर'),
                ),
                const SizedBox(height: 8),
                TextField(controller: updMsg, maxLines: 2, decoration: const InputDecoration(labelText: 'संदेश')),
                const SizedBox(height: 8),
                TextField(controller: updUrl, decoration: const InputDecoration(labelText: 'डाउनलोड लिंक')),
              ],
            ],
          ),
          _card(
            '🚧 ऐप रोकना (मेंटेनेंस)',
            'कोई बड़ी गड़बड़ी हो तो ऐप सबके लिए रोक दें। आप (एडमिन) ऐप चला पाएँगे।',
            [
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: maint,
                activeColor: kRed,
                title: Text(maint ? 'ऐप रुका हुआ है' : 'ऐप चालू है'),
                onChanged: (v) => setState(() => maint = v),
              ),
              TextField(
                controller: maintMsg,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'लोगों को क्या दिखे'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kGreen, minimumSize: const Size.fromHeight(52)),
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'सेव हो रहा है…' : 'सेव करें'),
          ),
          const SizedBox(height: 30),
        ]),
      );

  Widget _card(String title, String sub, List<Widget> children) => Card(
        margin: const EdgeInsets.only(bottom: 14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            Text(sub, style: const TextStyle(color: Colors.black54)),
            ...children,
          ]),
        ),
      );
}

/// नई काम की श्रेणी – बिना नया APK
class CategoriesAdminScreen extends StatelessWidget {
  const CategoriesAdminScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final name = TextEditingController();
    final emoji = TextEditingController(text: '🔹');
    final kw = TextEditingController();
    var section = baseSections.last.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => StatefulBuilder(
        builder: (d, set) => AlertDialog(
          title: const Text('नई श्रेणी'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, maxLength: 30, decoration: const InputDecoration(labelText: 'नाम (जैसे: सोलर मिस्त्री)')),
              TextField(controller: emoji, maxLength: 4, decoration: const InputDecoration(labelText: 'इमोजी')),
              DropdownButtonFormField<String>(
                value: section,
                decoration: const InputDecoration(labelText: 'किस हिस्से में'),
                items: [
                  for (final s in baseSections) DropdownMenuItem(value: s.id, child: Text('${s.emoji} ${s.name}')),
                ],
                onChanged: (v) => set(() => section = v ?? section),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: kw,
                decoration: const InputDecoration(labelText: 'दूसरे नाम (कॉमा से)', hintText: 'solar, सोलर पैनल'),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('रद्द')),
            FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('जोड़ें')),
          ],
        ),
      ),
    );
    if (ok != true || name.text.trim().length < 2) return;
    final exists = allCategories.any((c) => c.name.trim() == name.text.trim());
    if (exists) {
      if (context.mounted) toast(context, 'ये श्रेणी पहले से है');
      return;
    }
    await AdminDb.i.addCategory(
      name: name.text,
      emoji: emoji.text,
      section: section,
      keywords: kw.text.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList(),
    );
    if (context.mounted) toast(context, 'जुड़ गई – सबके ऐप में दिखेगी');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('काम की श्रेणियाँ')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: kGreen,
          foregroundColor: Colors.white,
          onPressed: () => _add(context),
          icon: const Icon(Icons.add),
          label: const Text('नई श्रेणी'),
        ),
        body: ValueListenableBuilder<int>(
          valueListenable: categoriesVersion,
          builder: (context, _, __) => ListView(padding: const EdgeInsets.only(bottom: 90), children: [
            const Padding(
              padding: EdgeInsets.all(14),
              child: Text('आपकी जोड़ी श्रेणियाँ (इन्हें हटा सकते हैं)। बाकी ऐप में पहले से हैं।',
                  style: TextStyle(color: Colors.black54)),
            ),
            if (extraCategories.isEmpty)
              const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('अभी कोई नई नहीं जोड़ी')),
            for (final e in extraCategories)
              ListTile(
                leading: Text(e.cat.emoji, style: const TextStyle(fontSize: 24)),
                title: Text(e.cat.name),
                subtitle: Text(baseSections.where((s) => s.id == e.sectionId).map((s) => s.name).join()),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline, color: kRed),
                  onPressed: () async {
                    if (await confirm(context, 'हटाएँ?', '"${e.cat.name}" लिस्ट से हट जाएगी।',
                        yes: 'हटाएँ', color: kRed)) {
                      await AdminDb.i.removeCategory(e.cat.id);
                    }
                  },
                ),
              ),
            const Divider(height: 30),
            for (final s in baseSections)
              ExpansionTile(
                title: Text('${s.emoji} ${s.name}'),
                children: [
                  for (final c in s.items) ListTile(dense: true, title: Text('${c.emoji} ${c.name}')),
                ],
              ),
          ]),
        ),
      );
}
