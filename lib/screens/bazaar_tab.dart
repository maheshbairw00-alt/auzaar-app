import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_config.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import '../widgets/location_picker.dart';
import 'chat_screen.dart';
import 'worker_profile_screen.dart';

final _fs = FirebaseFirestore.instance;

int _n(dynamic v) => v is num ? v.toInt() : 0;
String _s(dynamic v) => (v ?? '').toString();
DateTime? _ts(dynamic v) => v is Timestamp ? v.toDate() : null;
List<String> _list(dynamic v) => v is List ? v.map((e) => e.toString()).toList() : <String>[];

String _rupee(int n) =>
    '₹${n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+\d$)'), (m) => '${m[1]},')}';

const _animalKinds = ['बकरी', 'बकरा', 'गाय', 'भैंस', 'भेड़', 'ऊँट', 'घोड़ा', 'मुर्गी', 'अन्य'];
const _milkKinds = ['बकरी', 'गाय', 'भैंस'];

const _shopTypes = [
  'किराना',
  'ईंट भट्टा',
  'बजरी / बद्री',
  'पत्थर',
  'सीमेंट / सरिया',
  'हार्डवेयर',
  'दवा',
  'कपड़े',
  'खेती का सामान',
  'अन्य',
];
const _licenseTypes = ['बजरी / बद्री', 'पत्थर'];

String _deliveryText(String d) {
  switch (d) {
    case 'deliver':
      return 'हम पहुँचाते हैं';
    case 'pickup':
      return 'आप खुद ले जाएँ';
    default:
      return 'पहुँचाते भी हैं, खुद भी ले जा सकते हैं';
  }
}

int _nearScore(Address mine, Address other) =>
    (other.villageId == mine.villageId ? 4 : 0) +
    (other.tehsilId == mine.tehsilId ? 2 : 0) +
    (other.districtId == mine.districtId ? 1 : 0);

// ───────────────────────── बाज़ार टैब ─────────────────────────

class _Cat {
  final String name;
  final IconData icon;
  final Color color;
  const _Cat(this.name, this.icon, this.color);
}

/// नई श्रेणी जोड़नी हो तो यहाँ एक लाइन जोड़ें (और नीचे build में उसका पेज)
const _cats = [
  _Cat('दुकानें', Icons.storefront_rounded, Color(0xFF8E24AA)),
  _Cat('पशु', Icons.pets_rounded, Color(0xFFEF6C00)),
];

class BazaarTab extends StatefulWidget {
  final AppUser me;
  const BazaarTab({super.key, required this.me});
  @override
  State<BazaarTab> createState() => _BazaarTabState();
}

class _BazaarTabState extends State<BazaarTab> {
  int cat = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('बाज़ार')),
        body: Column(children: [
          SizedBox(
            height: 94,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
              itemCount: _cats.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (context, i) {
                final c = _cats[i];
                final on = i == cat;
                return GestureDetector(
                  onTap: () => setState(() => cat = i),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    width: 92,
                    decoration: BoxDecoration(
                      color: on ? c.color.withOpacity(0.12) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: on ? c.color : const Color(0xFFE0E0E0), width: on ? 2 : 1),
                    ),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      AnimatedScale(
                        scale: on ? 1.2 : 1.0,
                        duration: const Duration(milliseconds: 400),
                        curve: Curves.elasticOut,
                        child: Icon(c.icon, color: c.color, size: 30),
                      ),
                      const SizedBox(height: 4),
                      Text(c.name,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                              color: on ? c.color : Colors.black87)),
                    ]),
                  ),
                );
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(child: cat == 0 ? ShopsList(me: widget.me) : AnimalsList(me: widget.me)),
        ]),
      );
}

// ───────────────────────── दुकानें ─────────────────────────

class _Shop {
  final String uid, name, hours, delivery, deliveryNote, license, about, photo, ownerName;
  final List<String> types;
  final Address address;
  final bool verified;
  _Shop.fromDoc(DocumentSnapshot<Map<String, dynamic>> d)
      : uid = d.id,
        name = _s(d.data()?['name']),
        hours = _s(d.data()?['hours']),
        delivery = _s(d.data()?['delivery']),
        deliveryNote = _s(d.data()?['deliveryNote']),
        license = _s(d.data()?['license']),
        about = _s(d.data()?['about']),
        photo = _s(d.data()?['photo']),
        ownerName = _s(d.data()?['ownerName']),
        types = _list(d.data()?['types']),
        address = Address.fromMap(d.data() ?? {}),
        verified = d.data()?['verified'] == true;
}

class ShopsList extends StatefulWidget {
  final AppUser me;
  const ShopsList({super.key, required this.me});
  @override
  State<ShopsList> createState() => _ShopsListState();
}

class _ShopsListState extends State<ShopsList> {
  String filter = '';

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _fs.collection('shops').limit(200).snapshots(),
        builder: (context, s) {
          if (s.hasError) return const Centered('दुकानें लोड नहीं हुईं');
          if (!s.hasData) return const Centered('लोड हो रही हैं…', loading: true);
          final all = s.data!.docs.map(_Shop.fromDoc).toList();
          final mine = all.where((x) => x.uid == Db.i.uid).toList();
          final list = all
              .where((x) => x.uid != Db.i.uid && (filter.isEmpty || x.types.contains(filter)))
              .toList()
            ..sort((a, b) {
              final c = _nearScore(widget.me.address, b.address).compareTo(_nearScore(widget.me.address, a.address));
              return c != 0 ? c : a.name.compareTo(b.name);
            });
          return ListView(padding: const EdgeInsets.all(12), children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF8E24AA), minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.storefront_rounded),
              label: Text(mine.isEmpty ? 'अपनी दुकान खोलें' : 'मेरी दुकान सँभालें'),
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => mine.isEmpty
                          ? ShopFormScreen(me: widget.me)
                          : ShopScreen(me: widget.me, shopUid: Db.i.uid))),
            ),
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final t in ['', ..._shopTypes])
                  Padding(
                    padding: const EdgeInsets.only(right: 8, top: 10),
                    child: ChoiceChip(
                      label: Text(t.isEmpty ? 'सब' : t),
                      selected: filter == t,
                      onSelected: (_) => setState(() => filter = t),
                    ),
                  ),
              ]),
            ),
            if (list.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 40),
                child: Centered('अभी कोई दुकान नहीं।\nपहली दुकान आप खोलें।'),
              ),
            for (final x in list)
              Card(
                elevation: 0,
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                    side: const BorderSide(color: Color(0xFFE6E6E6)), borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(10),
                  leading: x.photo.isNotEmpty
                      ? SizedBox(width: 56, height: 56, child: Base64Image(x.photo, height: 56))
                      : Container(
                          width: 56,
                          height: 56,
                          decoration: BoxDecoration(
                              color: const Color(0xFFF3E5F5), borderRadius: BorderRadius.circular(12)),
                          child: const Icon(Icons.storefront_rounded, color: Color(0xFF8E24AA), size: 30)),
                  title: Row(children: [
                    Flexible(
                        child: Text(x.name,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.bold))),
                    if (x.verified) const Padding(
                        padding: EdgeInsets.only(left: 4),
                        child: Icon(Icons.verified, size: 18, color: Color(0xFF1565C0))),
                  ]),
                  subtitle: Text('${x.types.join(', ')}\n📍 ${x.address.short}'),
                  isThreeLine: true,
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => ShopScreen(me: widget.me, shopUid: x.uid))),
                ),
              ),
          ]);
        },
      );
}

class ShopScreen extends StatelessWidget {
  final AppUser me;
  final String shopUid;
  const ShopScreen({super.key, required this.me, required this.shopUid});

  bool get isMine => shopUid == Db.i.uid;

  Future<void> _addProduct(BuildContext context, {DocumentSnapshot<Map<String, dynamic>>? old}) async {
    final r = await showDialog<Map<String, dynamic>>(
        context: context, builder: (_) => _ProductDialog(old: old?.data()));
    if (r == null) return;
    final col = _fs.collection('shops').doc(shopUid).collection('products');
    r['updatedAt'] = FieldValue.serverTimestamp();
    if (old == null) {
      await col.add(r);
    } else {
      await old.reference.update(r);
    }
  }

  Future<void> _order(BuildContext context, _Shop shop) async {
    final c = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('ऑर्डर भेजें'),
        content: TextField(
          controller: c,
          maxLines: 4,
          autofocus: true,
          decoration: const InputDecoration(
              hintText: 'क्या चाहिए, कितना, कहाँ पहुँचाना है और कब तक'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(d), child: const Text('रहने दें')),
          FilledButton(onPressed: () => Navigator.pop(d, c.text.trim()), child: const Text('चैट में भेजें')),
        ],
      ),
    );
    if (text == null || text.isEmpty || !context.mounted) return;
    openChat(context, me, shop.uid, draft: 'नमस्ते, औज़ार ऐप से ऑर्डर:\n$text');
  }

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _fs.collection('shops').doc(shopUid).snapshots(),
        builder: (context, s) {
          if (s.hasError) return Scaffold(appBar: AppBar(), body: const Centered('दुकान नहीं खुली'));
          if (!s.hasData) return Scaffold(appBar: AppBar(), body: const Centered('लोड हो रहा है…', loading: true));
          if (!s.data!.exists) return Scaffold(appBar: AppBar(), body: const Centered('ये दुकान अब नहीं है'));
          final shop = _Shop.fromDoc(s.data!);
          return Scaffold(
            appBar: AppBar(title: Text(shop.name), actions: [
              if (isMine)
                IconButton(
                  tooltip: 'दुकान बदलें',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                      context, MaterialPageRoute(builder: (_) => ShopFormScreen(me: me, existing: shop))),
                ),
            ]),
            floatingActionButton: isMine
                ? FloatingActionButton.extended(
                    backgroundColor: const Color(0xFF8E24AA),
                    foregroundColor: Colors.white,
                    onPressed: () => _addProduct(context),
                    icon: const Icon(Icons.add),
                    label: const Text('सामान जोड़ें'),
                  )
                : null,
            body: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 90), children: [
              Row(children: [
                if (shop.photo.isNotEmpty)
                  SizedBox(width: 72, height: 72, child: Base64Image(shop.photo, height: 72))
                else
                  Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                          color: const Color(0xFFF3E5F5), borderRadius: BorderRadius.circular(14)),
                      child: const Icon(Icons.storefront_rounded, color: Color(0xFF8E24AA), size: 38)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Flexible(
                          child: Text(shop.name,
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold))),
                      if (shop.verified)
                        const Padding(
                            padding: EdgeInsets.only(left: 4),
                            child: Icon(Icons.verified, size: 20, color: Color(0xFF1565C0))),
                    ]),
                    Text('📍 ${shop.address.short}', style: const TextStyle(color: Colors.black54)),
                    if (shop.hours.isNotEmpty) Text('🕐 ${shop.hours}', style: const TextStyle(color: Colors.black54)),
                  ]),
                ),
              ]),
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final t in shop.types) Chip2(t, bg: const Color(0xFFF3E5F5), fg: const Color(0xFF6A1B9A)),
              ]),
              const SizedBox(height: 10),
              Chip2('🚚 ${_deliveryText(shop.delivery)}', bg: kSoft, fg: kDark),
              if (shop.deliveryNote.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(shop.deliveryNote, style: const TextStyle(color: Colors.black87))),
              if (shop.license.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('लाइसेंस / खान नंबर: ${shop.license}',
                        style: const TextStyle(color: Colors.black87))),
              if (shop.about.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(shop.about, style: const TextStyle(height: 1.4, color: Colors.black87))),
              StreamBuilder<bool>(
                stream: watchIsAdmin(),
                builder: (context, a) => a.data == true
                    ? SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('वेरिफ़ाई (एडमिन)'),
                        value: shop.verified,
                        onChanged: (v) => _fs.collection('shops').doc(shop.uid).update({'verified': v}),
                      )
                    : const SizedBox.shrink(),
              ),
              if (!isMine) ...[
                const SizedBox(height: 12),
                StreamBuilder<AppUser?>(
                  stream: Db.i.watchUser(shop.uid),
                  builder: (context, us) => ContactButtons(
                    otherUid: shop.uid,
                    user: us.data,
                    onChat: () => openChat(context, me, shop.uid),
                    message: 'नमस्ते, औज़ार ऐप पर आपकी दुकान ${shop.name} देखी।',
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF8E24AA), minimumSize: const Size.fromHeight(50)),
                  icon: const Icon(Icons.edit_note),
                  label: const Text('ऑर्डर / पर्ची भेजें'),
                  onPressed: () => _order(context, shop),
                ),
                TextButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: me, userId: shop.uid))),
                  child: Text('${shop.ownerName.isEmpty ? 'दुकानदार' : shop.ownerName} की प्रोफ़ाइल देखें'),
                ),
              ],
              const SectionTitle('सामान और भाव'),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _fs.collection('shops').doc(shopUid).collection('products').snapshots(),
                builder: (context, ps) {
                  if (ps.hasError) return const Centered('सामान लोड नहीं हुआ');
                  if (!ps.hasData) return const Centered('लोड हो रहा है…', loading: true);
                  final docs = ps.data!.docs.toList()
                    ..sort((a, b) => _s(a.data()['name']).compareTo(_s(b.data()['name'])));
                  if (docs.isEmpty) {
                    return Padding(
                        padding: const EdgeInsets.all(20),
                        child: Centered(isMine ? 'नीचे "सामान जोड़ें" से अपना सामान और भाव डालें।' : 'अभी सामान की लिस्ट नहीं डाली।'));
                  }
                  return Column(children: [
                    for (final d in docs)
                      Container(
                        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFEEEEEE)))),
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(_s(d.data()['name']), style: const TextStyle(fontWeight: FontWeight.w600)),
                          subtitle: Text([
                            if (_s(d.data()['category']).isNotEmpty) _s(d.data()['category']),
                            if (_ts(d.data()['updatedAt']) != null) 'आख़िरी बदलाव: ${timeAgo(_ts(d.data()['updatedAt']))}',
                          ].join(' · ')),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            Text('${_rupee(_n(d.data()['price']))}${_s(d.data()['unit']).isEmpty ? '' : ' / ${_s(d.data()['unit'])}'}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: kDark)),
                            if (isMine) ...[
                              IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 20),
                                  onPressed: () => _addProduct(context, old: d)),
                              IconButton(
                                  icon: const Icon(Icons.delete_outline, size: 20, color: kRed),
                                  onPressed: () async {
                                    if (await confirm(context, 'सामान हटाएँ?', _s(d.data()['name']),
                                        yes: 'हटाएँ', color: kRed)) {
                                      await d.reference.delete();
                                    }
                                  }),
                            ] else
                              TextButton(
                                onPressed: () => openChat(context, me, shop.uid,
                                    draft:
                                        'नमस्ते, मुझे ${_s(d.data()['name'])} चाहिए (${_rupee(_n(d.data()['price']))}${_s(d.data()['unit']).isEmpty ? '' : ' / ${_s(d.data()['unit'])}'})।'),
                                child: const Text('ऑर्डर'),
                              ),
                          ]),
                        ),
                      ),
                  ]);
                },
              ),
            ]),
          );
        },
      );
}

class _ProductDialog extends StatefulWidget {
  final Map<String, dynamic>? old;
  const _ProductDialog({this.old});
  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  late final name = TextEditingController(text: _s(widget.old?['name']));
  late final price = TextEditingController(text: widget.old == null ? '' : '${_n(widget.old!['price'])}');
  late final unit = TextEditingController(text: _s(widget.old?['unit']));
  late final category = TextEditingController(text: _s(widget.old?['category']));

  @override
  void dispose() {
    name.dispose();
    price.dispose();
    unit.dispose();
    category.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.old == null ? 'सामान जोड़ें' : 'सामान बदलें'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'सामान का नाम *')),
            TextField(
                controller: price,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'भाव *', prefixText: '₹ ')),
            TextField(
                controller: unit,
                decoration: const InputDecoration(labelText: 'किस हिसाब से (जैसे: ट्रॉली, हज़ार, किलो)')),
            TextField(
                controller: category,
                decoration: const InputDecoration(labelText: 'किस तरह का (जैसे: किराना, हार्डवेयर)')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('रहने दें')),
          FilledButton(
            onPressed: () {
              final p = int.tryParse(price.text.trim()) ?? 0;
              if (name.text.trim().isEmpty || p <= 0) {
                toast(context, 'नाम और भाव डालें');
                return;
              }
              Navigator.pop(context, {
                'name': name.text.trim(),
                'price': p,
                'unit': unit.text.trim(),
                'category': category.text.trim(),
              });
            },
            child: const Text('सेव करें'),
          ),
        ],
      );
}

class ShopFormScreen extends StatefulWidget {
  final AppUser me;
  final _Shop? existing;
  const ShopFormScreen({super.key, required this.me, this.existing});
  @override
  State<ShopFormScreen> createState() => _ShopFormScreenState();
}

class _ShopFormScreenState extends State<ShopFormScreen> {
  late final name = TextEditingController(text: widget.existing?.name ?? '');
  late final hours = TextEditingController(text: widget.existing?.hours ?? '');
  late final deliveryNote = TextEditingController(text: widget.existing?.deliveryNote ?? '');
  late final license = TextEditingController(text: widget.existing?.license ?? '');
  late final about = TextEditingController(text: widget.existing?.about ?? '');
  late final Set<String> types = {...?widget.existing?.types};
  late String delivery = (widget.existing?.delivery.isNotEmpty ?? false) ? widget.existing!.delivery : 'both';
  late String photo = widget.existing?.photo ?? '';
  late Address? address =
      (widget.existing?.address.isComplete ?? false) ? widget.existing!.address : (widget.me.address.isComplete ? widget.me.address : null);
  bool busy = false;

  bool get needLicense => types.any(_licenseTypes.contains);

  Future<void> _save() async {
    if (name.text.trim().length < 2) return toast(context, 'दुकान का नाम लिखें');
    if (types.isEmpty) return toast(context, 'दुकान की तरह चुनें');
    if (needLicense && license.text.trim().isEmpty) {
      return toast(context, 'बजरी / पत्थर के लिए लाइसेंस या खान नंबर ज़रूरी है');
    }
    if (address == null) return toast(context, 'जगह चुनें');
    setState(() => busy = true);
    try {
      final ref = _fs.collection('shops').doc(Db.i.uid);
      final ex = await ref.get();
      final data = <String, dynamic>{
        'name': name.text.trim(),
        'types': types.toList(),
        'hours': hours.text.trim(),
        'delivery': delivery,
        'deliveryNote': deliveryNote.text.trim(),
        'license': needLicense ? license.text.trim() : '',
        'about': about.text.trim(),
        'photo': photo,
        'ownerName': widget.me.name,
        ...address!.toMap(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      if (ex.exists) {
        await ref.update(data);
      } else {
        await ref.set({...data, 'verified': false, 'createdAt': FieldValue.serverTimestamp()});
      }
      if (!mounted) return;
      toast(context, 'दुकान सेव हो गई');
      Navigator.pop(context);
      if (widget.existing == null) {
        Navigator.push(context, MaterialPageRoute(builder: (_) => ShopScreen(me: widget.me, shopUid: Db.i.uid)));
      }
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, 'सेव नहीं हुई: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.existing == null ? 'अपनी दुकान खोलें' : 'दुकान बदलें')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          Row(children: [
            if (photo.isNotEmpty)
              SizedBox(width: 80, height: 80, child: Base64Image(photo, height: 80))
            else
              Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(color: const Color(0xFFF3E5F5), borderRadius: BorderRadius.circular(14)),
                  child: const Icon(Icons.storefront_rounded, color: Color(0xFF8E24AA), size: 40)),
            const SizedBox(width: 12),
            OutlinedButton.icon(
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(photo.isEmpty ? 'दुकान की फ़ोटो' : 'फ़ोटो बदलें'),
              onPressed: () async {
                final p = await pickPhoto(camera: false, maxWidth: 500, quality: 55);
                if (p != null) setState(() => photo = p);
              },
            ),
          ]),
          const SizedBox(height: 14),
          TextField(controller: name, maxLength: 50, decoration: const InputDecoration(labelText: 'दुकान का नाम *')),
          const Text('दुकान में क्या-क्या बिकता है? * (एक से ज़्यादा चुन सकते हैं)',
              style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final t in _shopTypes)
              FilterChip(
                label: Text(t),
                selected: types.contains(t),
                onSelected: (v) => setState(() => v ? types.add(t) : types.remove(t)),
              ),
          ]),
          if (needLicense)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: TextField(
                  controller: license,
                  decoration: const InputDecoration(labelText: 'लाइसेंस या खान का नंबर *')),
            ),
          const SizedBox(height: 12),
          TextField(
              controller: hours,
              decoration: const InputDecoration(labelText: 'खुलने का समय (जैसे: सुबह 7 से रात 9)')),
          const SizedBox(height: 14),
          const Text('सामान कैसे पहुँचेगा?', style: TextStyle(fontWeight: FontWeight.w600)),
          RadioListTile<String>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: 'deliver',
              groupValue: delivery,
              onChanged: (v) => setState(() => delivery = v ?? 'both'),
              title: const Text('हम अपनी गाड़ी से पहुँचाते हैं')),
          RadioListTile<String>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: 'pickup',
              groupValue: delivery,
              onChanged: (v) => setState(() => delivery = v ?? 'both'),
              title: const Text('ग्राहक अपनी गाड़ी से खुद ले जाए')),
          RadioListTile<String>(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: 'both',
              groupValue: delivery,
              onChanged: (v) => setState(() => delivery = v ?? 'both'),
              title: const Text('दोनों')),
          TextField(
              controller: deliveryNote,
              decoration: const InputDecoration(labelText: 'गाड़ी का किराया / कितनी दूर तक (जैसे: 10 किमी तक ₹500)')),
          const SizedBox(height: 12),
          TextField(
              controller: about,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'दुकान के बारे में (ज़रूरी नहीं)')),
          const SectionTitle('दुकान की जगह *'),
          LocationPicker(initial: address, onChanged: (a) => address = a),
          const SizedBox(height: 18),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF8E24AA), minimumSize: const Size.fromHeight(52)),
            onPressed: busy ? null : _save,
            child: Text(busy ? 'सेव हो रही है…' : 'सेव करें'),
          ),
        ]),
      );
}

// ───────────────────────── पशु ─────────────────────────

class _Listing {
  final String id, ownerUid, ownerName, kind, age, milk, details, status;
  final int price;
  final List<String> images;
  final Address address;
  final DateTime? createdAt;
  _Listing.fromDoc(DocumentSnapshot<Map<String, dynamic>> d)
      : id = d.id,
        ownerUid = _s(d.data()?['ownerUid']),
        ownerName = _s(d.data()?['ownerName']),
        kind = _s(d.data()?['kind']),
        age = _s(d.data()?['age']),
        milk = _s(d.data()?['milk']),
        details = _s(d.data()?['details']),
        status = _s(d.data()?['status']),
        price = _n(d.data()?['price']),
        images = _list(d.data()?['images']),
        address = Address.fromMap(d.data() ?? {}),
        createdAt = _ts(d.data()?['createdAt']);
}

class AnimalsList extends StatefulWidget {
  final AppUser me;
  const AnimalsList({super.key, required this.me});
  @override
  State<AnimalsList> createState() => _AnimalsListState();
}

class _AnimalsListState extends State<AnimalsList> {
  String filter = '';

  @override
  Widget build(BuildContext context) => StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _fs.collection('listings').where('cat', isEqualTo: 'animal').limit(200).snapshots(),
        builder: (context, s) {
          if (s.hasError) return const Centered('पशु लोड नहीं हुए');
          if (!s.hasData) return const Centered('लोड हो रहा है…', loading: true);
          final list = s.data!.docs
              .map(_Listing.fromDoc)
              .where((x) => x.status == 'open' && (filter.isEmpty || x.kind == filter))
              .toList()
            ..sort((a, b) {
              final c = _nearScore(widget.me.address, b.address).compareTo(_nearScore(widget.me.address, a.address));
              if (c != 0) return c;
              return (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100));
            });
          return ListView(padding: const EdgeInsets.all(12), children: [
            FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFFEF6C00), minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('पशु बेचें'),
              onPressed: () => Navigator.push(
                  context, MaterialPageRoute(builder: (_) => SellAnimalScreen(me: widget.me))),
            ),
            SizedBox(
              height: 52,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final t in ['', ..._animalKinds])
                  Padding(
                    padding: const EdgeInsets.only(right: 8, top: 10),
                    child: ChoiceChip(
                      label: Text(t.isEmpty ? 'सब' : t),
                      selected: filter == t,
                      onSelected: (_) => setState(() => filter = t),
                    ),
                  ),
              ]),
            ),
            if (list.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 40), child: Centered('अभी कोई पशु बिक्री पर नहीं।')),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 0.78,
              children: [
                for (final x in list)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.push(context,
                        MaterialPageRoute(builder: (_) => AnimalDetailScreen(me: widget.me, id: x.id))),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Expanded(
                        child: SizedBox(
                          width: double.infinity,
                          child: x.images.isEmpty
                              ? Container(
                                  decoration: BoxDecoration(
                                      color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(10)),
                                  child: const Icon(Icons.pets_rounded, color: Color(0xFFEF6C00), size: 40))
                              : Base64Image(x.images.first),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text('${_rupee(x.price)} · ${x.kind}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      Text('${x.address.villageName} · ${timeAgo(x.createdAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Colors.black54)),
                    ]),
                  ),
              ],
            ),
          ]);
        },
      );
}

class AnimalDetailScreen extends StatelessWidget {
  final AppUser me;
  final String id;
  const AnimalDetailScreen({super.key, required this.me, required this.id});

  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _fs.collection('listings').doc(id).snapshots(),
        builder: (context, s) {
          if (s.hasError) return Scaffold(appBar: AppBar(), body: const Centered('नहीं खुला'));
          if (!s.hasData) return Scaffold(appBar: AppBar(), body: const Centered('लोड हो रहा है…', loading: true));
          if (!s.data!.exists) return Scaffold(appBar: AppBar(), body: const Centered('ये पोस्ट अब नहीं है'));
          final x = _Listing.fromDoc(s.data!);
          final mine = x.ownerUid == Db.i.uid;
          return Scaffold(
            appBar: AppBar(title: Text(x.kind)),
            body: ListView(padding: const EdgeInsets.all(14), children: [
              SizedBox(
                height: 230,
                child: x.images.isEmpty
                    ? Container(
                        decoration: BoxDecoration(
                            color: const Color(0xFFFFF3E0), borderRadius: BorderRadius.circular(12)),
                        child: const Icon(Icons.pets_rounded, color: Color(0xFFEF6C00), size: 60))
                    : ListView(scrollDirection: Axis.horizontal, children: [
                        for (final im in x.images)
                          Container(
                              width: 300,
                              margin: const EdgeInsets.only(right: 8),
                              child: Base64Image(im, height: 230)),
                      ]),
              ),
              const SizedBox(height: 12),
              Text(_rupee(x.price), style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: kDark)),
              Text(x.kind, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              Wrap(spacing: 6, runSpacing: 6, children: [
                if (x.age.isNotEmpty) Chip2('उम्र: ${x.age}', bg: const Color(0xFFFFF3E0), fg: const Color(0xFFE65100)),
                if (x.milk.isNotEmpty) Chip2('दूध: ${x.milk}', bg: const Color(0xFFFFF3E0), fg: const Color(0xFFE65100)),
                if (x.status == 'sold') const Chip2('बिक गया', bg: Color(0xFFEEEEEE), fg: Color(0xFF666666)),
              ]),
              const SizedBox(height: 6),
              Text('📍 ${x.address.full}', style: const TextStyle(color: Colors.black54)),
              Text(timeAgo(x.createdAt), style: const TextStyle(fontSize: 12, color: Colors.black45)),
              if (x.details.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(x.details, style: const TextStyle(height: 1.5, fontSize: 15))),
              const SizedBox(height: 14),
              if (!mine && x.status == 'open')
                StreamBuilder<AppUser?>(
                  stream: Db.i.watchUser(x.ownerUid),
                  builder: (context, us) => ContactButtons(
                    otherUid: x.ownerUid,
                    user: us.data,
                    onChat: () => openChat(context, me, x.ownerUid,
                        draft: 'नमस्ते ${x.ownerName} जी, औज़ार ऐप पर आपका ${x.kind} (${_rupee(x.price)}) देखा। अभी उपलब्ध है?'),
                    message: 'नमस्ते, औज़ार ऐप पर आपका ${x.kind} देखा। अभी उपलब्ध है?',
                  ),
                ),
              if (!mine)
                TextButton(
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => WorkerProfileScreen(me: me, userId: x.ownerUid))),
                  child: Text('${x.ownerName.isEmpty ? 'बेचने वाले' : x.ownerName} की प्रोफ़ाइल देखें'),
                ),
              if (mine) ...[
                if (x.status == 'open')
                  FilledButton.icon(
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('बिक गया'),
                    onPressed: () => _fs.collection('listings').doc(id).update({'status': 'sold'}),
                  ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(foregroundColor: kRed),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('पोस्ट हटाएँ'),
                  onPressed: () async {
                    if (await confirm(context, 'पोस्ट हटाएँ?', 'ये हमेशा के लिए हट जाएगी।', yes: 'हटाएँ', color: kRed)) {
                      await _fs.collection('listings').doc(id).delete();
                      if (context.mounted) Navigator.pop(context);
                    }
                  },
                ),
              ],
            ]),
          );
        },
      );
}

class SellAnimalScreen extends StatefulWidget {
  final AppUser me;
  const SellAnimalScreen({super.key, required this.me});
  @override
  State<SellAnimalScreen> createState() => _SellAnimalScreenState();
}

class _SellAnimalScreenState extends State<SellAnimalScreen> {
  String? kind;
  final price = TextEditingController();
  final age = TextEditingController();
  final milk = TextEditingController();
  final details = TextEditingController();
  final images = <String>[];
  late Address? address = widget.me.address.isComplete ? widget.me.address : null;
  bool busy = false;

  int get _imgSize => images.fold(0, (a, b) => a + b.length);

  Future<void> _addPhotos(bool camera) async {
    if (images.length >= 3) return toast(context, 'ज़्यादा से ज़्यादा 3 फ़ोटो');
    try {
      final got = camera
          ? [if (await pickPhoto(camera: true, maxWidth: 700, quality: 50) case final p?) p]
          : await pickManyPhotos(maxWidth: 700, quality: 50);
      for (final p in got) {
        if (images.length >= 3) break;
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
    final p = int.tryParse(price.text.trim()) ?? 0;
    if (kind == null) return toast(context, 'कौन सा पशु है, चुनें');
    if (p <= 0) return toast(context, 'दाम डालें');
    if (images.isEmpty) return toast(context, 'कम से कम एक फ़ोटो डालें');
    if (address == null) return toast(context, 'जगह चुनें');
    setState(() => busy = true);
    try {
      await _fs.collection('listings').add({
        'cat': 'animal',
        'ownerUid': Db.i.uid,
        'ownerName': widget.me.name,
        'kind': kind,
        'price': p,
        'age': age.text.trim(),
        'milk': _milkKinds.contains(kind) ? milk.text.trim() : '',
        'details': details.text.trim(),
        'images': images,
        'status': 'open',
        ...address!.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (mounted) {
        toast(context, 'पशु बिक्री पर डल गया');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        setState(() => busy = false);
        toast(context, 'पोस्ट नहीं हुई: $e');
      }
    }
  }

  Widget _addBox(IconData i, String t, VoidCallback f) => InkWell(
        onTap: f,
        child: Container(
          width: 92,
          margin: const EdgeInsets.only(right: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3E0),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: const Color(0xFFEF6C00)),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(i, color: const Color(0xFFEF6C00)),
            Text(t, style: const TextStyle(fontSize: 12)),
          ]),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('पशु बेचें')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          SizedBox(
            height: 92,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (var k = 0; k < images.length; k++)
                Stack(children: [
                  Container(width: 92, margin: const EdgeInsets.only(right: 8), child: Base64Image(images[k], height: 92)),
                  Positioned(
                    right: 10,
                    top: 2,
                    child: InkWell(
                      onTap: () => setState(() => images.removeAt(k)),
                      child: const CircleAvatar(
                          radius: 11,
                          backgroundColor: Colors.black54,
                          child: Icon(Icons.close, size: 15, color: Colors.white)),
                    ),
                  ),
                ]),
              if (images.length < 3) ...[
                _addBox(Icons.photo_library_outlined, 'गैलरी', () => _addPhotos(false)),
                _addBox(Icons.photo_camera_outlined, 'कैमरा', () => _addPhotos(true)),
              ],
            ]),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 4, bottom: 12),
            child: Text('पशु की साफ़ फ़ोटो डालें (3 तक)।', style: TextStyle(fontSize: 12, color: Colors.black54)),
          ),
          const Text('कौन सा पशु? *', style: TextStyle(fontWeight: FontWeight.w600)),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final k in _animalKinds)
              ChoiceChip(label: Text(k), selected: kind == k, onSelected: (_) => setState(() => kind = k)),
          ]),
          const SizedBox(height: 12),
          TextField(
              controller: price,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'दाम *', prefixText: '₹ ')),
          TextField(controller: age, decoration: const InputDecoration(labelText: 'उम्र (जैसे: 2 साल)')),
          if (_milkKinds.contains(kind))
            TextField(
                controller: milk,
                decoration: const InputDecoration(labelText: 'रोज़ का दूध (जैसे: 8 लीटर)')),
          const SizedBox(height: 8),
          TextField(
            controller: details,
            maxLines: 4,
            minLines: 2,
            maxLength: 500,
            decoration: const InputDecoration(labelText: 'और जानकारी (ज़रूरी नहीं)', alignLabelWithHint: true),
          ),
          const SectionTitle('जगह *'),
          LocationPicker(initial: address, onChanged: (a) => address = a),
          const SizedBox(height: 16),
          FilledButton(
            style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFEF6C00), minimumSize: const Size.fromHeight(52)),
            onPressed: busy ? null : _post,
            child: Text(busy ? 'डाल रहे हैं…' : 'बिक्री के लिए डालें'),
          ),
        ]),
      );
}
