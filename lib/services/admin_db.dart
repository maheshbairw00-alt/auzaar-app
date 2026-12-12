import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../data/categories.dart';
import '../data/districts.dart';
import '../models/models.dart';
import 'db.dart';

/// एडमिन पैनल का सारा Firestore काम।
/// असली सुरक्षा firestore.rules में है (isAdmin / isOwner) – ये सिर्फ़ बटन हैं।
class AdminDb {
  AdminDb._();
  static final AdminDb i = AdminDb._();

  final _fs = FirebaseFirestore.instance;
  CollectionReference<Map<String, dynamic>> get _users => _fs.collection('users');

  Future<int> _count(Query<Map<String, dynamic>> q) async {
    try {
      final c = await q.count().get();
      return c.count ?? 0;
    } catch (_) {
      return -1; // -1 = गिनती नहीं हो पाई
    }
  }

  // ───────────── डैशबोर्ड ─────────────

  Future<Map<String, int>> stats() async {
    final today = DateTime.now();
    final start = DateTime(today.year, today.month, today.day);
    final r = await Future.wait([
      _count(_users),
      _count(_users.where('role', isEqualTo: 'worker')),
      _count(_fs.collection('jobs').where('status', isEqualTo: 'open')),
      _count(_users.where('createdAt', isGreaterThanOrEqualTo: Timestamp.fromDate(start))),
      _count(_fs.collection('complaints').where('status', isEqualTo: 'open')),
      _count(_users.where('reportCount', isGreaterThanOrEqualTo: 1)),
      _count(_fs.collection('photoQueue')),
      _count(_users.where('banned', isEqualTo: true)),
    ]);
    return {
      'users': r[0],
      'workers': r[1],
      'jobs': r[2],
      'today': r[3],
      'complaints': r[4],
      'reported': r[5],
      'photos': r[6],
      'banned': r[7],
    };
  }

  // ───────────── शिकायतें ─────────────

  Stream<List<AdminComplaint>> complaints({required bool openOnly}) {
    Query<Map<String, dynamic>> q = _fs.collection('complaints');
    q = openOnly ? q.where('status', isEqualTo: 'open') : q.orderBy('createdAt', descending: true);
    return q.limit(100).snapshots().map((s) {
      final l = s.docs.map(AdminComplaint.fromDoc).toList();
      l.sort((a, b) => (b.at ?? DateTime(2100)).compareTo(a.at ?? DateTime(2100)));
      return l;
    });
  }

  Future<void> replyComplaint(String id, String reply, {bool close = true}) =>
      _fs.collection('complaints').doc(id).update({
        'reply': reply.trim(),
        'status': close ? 'closed' : 'open',
        'repliedAt': FieldValue.serverTimestamp(),
      });

  // ───────────── रिपोर्ट ─────────────

  Stream<List<AppUser>> reportedUsers() => _users
      .where('reportCount', isGreaterThanOrEqualTo: 1)
      .orderBy('reportCount', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(AppUser.fromDoc).toList());

  Future<List<Map<String, dynamic>>> reportsFor(String uid) async {
    final q = await _fs.collection('reports').where('reportedUid', isEqualTo: uid).limit(50).get();
    final l = q.docs.map((d) => {'id': d.id, ...d.data()}).toList();
    l.sort((a, b) {
      final x = a['createdAt'], y = b['createdAt'];
      if (x is Timestamp && y is Timestamp) return y.compareTo(x);
      return 0;
    });
    return l;
  }

  /// "जाँच हो गई, सब ठीक है" – रिपोर्ट मिटाओ, प्रोफ़ाइल फिर से दिखे
  Future<void> clearReports(String uid) async {
    final reps = await _fs.collection('reports').where('reportedUid', isEqualTo: uid).get();
    final by = await _users.doc(uid).collection('reportedBy').get();
    final docs = [...reps.docs, ...by.docs];
    for (var i = 0; i < docs.length; i += 400) {
      final b = _fs.batch();
      for (final d in docs.skip(i).take(400)) {
        b.delete(d.reference);
      }
      await b.commit();
    }
    await _users.doc(uid).update({'reportCount': 0});
  }

  // ───────────── लोग ─────────────

  Future<List<AppUser>> searchUsers(String text) async {
    final t = text.trim();
    if (t.isEmpty) return [];
    final q = await _users.orderBy('name').startAt([t]).endAt(['$t']).limit(40).get();
    return q.docs.map(AppUser.fromDoc).toList();
  }

  Stream<List<AppUser>> newestUsers() => _users
      .orderBy('createdAt', descending: true)
      .limit(40)
      .snapshots()
      .map((s) => s.docs.map(AppUser.fromDoc).toList());

  Stream<List<AppUser>> bannedUsers() => _users
      .where('banned', isEqualTo: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(AppUser.fromDoc).toList());

  /// वेरिफ़ाई के लिए: कारीगर जो अभी वेरिफ़ाई नहीं हुए (सबसे अच्छी रेटिंग ऊपर)
  Future<List<AppUser>> unverifiedWorkers() async {
    final q = await _users
        .where('role', isEqualTo: 'worker')
        .where('verified', isEqualTo: false)
        .limit(150)
        .get();
    final l = q.docs.map(AppUser.fromDoc).where((u) => !u.banned).toList();
    l.sort((a, b) {
      final r = b.ratingCount.compareTo(a.ratingCount);
      return r != 0 ? r : b.rating.compareTo(a.rating);
    });
    return l;
  }

  Stream<AppUser?> userStream(String uid) =>
      _users.doc(uid).snapshots().map((s) => s.exists ? AppUser.fromDoc(s) : null);

  Future<String> phoneOf(String uid) async {
    try {
      final s = await _users.doc(uid).collection('private').doc('contact').get();
      return (s.data()?['phone'] ?? '') as String;
    } catch (_) {
      return '';
    }
  }

  Future<void> setBanned(String uid, bool v) => _users.doc(uid).update({'banned': v});
  Future<void> setVerified(String uid, bool v) => _users.doc(uid).update({'verified': v});
  Future<void> removeAvatar(String uid) => _users.doc(uid).update({'photo': ''});

  // ───────────── फ़ोटो जाँच ─────────────

  Stream<List<Map<String, dynamic>>> photoQueue() => _fs
      .collection('photoQueue')
      .orderBy('at', descending: true)
      .limit(40)
      .snapshots()
      .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());

  /// फ़ोटो ठीक है – बस लिस्ट से हटा दो
  Future<void> approvePhoto(String queueId) => _fs.collection('photoQueue').doc(queueId).delete();

  Future<void> approveAllPhotos(List<String> ids) async {
    final b = _fs.batch();
    for (final id in ids) {
      b.delete(_fs.collection('photoQueue').doc(id));
    }
    await b.commit();
  }

  /// गलत फ़ोटो – असली जगह से मिटाओ (काम की फ़ोटो या प्रोफ़ाइल फ़ोटो) और फ़ीड से भी
  Future<void> removePhoto(Map<String, dynamic> item) async {
    final uid = (item['uid'] ?? '') as String;
    final photoId = (item['photoId'] ?? '') as String;
    final data = (item['data'] ?? '') as String;
    if (uid.isNotEmpty) {
      if (photoId == 'avatar') {
        final u = await _users.doc(uid).get();
        if ((u.data()?['photo'] ?? '') == data) await removeAvatar(uid);
      } else if (photoId.startsWith('job_')) {
        final ref = _fs.collection('jobs').doc(photoId.substring(4));
        final j = await ref.get();
        final imgs = (j.data()?['images'] as List? ?? []).where((x) => x != data).toList();
        if (j.exists) await ref.update({'images': imgs});
      } else if (photoId.isNotEmpty) {
        await _users.doc(uid).collection('photos').doc(photoId).delete();
      }
      // फ़ीड में जो ख़बर इसी फ़ोटो के साथ गई थी
      final acts = await _fs.collection('activities').where('uid', isEqualTo: uid).limit(100).get();
      for (final a in acts.docs) {
        final imgs = a.data()['images'];
        if (imgs is List && imgs.contains(data)) await a.reference.delete();
      }
    }
    await _fs.collection('photoQueue').doc(item['id'] as String).delete();
  }

  // ───────────── रिव्यू ─────────────

  Future<List<Review>> reviewsOf(String uid) async {
    final q = await _users.doc(uid).collection('reviews').limit(100).get();
    final l = q.docs.map(Review.fromDoc).toList();
    l.sort((a, b) => (b.at ?? DateTime(2000)).compareTo(a.at ?? DateTime(2000)));
    return l;
  }

  /// फ़र्ज़ी रिव्यू हटाओ – रेटिंग की गिनती भी ठीक हो जाए
  Future<void> deleteReview(String workerUid, Review r) async {
    final b = _fs.batch();
    b.delete(_users.doc(workerUid).collection('reviews').doc(r.uid));
    b.update(_users.doc(workerUid), {
      'ratingSum': FieldValue.increment(-r.stars),
      'ratingCount': FieldValue.increment(-1),
    });
    await b.commit();
  }

  // ───────────── काम की पोस्ट ─────────────

  Stream<List<JobPost>> recentJobs() => _fs
      .collection('jobs')
      .orderBy('createdAt', descending: true)
      .limit(60)
      .snapshots()
      .map((s) => s.docs.map(JobPost.fromDoc).toList());

  Future<void> deleteJob(String id) async {
    await _fs.collection('jobs').doc(id).delete();
    final acts = await _fs.collection('activities').where('jobId', isEqualTo: id).get();
    for (final a in acts.docs) {
      await a.reference.delete();
    }
  }

  // ───────────── तहसील / गाँव ─────────────

  Stream<List<Map<String, dynamic>>> recentPlaces(String coll) => _fs
      .collection(coll)
      .orderBy('createdAt', descending: true)
      .limit(80)
      .snapshots()
      .map((s) => s.docs.map((d) => {'id': d.id, ...d.data()}).toList());

  Future<void> renamePlace(String coll, String id, String name) =>
      _fs.collection(coll).doc(id).update({'name': name.trim()});

  Future<void> deletePlace(String coll, String id) => _fs.collection(coll).doc(id).delete();

  // ───────────── जगह वार गिनती ─────────────

  /// हर ज़िले में कुल लोग और कारीगर
  Future<List<Map<String, dynamic>>> districtCounts() async {
    final out = await Future.wait(districts.map((d) async {
      final r = await Future.wait([
        _count(_users.where('districtId', isEqualTo: d.id)),
        _count(_users.where('districtId', isEqualTo: d.id).where('role', isEqualTo: 'worker')),
      ]);
      return <String, dynamic>{'id': d.id, 'name': d.name, 'users': r[0], 'workers': r[1]};
    }));
    out.sort((a, b) => (b['users'] as int).compareTo(a['users'] as int));
    return out;
  }

  /// एक ज़िले में हर काम के कितने कारीगर – कम वाले ऊपर (कमी दिखे)
  Future<List<MapEntry<Category, int>>> categoryCounts(String districtId) async {
    final cats = allCategories.where((c) => c.id != 'other').toList();
    final counts = await Future.wait(cats.map(
        (c) => _count(_users.where('searchKeys', arrayContains: '${c.id}@d:$districtId'))));
    final l = [for (var k = 0; k < cats.length; k++) MapEntry(cats[k], counts[k])];
    l.sort((a, b) => a.value.compareTo(b.value));
    return l;
  }

  /// एक ज़िले की तहसीलें – हर एक में कितने लोग
  Future<List<MapEntry<String, int>>> tehsilCounts(String districtId) async {
    final ts = await Db.i.tehsils(districtId);
    final l = await Future.wait(
        ts.map((t) async => MapEntry(t.name, await _count(_users.where('tehsilId', isEqualTo: t.id)))));
    l.sort((a, b) => b.value.compareTo(a.value));
    return l;
  }

  // ───────────── ऐप सेटिंग (घोषणा / अपडेट / मेंटेनेंस) ─────────────

  Future<void> saveConfig(Map<String, dynamic> data) => _fs
      .collection('config')
      .doc('app')
      .set({...data, 'updatedAt': FieldValue.serverTimestamp()}, SetOptions(merge: true));

  // ───────────── नई श्रेणी ─────────────

  Future<void> addCategory(
      {required String name, required String emoji, required String section, required List<String> keywords}) async {
    final ref = _fs.collection('config').doc('categories');
    final id = 'x${DateTime.now().millisecondsSinceEpoch}';
    await ref.set({
      'items': FieldValue.arrayUnion([
        {'id': id, 'name': name.trim(), 'emoji': emoji.trim().isEmpty ? '🔹' : emoji.trim(), 'section': section, 'keywords': keywords}
      ]),
    }, SetOptions(merge: true));
  }

  /// श्रेणी हटाना: लिस्ट से निकल जाएगी (जिनके पास पहले से है उनके नाम में "अन्य" दिखेगा)
  Future<void> removeCategory(String id) async {
    final ref = _fs.collection('config').doc('categories');
    await _fs.runTransaction((tx) async {
      final s = await tx.get(ref);
      final items = (s.data()?['items'] as List?) ?? [];
      tx.set(ref, {'items': items.where((m) => m is Map && m['id'] != id).toList()});
    });
  }

  // ───────────── दूसरे एडमिन (सिर्फ़ मालिक) ─────────────

  Stream<List<Map<String, dynamic>>> admins() => _fs
      .collection('admins')
      .snapshots()
      .map((s) => s.docs.map((d) => {'uid': d.id, ...d.data()}).toList());

  Future<void> addAdmin(AppUser u, String phone) => _fs.collection('admins').doc(u.uid).set({
        'name': u.name,
        'phone': phone,
        'addedBy': FirebaseAuth.instance.currentUser?.uid ?? '',
        'at': FieldValue.serverTimestamp(),
      });

  Future<void> removeAdmin(String uid) => _fs.collection('admins').doc(uid).delete();

  Future<bool> isAdminUid(String uid) async {
    try {
      return (await _fs.collection('admins').doc(uid).get()).exists;
    } catch (_) {
      return false;
    }
  }
}
