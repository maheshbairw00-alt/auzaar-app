import 'package:flutter/material.dart';

import '../data/districts.dart';
import '../models/models.dart';
import '../services/db.dart';
import 'common.dart';

/// ज़िला › तहसील › गाँव चुनने वाला। लिस्ट में न हो तो खुद जोड़ सकते हैं।
class LocationPicker extends StatefulWidget {
  final Address? initial;
  final ValueChanged<Address?> onChanged;
  const LocationPicker({super.key, this.initial, required this.onChanged});

  @override
  State<LocationPicker> createState() => _LocationPickerState();
}

class _LocationPickerState extends State<LocationPicker> {
  Place? district, tehsil, village;

  @override
  void initState() {
    super.initState();
    final a = widget.initial;
    if (a != null && a.isComplete) {
      district = Place(a.districtId, a.districtName);
      tehsil = Place(a.tehsilId, a.tehsilName);
      village = Place(a.villageId, a.villageName);
    }
  }

  void _emit() {
    if (district != null && tehsil != null && village != null) {
      widget.onChanged(Address(
        districtId: district!.id,
        districtName: district!.name,
        tehsilId: tehsil!.id,
        tehsilName: tehsil!.name,
        villageId: village!.id,
        villageName: village!.name,
      ));
    } else {
      widget.onChanged(null);
    }
  }

  Future<void> _pickDistrict() async {
    final p = await showPlaceSheet(
      context,
      title: 'ज़िला चुनें',
      loader: () async => [for (final d in districts) Place(d.id, d.name)],
    );
    if (p == null) return;
    setState(() {
      district = p;
      tehsil = null;
      village = null;
    });
    _emit();
  }

  Future<void> _pickTehsil() async {
    if (district == null) return;
    final d = district!;
    final p = await showPlaceSheet(
      context,
      title: 'तहसील चुनें · ${d.name}',
      loader: () => Db.i.tehsils(d.id),
      addLabel: 'मेरी तहसील लिस्ट में नहीं है',
      onAdd: (name) => Db.i.addTehsil(d.id, name),
    );
    if (p == null) return;
    setState(() {
      tehsil = p;
      village = null;
    });
    _emit();
  }

  Future<void> _pickVillage() async {
    if (district == null || tehsil == null) return;
    final d = district!, t = tehsil!;
    final p = await showPlaceSheet(
      context,
      title: 'गाँव चुनें · तहसील ${t.name}',
      loader: () => Db.i.villages(t.id),
      addLabel: 'मेरा गाँव लिस्ट में नहीं है',
      onAdd: (name) => Db.i.addVillage(d.id, t.id, name),
    );
    if (p == null) return;
    setState(() => village = p);
    _emit();
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        _field('ज़िला', district?.name, _pickDistrict, true),
        const SizedBox(height: 10),
        _field('तहसील', tehsil?.name, _pickTehsil, district != null),
        const SizedBox(height: 10),
        _field('गाँव', village?.name, _pickVillage, tehsil != null),
      ]);

  Widget _field(String label, String? value, VoidCallback onTap, bool enabled) => InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: '$label *',
            enabled: enabled,
            suffixIcon: const Icon(Icons.arrow_drop_down),
          ),
          child: Text(value ?? 'चुनें',
              style: TextStyle(fontSize: 16, color: value == null ? Colors.black45 : Colors.black87)),
        ),
      );
}

/// नीचे से खुलने वाली खोज-लिस्ट
Future<Place?> showPlaceSheet(
  BuildContext context, {
  required String title,
  required Future<List<Place>> Function() loader,
  String? addLabel,
  Future<Place> Function(String name)? onAdd,
}) {
  return showModalBottomSheet<Place>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => _PlaceSheet(title: title, loader: loader, addLabel: addLabel, onAdd: onAdd),
  );
}

class _PlaceSheet extends StatefulWidget {
  final String title;
  final Future<List<Place>> Function() loader;
  final String? addLabel;
  final Future<Place> Function(String name)? onAdd;
  const _PlaceSheet({required this.title, required this.loader, this.addLabel, this.onAdd});

  @override
  State<_PlaceSheet> createState() => _PlaceSheetState();
}

class _PlaceSheetState extends State<_PlaceSheet> {
  List<Place>? all;
  String q = '';
  String? error;

  @override
  void initState() {
    super.initState();
    widget.loader().then((l) {
      if (mounted) setState(() => all = l);
    }).catchError((e) {
      if (mounted) setState(() => error = 'लोड नहीं हुआ, इंटरनेट देखें');
    });
  }

  Future<void> _add() async {
    final ctrl = TextEditingController(text: q);
    final name = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(widget.addLabel ?? ''),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'नाम हिंदी में लिखें'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('रद्द')),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
            onPressed: () => Navigator.pop(c, ctrl.text.trim()),
            child: const Text('जोड़ें'),
          ),
        ],
      ),
    );
    if (name == null || name.length < 2 || widget.onAdd == null) return;
    try {
      final p = await widget.onAdd!(name);
      if (mounted) Navigator.pop(context, p);
    } catch (_) {
      if (mounted) toast(context, 'जोड़ नहीं पाए, फिर कोशिश करें');
    }
  }

  @override
  Widget build(BuildContext context) {
    final ql = q.toLowerCase();
    final list = (all ?? [])
        .where((p) => q.isEmpty || p.name.contains(q) || p.alt.toLowerCase().contains(ql))
        .toList();
    // जो नाम से शुरू हों, वो ऊपर
    if (q.isNotEmpty) {
      int r(Place p) => (p.name.startsWith(q) || p.alt.toLowerCase().startsWith(ql)) ? 0 : 1;
      list.sort((a, b) => r(a) - r(b));
    }
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * .8,
        child: Column(children: [
          const SizedBox(height: 10),
          Container(width: 44, height: 5, decoration: BoxDecoration(color: Colors.black26, borderRadius: BorderRadius.circular(3))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => q = v.trim()),
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'नाम लिखकर खोजें (हिंदी या English)'),
            ),
          ),
          Expanded(
            child: error != null
                ? Centered(error!)
                : all == null
                    ? const Centered('लोड हो रहा है…', loading: true)
                    : list.isEmpty
                        ? const Padding(
                            padding: EdgeInsets.all(20),
                            child: Text('कुछ नहीं मिला – नीचे से जोड़ सकते हैं', textAlign: TextAlign.center),
                          )
                        : ListView.builder(
                            itemCount: list.length,
                            itemBuilder: (context, k) {
                              final p = list[k];
                              final showAlt = p.alt.isNotEmpty && p.alt != p.name;
                              return ListTile(
                                title: Text(p.name, style: const TextStyle(fontSize: 17)),
                                subtitle: showAlt ? Text(p.alt, style: const TextStyle(color: Colors.black45)) : null,
                                onTap: () => Navigator.pop(context, p),
                              );
                            },
                          ),
          ),
          if (widget.addLabel != null)
            SafeArea(
              top: false,
              child: TextButton.icon(
                onPressed: _add,
                icon: const Icon(Icons.add_location_alt_outlined),
                label: Text(widget.addLabel!, style: const TextStyle(fontSize: 15)),
              ),
            ),
        ]),
      ),
    );
  }
}
