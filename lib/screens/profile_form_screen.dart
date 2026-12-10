import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import '../widgets/location_picker.dart';
import 'policy_screen.dart';

/// आईडी बनाना (3 कदम) और बाद में प्रोफ़ाइल बदलना – दोनों यहीं से।
class ProfileFormScreen extends StatefulWidget {
  final AppUser? existing;
  const ProfileFormScreen({super.key, this.existing});
  @override
  State<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends State<ProfileFormScreen> {
  int step = 1;
  String? role;
  final skills = <String>[]; // पहला = मुख्य
  String skillQuery = '';
  String photo = '';
  final name = TextEditingController();
  final about = TextEditingController();
  final experience = TextEditingController();
  final rateCtrls = <String, TextEditingController>{};
  Address? address;
  bool adult = false, terms = false, visible = false;
  bool saving = false;

  bool get isNew => widget.existing == null;
  bool get worker => role == 'worker';
  int get totalSteps => worker ? 3 : 2;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      role = e.role;
      skills.addAll(e.skills);
      if (e.mainSkill.isNotEmpty && skills.remove(e.mainSkill)) skills.insert(0, e.mainSkill);
      photo = e.photo;
      name.text = e.name;
      about.text = e.about;
      experience.text = e.experience == 0 ? '' : '${e.experience}';
      e.rates.forEach((k, v) => rateCtrls[k] = TextEditingController(text: '$v'));
      address = e.address.isComplete ? e.address : null;
    }
  }

  TextEditingController _rate(String id) => rateCtrls.putIfAbsent(id, () => TextEditingController());

  void _next() {
    if (step == 1) {
      if (role == null) return toast(context, 'पहले चुनें');
      setState(() => step = worker ? 2 : 3);
    } else if (step == 2) {
      if (skills.isEmpty) return toast(context, 'कम से कम एक काम चुनें');
      setState(() => step = 3);
    }
  }

  void _back() {
    if (step == 3) {
      setState(() => step = worker ? 2 : 1);
    } else if (step == 2) {
      setState(() => step = 1);
    } else if (!isNew) {
      Navigator.pop(context);
    }
  }

  Future<void> _pickPhoto() async {
    final pick = await showModalBottomSheet<String>(
      context: context,
      builder: (c) => SafeArea(
        child: Wrap(children: [
          ListTile(leading: const Icon(Icons.photo_camera), title: const Text('कैमरा से फ़ोटो लें'), onTap: () => Navigator.pop(c, 'cam')),
          ListTile(leading: const Icon(Icons.photo_library), title: const Text('गैलरी से चुनें'), onTap: () => Navigator.pop(c, 'gal')),
          if (photo.isNotEmpty)
            ListTile(leading: const Icon(Icons.delete_outline, color: kRed), title: const Text('फ़ोटो हटाएँ'), onTap: () => Navigator.pop(c, 'del')),
        ]),
      ),
    );
    if (pick == null) return;
    if (pick == 'del') {
      setState(() => photo = '');
      return;
    }
    final p = await pickPhoto(camera: pick == 'cam', maxWidth: 360, quality: 60);
    if (!mounted) return;
    if (p == null) {
      toast(context, 'फ़ोटो नहीं ली गई');
      return;
    }
    setState(() => photo = p);
  }

  Future<void> _save() async {
    if (worker && photo.isEmpty) return toast(context, 'अपनी फ़ोटो लगाएँ – ग्राहक भरोसा करते हैं');
    if (name.text.trim().length < 2) return toast(context, 'अपना नाम लिखें');
    final rates = <String, int>{};
    if (worker) {
      for (final s in skills) {
        final v = int.tryParse(_rate(s).text.trim()) ?? 0;
        if (v <= 0) return toast(context, '${categoryById(s).name} का रेट डालें');
        rates[s] = v;
      }
      if ((int.tryParse(experience.text.trim()) ?? -1) < 0) return toast(context, 'अनुभव (साल) डालें');
    }
    if (address == null) return toast(context, 'ज़िला, तहसील और गाँव चुनें');
    if (isNew && !(adult && terms && visible)) return toast(context, 'नीचे के तीनों बॉक्स पर टिक करें');

    setState(() => saving = true);
    try {
      await Db.i.saveProfile(
        role: role!,
        name: name.text,
        photo: photo,
        skills: List.of(skills),
        mainSkill: skills.isEmpty ? '' : skills.first,
        rates: rates,
        experience: int.tryParse(experience.text.trim()) ?? 0,
        about: about.text,
        address: address!,
        isNew: isNew,
      );
      if (!isNew && mounted) {
        toast(context, 'प्रोफ़ाइल सेव हो गई');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) toast(context, 'सेव नहीं हुआ: $e');
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shownStep = step == 3 ? totalSteps : step;
    return PopScope(
      canPop: step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(isNew ? 'आईडी बनाएँ' : 'प्रोफ़ाइल बदलें'),
          leading: (step > 1 || !isNew) ? IconButton(icon: const Icon(Icons.arrow_back), onPressed: _back) : null,
          automaticallyImplyLeading: false,
          actions: [
            if (isNew && step == 1)
              TextButton(
                onPressed: () => FirebaseAuth.instance.signOut(),
                child: const Text('लॉग आउट', style: TextStyle(color: Colors.white)),
              ),
          ],
        ),
        body: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                for (var i = 1; i <= totalSteps; i++) ...[
                  Expanded(
                    child: Container(
                      height: 6,
                      decoration: BoxDecoration(
                        color: i <= shownStep ? kGreen : const Color(0xFFDDDDDD),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                  if (i < totalSteps) const SizedBox(width: 6),
                ],
              ]),
              const SizedBox(height: 6),
              Text('कदम $shownStep / $totalSteps', style: const TextStyle(fontSize: 13, color: Colors.black54)),
            ]),
          ),
          Expanded(child: step == 1 ? _step1() : step == 2 ? _step2() : _step3()),
        ]),
      ),
    );
  }

  // ───────────── कदम 1: ग्राहक या कारीगर ─────────────
  Widget _step1() => ListView(padding: const EdgeInsets.all(16), children: [
        const Text('आप ऐप में क्या करना चाहते हैं?', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('बाद में प्रोफ़ाइल में बदल सकते हैं', style: TextStyle(color: Colors.black54)),
        _bigOption('customer', '🏠', 'काम करवाना है', 'मुझे कारीगर, मज़दूर या ठेकेदार चाहिए'),
        _bigOption('worker', '🔨', 'काम करना है', 'मैं कारीगर / मज़दूर / ठेकेदार हूँ, मुझे काम चाहिए'),
        const SizedBox(height: 24),
        FilledButton(onPressed: _next, child: const Text('आगे बढ़ें →')),
      ]);

  Widget _bigOption(String value, String emoji, String title, String sub) {
    final sel = role == value;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => role = value),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: sel ? kSoft : Colors.white,
            border: Border.all(color: sel ? kGreen : const Color(0xFFDDDDDD), width: sel ? 2.5 : 1.5),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(children: [
            Text(emoji, style: const TextStyle(fontSize: 44)),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
                Text(sub, style: const TextStyle(fontSize: 14, color: Colors.black54)),
              ]),
            ),
            if (sel) const Icon(Icons.check_circle, color: kGreen, size: 28),
          ]),
        ),
      ),
    );
  }

  // ───────────── कदम 2: काम चुनें (जितने चाहें) ─────────────
  Widget _step2() {
    final q = skillQuery.trim();
    final matches = q.isEmpty ? null : searchCategories(q).map((c) => c.id).toSet();
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 16), children: [
          const Text('आप कौन-कौन से काम करते हैं?', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
          const Text('जितने चाहें चुनें। पहला चुना काम ⭐ मुख्य बनेगा।', style: TextStyle(color: Colors.black54)),
          const SizedBox(height: 10),
          TextField(
            onChanged: (v) => setState(() => skillQuery = v),
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'काम खोजें'),
          ),
          for (final s in sections)
            if (matches == null || s.items.any((c) => matches.contains(c.id))) ...[
              SectionTitle('${s.emoji} ${s.name}'),
              GridView.count(
                crossAxisCount: 4,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 8,
                childAspectRatio: .82,
                children: [
                  for (final c in s.items)
                    if (matches == null || matches.contains(c.id))
                      CategoryTile(
                        c,
                        selected: skills.contains(c.id),
                        main: skills.isNotEmpty && skills.first == c.id,
                        onTap: () => setState(() {
                          skills.contains(c.id) ? skills.remove(c.id) : skills.add(c.id);
                        }),
                      ),
                ],
              ),
            ],
        ]),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: Color(0xFFEEEEEE)))),
        child: SafeArea(
          top: false,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              skills.isEmpty ? 'अभी कोई काम नहीं चुना' : 'चुने हुए: ${skills.length} काम · ⭐ ${categoryById(skills.first).name}',
              style: const TextStyle(fontSize: 14, color: Colors.black54),
            ),
            const SizedBox(height: 8),
            FilledButton(onPressed: _next, child: const Text('आगे बढ़ें →')),
          ]),
        ),
      ),
    ]);
  }

  // ───────────── कदम 3: अपने बारे में ─────────────
  Widget _step3() => ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
        const Text('अपने बारे में बताएँ', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Row(children: [
          GestureDetector(
            onTap: _pickPhoto,
            child: photo.isEmpty
                ? Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: kSoft,
                      shape: BoxShape.circle,
                      border: Border.all(color: kGreen, width: 2),
                    ),
                    child: const Icon(Icons.add_a_photo, color: kGreen, size: 32),
                  )
                : Avatar(name: name.text, photo: photo, size: 84),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: TextField(
              controller: name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'नाम *'),
              onChanged: (_) => setState(() {}),
            ),
          ),
        ]),
        if (worker)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text('फ़ोटो ज़रूरी है *', style: TextStyle(fontSize: 12, color: Colors.black54)),
          ),
        if (worker) ...[
          const SectionTitle('हर काम का रेट *'),
          for (final s in skills) _rateRow(s),
          const SizedBox(height: 14),
          TextField(
            controller: experience,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'अनुभव (कितने साल) *', suffixText: 'साल'),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: about,
            maxLines: 3,
            maxLength: 300,
            decoration: const InputDecoration(labelText: 'अपने काम के बारे में (ज़रूरी नहीं)', alignLabelWithHint: true),
          ),
        ],
        const SectionTitle('पता *'),
        LocationPicker(initial: address, onChanged: (a) => address = a),
        if (isNew) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.fromLTRB(4, 4, 12, 8),
            decoration: BoxDecoration(
              color: const Color(0xFFFAFAFA),
              border: Border.all(color: const Color(0xFFEEEEEE)),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(children: [
              _check(adult, (v) => setState(() => adult = v), const Text.rich(TextSpan(children: [
                TextSpan(text: 'मेरी उम्र '),
                TextSpan(text: '18 साल या उससे ज़्यादा', style: TextStyle(fontWeight: FontWeight.bold)),
                TextSpan(text: ' है'),
              ]))),
              _check(terms, (v) => setState(() => terms = v), Wrap(children: [
                const Text('मैं '),
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PolicyScreen())),
                  child: const Text('नियम-शर्तें और प्राइवेसी पॉलिसी',
                      style: TextStyle(color: kGreen, decoration: TextDecoration.underline)),
                ),
                const Text(' से सहमत हूँ'),
              ])),
              _check(visible, (v) => setState(() => visible = v),
                  const Text('मेरा नाम, काम, गाँव और कॉल बटन ऐप में दूसरों को दिखेगा – मैं इसके लिए राज़ी हूँ')),
            ]),
          ),
          if (!adult)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('⚠️ आईडी बनाने के लिए 18+ होना ज़रूरी है', style: TextStyle(color: kRed, fontSize: 13)),
            ),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: saving || (isNew && !(adult && terms && visible)) ? null : _save,
          child: saving
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3))
              : Text(isNew ? 'आईडी बनाएँ ✔' : 'सेव करें ✔'),
        ),
      ]);

  Widget _check(bool v, ValueChanged<bool> on, Widget label) => InkWell(
        onTap: () => on(!v),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Checkbox(value: v, onChanged: (x) => on(x ?? false), activeColor: kGreen),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: 12), child: label)),
          ]),
        ),
      );

  Widget _rateRow(String id) {
    final c = categoryById(id);
    final isMain = skills.first == id;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF0F0F0)))),
      child: Row(children: [
        Text(c.emoji, style: const TextStyle(fontSize: 26)),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(c.name, style: const TextStyle(fontSize: 15)),
            if (isMain)
              Container(
                margin: const EdgeInsets.only(top: 3),
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(8)),
                child: const Text('⭐ मुख्य', style: TextStyle(color: Colors.white, fontSize: 11)),
              )
            else
              GestureDetector(
                onTap: () => setState(() {
                  skills.remove(id);
                  skills.insert(0, id);
                }),
                child: const Padding(
                  padding: EdgeInsets.only(top: 3),
                  child: Text('⭐ मुख्य बनाएँ', style: TextStyle(color: kGreen, fontSize: 12)),
                ),
              ),
          ]),
        ),
        SizedBox(
          width: 120,
          child: TextField(
            controller: _rate(id),
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(prefixText: '₹ ', suffixText: '/दिन', isDense: true),
          ),
        ),
      ]),
    );
  }
}
