import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;

import '../data/admin_config.dart';
import '../data/categories.dart';
import '../models/models.dart';

/// एडमिन की सेटिंग (घोषणा, ज़रूरी अपडेट, मेंटेनेंस) और नई श्रेणियाँ –
/// Firestore से लाइव आती हैं, बदलते ही सबके ऐप में दिखती हैं।
final appConfig = ValueNotifier<AppConfig>(const AppConfig());

/// नई श्रेणियाँ आने पर स्क्रीनें दोबारा बनें
final categoriesVersion = ValueNotifier<int>(0);

bool _started = false;

void startConfigListeners() {
  if (_started) return;
  _started = true;
  final fs = FirebaseFirestore.instance;
  fs.collection('config').doc('app').snapshots().listen(
        (s) => appConfig.value = AppConfig.fromMap(s.data()),
        onError: (_) {},
      );
  fs.collection('config').doc('categories').snapshots().listen((s) {
    final items = s.data()?['items'];
    final out = <ExtraCategory>[];
    if (items is List) {
      for (final m in items) {
        if (m is! Map) continue;
        final id = (m['id'] ?? '').toString();
        final name = (m['name'] ?? '').toString();
        if (id.isEmpty || name.isEmpty) continue;
        final kw = m['keywords'] is List
            ? (m['keywords'] as List).map((e) => e.toString()).toList()
            : <String>[];
        out.add(ExtraCategory(
          Category(id, (m['emoji'] ?? '🔹').toString(), name, kw),
          (m['section'] ?? 'sewa').toString(),
        ));
      }
    }
    extraCategories = out;
    categoriesVersion.value++;
  }, onError: (_) {});
}

bool get isOwner =>
    ownerPhones.contains(FirebaseAuth.instance.currentUser?.phoneNumber ?? '');

/// मालिक, या जिसे मालिक ने एडमिन/हेल्पर बनाया (admins/{uid})
Stream<bool> watchIsAdmin() {
  final u = FirebaseAuth.instance.currentUser;
  if (u == null) return Stream.value(false);
  if (isOwner) return Stream.value(true);
  return FirebaseFirestore.instance
      .collection('admins')
      .doc(u.uid)
      .snapshots()
      .map((s) => s.exists)
      .handleError((_) => false);
}
