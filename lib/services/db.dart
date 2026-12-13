import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

import '../models/models.dart';
import 'places_data.dart';

/// Firestore का सारा काम एक जगह।
///
/// ढाँचा:
///  users/{uid}                       प्रोफ़ाइल (सबको दिखती है, ब्लॉक वालों को छोड़कर)
///  users/{uid}/private/contact       फ़ोन नंबर – ब्लॉक किए लोग नहीं पढ़ सकते (rules में)
///  users/{uid}/blocked/{otherUid}    जिन्हें इसने ब्लॉक किया
///  users/{uid}/following/{otherUid}  जिन्हें ये फ़ॉलो करता है
///  users/{uid}/callers/{callerUid}   किसने ऐप से कॉल किया (रेटिंग के लिए ज़रूरी)
///  users/{uid}/reviews/{reviewerUid} रेटिंग (एक आदमी एक बार)
///  users/{uid}/photos/{id}           काम की फ़ोटो
///  jobs/{id}, activities/{id}, reports/{id}, complaints/{id}
///  tehsils/{id}, villages/{id}       लोग खुद जोड़ते हैं
class Db {
  Db._();
  static final Db i = Db._();

  final _fs = FirebaseFirestore.instance;
  String get uid => FirebaseAuth.instance.currentUser!.uid;
  String get myPhone => FirebaseAuth.instance.currentUser?.phoneNumber ?? '';

  CollectionReference<Map<String, dynamic>> get users => _fs.collection('users');
  CollectionReference<Map<String, dynamic>> get jobs => _fs.collection('jobs');
  CollectionReference<Map<String, dynamic>> get activities => _fs.collection('activities');

  DocumentReference<Map<String, dynamic>> userRef(String id) => users.doc(id);

  // ───────────── प्रोफ़ाइल ─────────────

  Stream<AppUser?> watchMe() => userRef(uid)
      .snapshots()
      .map((s) => s.exists ? AppUser.fromDoc(s) : null);

  Future<AppUser?> getUser(String id) async {
    final s = await userRef(id).get();
    return s.exists ? AppUser.fromDoc(s) : null;
  }

  Stream<AppUser?> watchUser(String id) =>
      userRef(id).snapshots().map((s) => s.exists ? AppUser.fromDoc(s) : null);

  /// सर्च के लिए खोज-चाबियाँ: "काम@t:तहसील" और "काम@d:ज़िला"
  static List<String> searchKeys(List<String> skills, Address a) => [
        for (final s in skills) ...['$s@t:${a.tehsilId}', '$s@d:${a.districtId}'],
      ];

  Future<void> saveProfile({
    required String role,
    required String name,
    required String photo,
    required List<String> skills,
    required String mainSkill,
    required Map<String, int> rates,
    required int experience,
    required String about,
    required Address address,
    required bool isNew,
  }) async {
    final worker = role == 'worker';
    final data = <String, dynamic>{
      'role': role,
      'name': name.trim(),
      'photo': photo,
      'skills': worker ? skills : <String>[],
      'mainSkill': worker ? mainSkill : '',
      'rates': worker ? rates : <String, int>{},
      'experience': worker ? experience : 0,
      'about': about.trim(),
      ...address.toMap(),
      'searchKeys': worker ? searchKeys(skills, address) : <String>[],
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (isNew) {
      data.addAll({
        'available': worker,
        'ratingSum': 0,
        'ratingCount': 0,
        'followerCount': 0,
        'reportCount': 0,
        'verified': false,
        'hiddenFrom': <String>[],
        // नया खाता: संपर्क तब तक बंद, जब तक ख़ुद न जोड़े (तब तक सिर्फ़ चैट)
        'contactSet': true,
        'hasCall': false,
        'hasWa': false,
        'hasEmail': false,
        'callShown': '',
        'waShown': '',
        'adultConfirmed': true,
        'consentAt': FieldValue.serverTimestamp(),
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
    // प्रोफ़ाइल फ़ोटो बदली? → एडमिन की "फ़ोटो जाँच" लिस्ट में डालो
    var photoChanged = photo.isNotEmpty;
    if (!isNew && photo.isNotEmpty) {
      try {
        final old = await userRef(uid).get();
        photoChanged = (old.data()?['photo'] ?? '') != photo;
      } catch (_) {}
    }
    final batch = _fs.batch();
    batch.set(userRef(uid), data, SetOptions(merge: true));
    batch.set(userRef(uid).collection('private').doc('contact'),
        {'phone': myPhone, if (isNew) 'contactSet': true}, SetOptions(merge: true));
    if (photoChanged) {
      batch.set(_fs.collection('photoQueue').doc(), {
        'uid': uid,
        'name': name.trim(),
        'photoId': 'avatar',
        'data': photo,
        'at': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> setAvailable(AppUser me, bool v) async {
    await userRef(uid).update({'available': v});
    if (v && me.isWorker) {
      await _activity(me, 'available', 'अब खाली हैं – काम के लिए तैयार');
    }
  }

  // ───────────── कारीगर खोजना ─────────────

  /// किसी काम के कारीगर: पहले अपनी तहसील, कम हों तो पूरा ज़िला।
  /// क्रम: अपना गाँव → जिनका ⭐ मुख्य काम यही है → खाली → रेटिंग
  Future<List<AppUser>> findWorkers(String category, AppUser me) async {
    final seen = <String, AppUser>{};
    Future<void> load(String key) async {
      final q = await users.where('searchKeys', arrayContains: key).limit(200).get();
      for (final d in q.docs) {
        seen[d.id] = AppUser.fromDoc(d);
      }
    }

    await load('$category@t:${me.address.tehsilId}');
    if (seen.length < 15) await load('$category@d:${me.address.districtId}');

    final list = seen.values
        .where((u) =>
            u.uid != uid && !u.hiddenFrom.contains(uid) && !u.underReview && !u.banned)
        .toList();
    int score(AppUser u) =>
        (u.address.villageId == me.address.villageId ? 8 : 0) +
        (u.address.tehsilId == me.address.tehsilId ? 4 : 0) +
        (u.mainSkill == category ? 2 : 0) +
        (u.available ? 1 : 0);
    list.sort((a, b) {
      final s = score(b).compareTo(score(a));
      if (s != 0) return s;
      return b.rating.compareTo(a.rating);
    });
    return list;
  }

  // ───────────── संपर्क (कॉल / WhatsApp) ─────────────

  /// नंबर बटन दबाने पर लाया जाता है। नया खाता: कॉल और WhatsApp के नंबर अलग हो सकते हैं।
  /// ब्लॉक होने पर Firestore rules खुद मना कर देंगे → null.
  Future<String?> getPhone(String otherUid, {bool whatsapp = false}) async {
    try {
      final s = await userRef(otherUid).collection('private').doc('contact').get();
      final d = s.data();
      String? p;
      if (d?['contactSet'] == true) {
        final key = whatsapp ? 'waNumber' : 'callNumber';
        p = d?[key] as String?;
      } else {
        p = d?['phone'] as String?;
      }
      if (p == null || p.isEmpty) return null;
      // रेटिंग के लिए याद रखो कि मैंने इन्हें संपर्क किया
      await userRef(otherUid).collection('callers').doc(uid).set({
        'at': FieldValue.serverTimestamp(),
      });
      return p;
    } on FirebaseException {
      return null;
    }
  }

  Future<String?> getEmail(String otherUid) async {
    try {
      final s = await userRef(otherUid).collection('private').doc('contact').get();
      final e = s.data()?['email'] as String?;
      return (e == null || e.isEmpty) ? null : e;
    } on FirebaseException {
      return null;
    }
  }

  /// मेरे अपने संपर्क (सेटिंग स्क्रीन के लिए)
  Future<Map<String, dynamic>> getMyContact() async {
    try {
      final s = await userRef(uid).collection('private').doc('contact').get();
      return s.data() ?? {};
    } catch (_) {
      return {};
    }
  }

  /// नंबर का सही रूप: +91XXXXXXXXXX, गलत हो तो ''
  static String normNumber(String raw) {
    var d = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (d.length == 12 && d.startsWith('91')) d = d.substring(2);
    if (d.length == 11 && d.startsWith('0')) d = d.substring(1);
    return d.length == 10 ? '+91$d' : '';
  }

  /// mask: 'full' पूरा, 'front' आगे के 6 अंक छुपे, 'back' पीछे के 6 अंक छुपे
  static String maskNumber(String n, String mask) {
    if (n.length != 13) return n;
    final d = n.substring(3);
    if (mask == 'front') return '+91 XXXXXX${d.substring(6)}';
    if (mask == 'back') return '+91 ${d.substring(0, 4)}XXXXXX';
    return '+91 $d';
  }

  Future<void> saveContact({
    required String call,
    required String callMask,
    required String wa,
    required String waMask,
    required String email,
  }) async {
    final c = normNumber(call), w = normNumber(wa), e = email.trim();
    final batch = _fs.batch();
    batch.set(
        userRef(uid).collection('private').doc('contact'),
        {
          'phone': myPhone,
          'contactSet': true,
          'callNumber': c,
          'callMask': callMask,
          'waNumber': w,
          'waMask': waMask,
          'email': e,
        },
        SetOptions(merge: true));
    batch.set(
        userRef(uid),
        {
          'contactSet': true,
          'hasCall': c.isNotEmpty,
          'callShown': c.isEmpty ? '' : maskNumber(c, callMask),
          'hasWa': w.isNotEmpty,
          'waShown': w.isEmpty ? '' : maskNumber(w, waMask),
          'hasEmail': e.isNotEmpty,
        },
        SetOptions(merge: true));
    await batch.commit();
  }

  Future<bool> haveContacted(String otherUid) async {
    try {
      final s = await userRef(otherUid).collection('callers').doc(uid).get();
      return s.exists;
    } on FirebaseException {
      return false;
    }
  }

  Future<int> countCallers() async {
    try {
      final c = await userRef(uid).collection('callers').count().get();
      return c.count ?? 0;
    } catch (_) {
      return 0;
    }
  }

  // ───────────── रेटिंग ─────────────

  Stream<List<Review>> reviews(String workerUid) => userRef(workerUid)
      .collection('reviews')
      .orderBy('at', descending: true)
      .limit(30)
      .snapshots()
      .map((q) => q.docs.map(Review.fromDoc).toList());

  Future<Review?> myReview(String workerUid) async {
    final s = await userRef(workerUid).collection('reviews').doc(uid).get();
    return s.exists ? Review.fromDoc(s) : null;
  }

  /// एक आदमी एक बार रेटिंग दे सकता है – दोबारा देने पर पुरानी बदल जाती है।
  Future<void> rate(String workerUid, String myName, int stars, String text) async {
    final wRef = userRef(workerUid);
    final rRef = wRef.collection('reviews').doc(uid);
    await _fs.runTransaction((tx) async {
      final old = await tx.get(rRef);
      final oldStars = old.exists ? ((old.data()?['stars'] as num?)?.toInt() ?? 0) : 0;
      tx.set(rRef, {
        'stars': stars,
        'text': text.trim(),
        'name': myName,
        'at': FieldValue.serverTimestamp(),
      });
      tx.update(wRef, {
        'ratingSum': FieldValue.increment(stars - oldStars),
        'ratingCount': FieldValue.increment(old.exists ? 0 : 1),
      });
    });
  }

  // ───────────── फ़ॉलो ─────────────

  Stream<bool> isFollowing(String otherUid) => userRef(uid)
      .collection('following')
      .doc(otherUid)
      .snapshots()
      .map((s) => s.exists);

  Future<void> follow(String otherUid, bool on) async {
    final f = userRef(uid).collection('following').doc(otherUid);
    final exists = (await f.get()).exists;
    if (on == exists) return;
    final batch = _fs.batch();
    if (on) {
      batch.set(f, {'at': FieldValue.serverTimestamp()});
    } else {
      batch.delete(f);
    }
    batch.update(userRef(otherUid), {'followerCount': FieldValue.increment(on ? 1 : -1)});
    await batch.commit();
  }

  Stream<List<String>> followingIds() => userRef(uid)
      .collection('following')
      .orderBy('at', descending: true)
      .snapshots()
      .map((q) => q.docs.map((d) => d.id).toList());

  Future<List<AppUser>> usersByIds(List<String> ids) async {
    final out = <AppUser>[];
    for (var i = 0; i < ids.length; i += 30) {
      final part = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
      final q = await users.where(FieldPath.documentId, whereIn: part).get();
      out.addAll(q.docs.map(AppUser.fromDoc));
    }
    final order = {for (var i = 0; i < ids.length; i++) ids[i]: i};
    out.sort((a, b) => (order[a.uid] ?? 0).compareTo(order[b.uid] ?? 0));
    return out.where((u) => !u.hiddenFrom.contains(uid) && !u.banned).toList();
  }

  // ───────────── फ़ीड (मेरे लोग) ─────────────

  Future<void> _activity(AppUser me, String type, String text,
      {String jobId = '', List<String> images = const []}) async {
    await activities.add({
      'uid': uid,
      'name': me.name,
      'photo': me.photo,
      'type': type,
      'text': text,
      'jobId': jobId,
      'images': images,
      'at': FieldValue.serverTimestamp(),
    });
  }

  Future<List<Activity>> feed(List<String> ids) async {
    if (ids.isEmpty) return [];
    final out = <Activity>[];
    for (var i = 0; i < ids.length && i < 90; i += 30) {
      final part = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
      QuerySnapshot<Map<String, dynamic>> q;
      try {
        q = await activities
            .where('uid', whereIn: part)
            .orderBy('at', descending: true)
            .limit(60)
            .get();
      } on FirebaseException {
        // इंडेक्स अभी नहीं बना – बिना क्रम के ले आओ, यहीं सजा देंगे
        q = await activities.where('uid', whereIn: part).limit(150).get();
      }
      out.addAll(q.docs.map(Activity.fromDoc));
    }
    out.sort((a, b) =>
        (b.at ?? DateTime(2000)).compareTo(a.at ?? DateTime(2000)));
    return out.take(80).toList();
  }

  // ───────────── काम की फ़ोटो ─────────────

  Stream<List<MapEntry<String, String>>> photos(String userId) => userRef(userId)
      .collection('photos')
      .orderBy('at', descending: true)
      .limit(12)
      .snapshots()
      .map((q) => q.docs
          .map((d) => MapEntry(d.id, (d.data()['data'] ?? '') as String))
          .toList());

  Future<void> addPhotos(AppUser me, List<String> data) async {
    final batch = _fs.batch();
    for (final p in data) {
      final ref = userRef(uid).collection('photos').doc();
      batch.set(ref, {'data': p, 'at': FieldValue.serverTimestamp()});
      // एडमिन की "फ़ोटो जाँच" लिस्ट
      batch.set(_fs.collection('photoQueue').doc(), {
        'uid': uid,
        'name': me.name,
        'photoId': ref.id,
        'data': p,
        'at': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    await _activity(me, 'photos', 'ने काम की नई फ़ोटो डालीं',
        images: data.take(3).toList());
  }

  Future<void> deletePhoto(String id) =>
      userRef(uid).collection('photos').doc(id).delete();

  // ───────────── काम (जॉब पोस्ट) ─────────────

  /// काम पोस्ट की लिस्ट: मेरा ज़िला या पूरा राजस्थान। चालू ऊपर, पूरी हुई नीचे।
  Future<JobFeed> jobFeed(AppUser me, {required bool wholeState}) async {
    final QuerySnapshot<Map<String, dynamic>> q = wholeState
        ? await jobs.orderBy('createdAt', descending: true).limit(120).get()
        : await jobs.where('districtId', isEqualTo: me.address.districtId).limit(150).get();
    final list = q.docs.map(JobPost.fromDoc).toList();
    final ids = list.map((j) => j.ownerUid).toSet().toList();
    final owners = <String, AppUser>{};
    for (final u in await usersByIdsRaw(ids)) {
      owners[u.uid] = u;
    }
    final week = DateTime.now().subtract(const Duration(days: 7));
    final res = list.where((j) {
      final o = owners[j.ownerUid];
      if (o == null || o.banned || o.hiddenFrom.contains(uid)) return false;
      if (j.isStale) return false;
      // पूरी हुई पोस्ट हफ़्ते भर दिखती है
      if (!j.isOpen && (j.createdAt ?? DateTime(2000)).isBefore(week)) return false;
      return true;
    }).toList();
    int score(JobPost j) =>
        (j.isOpen ? 100 : 0) +
        (j.address.villageId == me.address.villageId ? 4 : 0) +
        (j.address.tehsilId == me.address.tehsilId ? 2 : 0) +
        (j.address.districtId == me.address.districtId ? 1 : 0);
    res.sort((a, b) {
      if (a.isOpen != b.isOpen) return a.isOpen ? -1 : 1;
      if (a.isOpen) {
        final s = score(b).compareTo(score(a));
        if (s != 0) return s;
      }
      return (b.createdAt ?? DateTime(2000)).compareTo(a.createdAt ?? DateTime(2000));
    });
    return JobFeed(res, owners);
  }

  Future<List<AppUser>> usersByIdsRaw(List<String> ids) async {
    final out = <AppUser>[];
    for (var i = 0; i < ids.length; i += 30) {
      final part = ids.sublist(i, i + 30 > ids.length ? ids.length : i + 30);
      final q = await users.where(FieldPath.documentId, whereIn: part).get();
      out.addAll(q.docs.map(AppUser.fromDoc));
    }
    return out;
  }

  Stream<List<JobPost>> myJobs() => jobs
      .where('ownerUid', isEqualTo: uid)
      .snapshots()
      .map((q) {
        final l = q.docs.map(JobPost.fromDoc).toList();
        l.sort((a, b) =>
            (b.createdAt ?? DateTime(2100)).compareTo(a.createdAt ?? DateTime(2100)));
        return l;
      });

  Future<void> postJob(AppUser me,
      {required String kind,
      required String category,
      required String title,
      required String details,
      required int workers,
      required int rate,
      required String date,
      required Address address,
      List<String> images = const []}) async {
    final ref = jobs.doc();
    final batch = _fs.batch();
    batch.set(ref, {
      'ownerUid': uid,
      'ownerName': me.name,
      'kind': kind,
      'category': category,
      'title': title.trim(),
      'details': details.trim(),
      'workersNeeded': workers,
      'rate': rate,
      'date': date.trim(),
      'images': images,
      ...address.toMap(),
      'status': 'open',
      'createdAt': FieldValue.serverTimestamp(),
    });
    // एडमिन की "फ़ोटो जाँच" लिस्ट में
    for (final p in images) {
      batch.set(_fs.collection('photoQueue').doc(), {
        'uid': uid,
        'name': me.name,
        'photoId': 'job_${ref.id}',
        'data': p,
        'at': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
    if (kind == 'available' && !me.available) {
      try {
        await userRef(uid).update({'available': true});
      } catch (_) {}
    }
    await _activity(me, 'job',
        kind == 'available' ? 'खाली हैं, काम चाहिए: ${title.trim()}' : 'ने नया काम डाला: ${title.trim()}',
        jobId: ref.id);
  }

  /// काम पूरा: reason = 'here' (यहीं से मिले) / 'elsewhere' / 'cancelled'
  Future<void> completeJob(String id, String reason) =>
      jobs.doc(id).update({'status': 'done', 'closeReason': reason, 'doneAt': FieldValue.serverTimestamp()});
  Future<void> reopenJob(String id) =>
      jobs.doc(id).update({'status': 'open', 'closeReason': '', 'createdAt': FieldValue.serverTimestamp()});
  Future<void> deleteJob(String id) => jobs.doc(id).delete();

  // ───────────── रिपोर्ट और ब्लॉक ─────────────

  Future<void> report(String otherUid, String reason, String note) async {
    final batch = _fs.batch();
    batch.set(_fs.collection('reports').doc('${otherUid}_$uid'), {
      'reportedUid': otherUid,
      'byUid': uid,
      'reason': reason,
      'note': note.trim(),
      'createdAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
    // एक आदमी की एक ही रिपोर्ट गिनी जाए (doc id में दोनों uid हैं)
    final counted = userRef(otherUid).collection('reportedBy').doc(uid);
    if (!(await counted.get()).exists) {
      final b2 = _fs.batch();
      b2.set(counted, {'at': FieldValue.serverTimestamp()});
      b2.update(userRef(otherUid), {'reportCount': FieldValue.increment(1)});
      await b2.commit();
    }
  }

  /// ब्लॉक: सामने वाले को मेरी आईडी, प्रोफ़ाइल, नंबर – कुछ नहीं दिखेगा।
  /// मुझे "ब्लॉक किए लोग" में उसकी आईडी दिखेगी ताकि अनब्लॉक कर सकूँ।
  Future<void> block(AppUser other) async {
    final batch = _fs.batch();
    batch.set(userRef(uid).collection('blocked').doc(other.uid), {
      'name': other.name,
      'photo': other.photo,
      'at': FieldValue.serverTimestamp(),
    });
    batch.update(userRef(uid), {
      'hiddenFrom': FieldValue.arrayUnion([other.uid])
    });
    await batch.commit();
    // फ़ॉलो भी हटा दो (दोनों तरफ़ से जितना हो सके)
    await follow(other.uid, false);
  }

  Future<void> unblock(String otherUid) async {
    final batch = _fs.batch();
    batch.delete(userRef(uid).collection('blocked').doc(otherUid));
    batch.update(userRef(uid), {
      'hiddenFrom': FieldValue.arrayRemove([otherUid])
    });
    await batch.commit();
  }

  Stream<List<Map<String, dynamic>>> blockedList() => userRef(uid)
      .collection('blocked')
      .snapshots()
      .map((q) => q.docs.map((d) => {'uid': d.id, ...d.data()}).toList());

  Stream<bool> haveIBlocked(String otherUid) => userRef(uid)
      .collection('blocked')
      .doc(otherUid)
      .snapshots()
      .map((s) => s.exists);

  // ───────────── मदद / शिकायत ─────────────

  Future<void> sendComplaint(AppUser? me, String topic, String text, String image) =>
      _fs.collection('complaints').add({
        'uid': uid,
        'name': me?.name ?? '',
        'phone': myPhone,
        'topic': topic,
        'text': text.trim(),
        'image': image,
        'status': 'open',
        'reply': '',
        'createdAt': FieldValue.serverTimestamp(),
      });

  Stream<List<Complaint>> myComplaints() => _fs
      .collection('complaints')
      .where('uid', isEqualTo: uid)
      .snapshots()
      .map((q) {
        final l = q.docs.map(Complaint.fromDoc).toList();
        l.sort((a, b) => (b.at ?? DateTime(2100)).compareTo(a.at ?? DateTime(2100)));
        return l;
      });

  // ───────────── तहसील / गाँव ─────────────

  static String slug(String s) => s
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll(RegExp(r'[^\p{L}\p{M}\p{N}_]', unicode: true), '');

  /// सरकारी लिस्ट (ऐप के अंदर) + लोगों की जोड़ी हुई (Firestore)
  Future<List<Place>> tehsils(String districtId) async {
    final base = await PlacesData.i.tehsils(districtId);
    final extra = <Place>[];
    try {
      final q = await _fs.collection('tehsils').where('districtId', isEqualTo: districtId).get();
      extra.addAll(q.docs.map((d) => Place(d.id, (d.data()['name'] ?? '') as String)));
    } catch (_) {
      if (base.isEmpty) rethrow;
    }
    return _merge(base, extra);
  }

  Future<List<Place>> villages(String tehsilId) async {
    final base = await PlacesData.i.villages(tehsilId);
    final extra = <Place>[];
    try {
      final q = await _fs.collection('villages').where('tehsilId', isEqualTo: tehsilId).get();
      extra.addAll(q.docs.map((d) => Place(d.id, (d.data()['name'] ?? '') as String)));
    } catch (_) {
      if (base.isEmpty) rethrow;
    }
    return _merge(base, extra);
  }

  static List<Place> _merge(List<Place> base, List<Place> extra) {
    final seen = {for (final p in base) p.name.trim()};
    final l = [...base, for (final p in extra) if (p.name.trim().isNotEmpty && seen.add(p.name.trim())) p];
    l.sort((a, b) => a.name.compareTo(b.name));
    return l;
  }

  Future<Place> addTehsil(String districtId, String name) async {
    final id = '${districtId}__${slug(name)}';
    final ref = _fs.collection('tehsils').doc(id);
    final ex = await ref.get();
    if (ex.exists) return Place(id, (ex.data()?['name'] ?? name.trim()) as String);
    await ref.set({
      'districtId': districtId,
      'name': name.trim(),
      'addedBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return Place(id, name.trim());
  }

  Future<Place> addVillage(String districtId, String tehsilId, String name) async {
    final id = '${tehsilId}__${slug(name)}';
    final ref = _fs.collection('villages').doc(id);
    final ex = await ref.get();
    if (ex.exists) return Place(id, (ex.data()?['name'] ?? name.trim()) as String);
    await ref.set({
      'districtId': districtId,
      'tehsilId': tehsilId,
      'name': name.trim(),
      'addedBy': uid,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return Place(id, name.trim());
  }

  // ───────────── चैट ─────────────

  CollectionReference<Map<String, dynamic>> get chats => _fs.collection('chats');

  String chatId(String a, String b) => a.compareTo(b) < 0 ? '${a}_$b' : '${b}_$a';

  Stream<List<ChatInfo>> myChats() => chats.where('users', arrayContains: uid).snapshots().map((q) {
        final l = q.docs.map(ChatInfo.fromDoc).toList();
        l.sort((a, b) => (b.lastAt ?? DateTime(2100)).compareTo(a.lastAt ?? DateTime(2100)));
        return l;
      });

  Stream<List<ChatMessage>> chatMessages(String otherUid) => chats
      .doc(chatId(uid, otherUid))
      .collection('messages')
      .orderBy('at', descending: true)
      .limit(200)
      .snapshots()
      .map((q) => q.docs.map(ChatMessage.fromDoc).toList());

  Future<void> sendMessage(String otherUid, String text) async {
    final t = text.trim();
    if (t.isEmpty) return;
    final ref = chats.doc(chatId(uid, otherUid));
    final batch = _fs.batch();
    batch.set(
        ref,
        {
          'users': [uid, otherUid],
          'last': t.length > 80 ? t.substring(0, 80) : t,
          'lastAt': FieldValue.serverTimestamp(),
          'lastBy': uid,
          'unread': {otherUid: FieldValue.increment(1)},
        },
        SetOptions(merge: true));
    batch.set(ref.collection('messages').doc(), {
      'from': uid,
      'text': t,
      'at': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> markChatRead(String otherUid) async {
    try {
      await chats.doc(chatId(uid, otherUid)).update({'unread.$uid': 0});
    } catch (_) {
      // चैट अभी बनी नहीं – कुछ करना नहीं
    }
  }

  // ───────────── पोस्ट पर लाइक ─────────────

  Stream<bool> watchLiked(String jobId) =>
      jobs.doc(jobId).collection('likes').doc(uid).snapshots().map((s) => s.exists);

  Future<void> setLike(String jobId, bool on) async {
    final l = jobs.doc(jobId).collection('likes').doc(uid);
    final batch = _fs.batch();
    if (on) {
      batch.set(l, {'at': FieldValue.serverTimestamp()});
    } else {
      batch.delete(l);
    }
    batch.update(jobs.doc(jobId), {'likeCount': FieldValue.increment(on ? 1 : -1)});
    await batch.commit();
  }

  // ───────────── अकाउंट डिलीट ─────────────

  Future<void> deleteMyData() async {
    final me = userRef(uid);
    // चैट में मेरे भेजे संदेश मिटाओ
    try {
      final cs = await chats.where('users', arrayContains: uid).get();
      for (final c in cs.docs) {
        final ms = await c.reference.collection('messages').where('from', isEqualTo: uid).get();
        for (var i = 0; i < ms.docs.length; i += 400) {
          final b = _fs.batch();
          for (final m in ms.docs.skip(i).take(400)) {
            b.delete(m.reference);
          }
          await b.commit();
        }
      }
    } catch (_) {}
    for (final sub in ['photos', 'following', 'blocked', 'callers', 'reviews', 'private', 'reportedBy']) {
      while (true) {
        final q = await me.collection(sub).limit(300).get();
        if (q.docs.isEmpty) break;
        final b = _fs.batch();
        for (final d in q.docs) {
          b.delete(d.reference);
        }
        await b.commit();
      }
    }
    final mine = await jobs.where('ownerUid', isEqualTo: uid).get();
    final acts = await activities.where('uid', isEqualTo: uid).get();
    final b = _fs.batch();
    for (final d in [...mine.docs, ...acts.docs]) {
      b.delete(d.reference);
    }
    b.delete(me);
    await b.commit();
  }
}

/// फ़ोटो चुनो और छोटी करके base64 में बदलो (Firestore में सीधे रखने के लिए)
Future<String?> pickPhoto({required bool camera, int maxWidth = 400, int quality = 60}) async {
  final x = await ImagePicker().pickImage(
    source: camera ? ImageSource.camera : ImageSource.gallery,
    maxWidth: maxWidth.toDouble(),
    imageQuality: quality,
  );
  if (x == null) return null;
  final bytes = await x.readAsBytes();
  if (bytes.length > 700 * 1024) return null; // बहुत बड़ी
  return base64Encode(bytes);
}

Future<List<String>> pickManyPhotos({int maxWidth = 800, int quality = 55}) async {
  final xs = await ImagePicker().pickMultiImage(
    maxWidth: maxWidth.toDouble(),
    imageQuality: quality,
  );
  final out = <String>[];
  for (final x in xs.take(6)) {
    final bytes = await x.readAsBytes();
    if (bytes.length <= 700 * 1024) out.add(base64Encode(bytes));
  }
  return out;
}

class JobFeed {
  final List<JobPost> jobs;
  final Map<String, AppUser> owners;
  JobFeed(this.jobs, this.owners);
}
