import 'package:cloud_firestore/cloud_firestore.dart';

int _int(dynamic v) => (v is num) ? v.toInt() : 0;
DateTime? _date(dynamic v) => v is Timestamp ? v.toDate() : null;
List<String> _strList(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : <String>[];

/// पता: ज़िला › तहसील › गाँव
class Address {
  final String districtId, districtName, tehsilId, tehsilName, villageId, villageName;
  const Address({
    required this.districtId,
    required this.districtName,
    required this.tehsilId,
    required this.tehsilName,
    required this.villageId,
    required this.villageName,
  });

  bool get isComplete =>
      districtId.isNotEmpty && tehsilId.isNotEmpty && villageId.isNotEmpty;

  String get short => '$villageName, $tehsilName';
  String get full => '$districtName › $tehsilName › $villageName';

  Map<String, dynamic> toMap() => {
        'districtId': districtId,
        'districtName': districtName,
        'tehsilId': tehsilId,
        'tehsilName': tehsilName,
        'villageId': villageId,
        'villageName': villageName,
      };

  factory Address.fromMap(Map<String, dynamic> d) => Address(
        districtId: (d['districtId'] ?? '') as String,
        districtName: (d['districtName'] ?? '') as String,
        tehsilId: (d['tehsilId'] ?? '') as String,
        tehsilName: (d['tehsilName'] ?? '') as String,
        villageId: (d['villageId'] ?? '') as String,
        villageName: (d['villageName'] ?? '') as String,
      );
}

class AppUser {
  final String uid;
  final String role; // 'customer' या 'worker'
  final String name;
  final String photo; // छोटी फ़ोटो (base64), खाली हो सकती है
  final List<String> skills; // चुने हुए काम
  final String mainSkill; // ⭐ मुख्य काम
  final Map<String, int> rates; // हर काम का रेट (₹/दिन)
  final int experience;
  final String about;
  final Address address;
  final bool available;
  final int ratingSum, ratingCount, followerCount, reportCount;
  final bool verified;
  final bool banned; // एडमिन ने बैन किया – लॉगिन बंद, किसी को नहीं दिखता
  final List<String> hiddenFrom; // जिन्हें इसने ब्लॉक किया – उन्हें ये नहीं दिखेगा
  final DateTime? createdAt;
  // संपर्क: contactSet=false यानी पुराना खाता – कॉल/WhatsApp बटन चालू, नंबर लिखा नहीं दिखता
  final bool contactSet, hasCall, hasWa, hasEmail;
  final String callShown, waShown; // दूसरों को दिखने वाला (आधा छुपा हो सकता है) नंबर

  AppUser({
    required this.uid,
    required this.role,
    required this.name,
    required this.photo,
    required this.skills,
    required this.mainSkill,
    required this.rates,
    required this.experience,
    required this.about,
    required this.address,
    required this.available,
    required this.ratingSum,
    required this.ratingCount,
    required this.followerCount,
    required this.reportCount,
    required this.verified,
    this.banned = false,
    required this.hiddenFrom,
    this.createdAt,
    this.contactSet = false,
    this.hasCall = false,
    this.hasWa = false,
    this.hasEmail = false,
    this.callShown = '',
    this.waShown = '',
  });

  bool get isWorker => role == 'worker';
  bool get canCall => contactSet ? hasCall : true;
  bool get canWa => contactSet ? hasWa : true;
  bool get canMail => contactSet && hasEmail;
  double get rating => ratingCount == 0 ? 0 : ratingSum / ratingCount;

  /// 3 या ज़्यादा रिपोर्ट → जाँच होने तक छिपा (verified को छोड़कर)
  bool get underReview => reportCount >= 3 && !verified;

  int rateFor(String skill) => rates[skill] ?? rates[mainSkill] ?? 0;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final r = <String, int>{};
    if (d['rates'] is Map) {
      (d['rates'] as Map).forEach((k, v) => r[k.toString()] = _int(v));
    }
    return AppUser(
      uid: doc.id,
      role: (d['role'] ?? 'customer') as String,
      name: (d['name'] ?? '') as String,
      photo: (d['photo'] ?? '') as String,
      skills: _strList(d['skills']),
      mainSkill: (d['mainSkill'] ?? '') as String,
      rates: r,
      experience: _int(d['experience']),
      about: (d['about'] ?? '') as String,
      address: Address.fromMap(d),
      available: d['available'] == true,
      ratingSum: _int(d['ratingSum']),
      ratingCount: _int(d['ratingCount']),
      followerCount: _int(d['followerCount']),
      reportCount: _int(d['reportCount']),
      verified: d['verified'] == true,
      banned: d['banned'] == true,
      hiddenFrom: _strList(d['hiddenFrom']),
      createdAt: _date(d['createdAt']),
      contactSet: d['contactSet'] == true,
      hasCall: d['hasCall'] == true,
      hasWa: d['hasWa'] == true,
      hasEmail: d['hasEmail'] == true,
      callShown: (d['callShown'] ?? '') as String,
      waShown: (d['waShown'] ?? '') as String,
    );
  }
}

/// एडमिन की सेटिंग (Firestore: config/app) – सबके ऐप पर लागू
class AppConfig {
  final bool announcementOn;
  final String announcement;
  final int minBuild; // इससे पुराना ऐप → "नया वर्ज़न डालें"
  final String updateMsg;
  final String updateUrl;
  final bool maintenance; // ऐप रोकना (एडमिन को छोड़कर)
  final String maintenanceMsg;

  const AppConfig({
    this.announcementOn = false,
    this.announcement = '',
    this.minBuild = 0,
    this.updateMsg = '',
    this.updateUrl = '',
    this.maintenance = false,
    this.maintenanceMsg = '',
  });

  factory AppConfig.fromMap(Map<String, dynamic>? d) {
    d ??= {};
    return AppConfig(
      announcementOn: d['announcementOn'] == true,
      announcement: (d['announcement'] ?? '') as String,
      minBuild: _int(d['minBuild']),
      updateMsg: (d['updateMsg'] ?? '') as String,
      updateUrl: (d['updateUrl'] ?? '') as String,
      maintenance: d['maintenance'] == true,
      maintenanceMsg: (d['maintenanceMsg'] ?? '') as String,
    );
  }
}

/// शिकायत – एडमिन के लिए पूरी जानकारी
class AdminComplaint {
  final String id, uid, name, phone, topic, text, image, status, reply;
  final DateTime? at;
  AdminComplaint(this.id, this.uid, this.name, this.phone, this.topic, this.text, this.image,
      this.status, this.reply, this.at);
  factory AdminComplaint.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    String g(String k) => (d[k] ?? '').toString();
    return AdminComplaint(doc.id, g('uid'), g('name'), g('phone'), g('topic'), g('text'),
        g('image'), d['status'] == null ? 'open' : g('status'), g('reply'), _date(d['createdAt']));
  }
}

class JobPost {
  final String id, ownerUid, ownerName, title, category, details, date;
  final int workersNeeded, rate;
  final Address address;
  final String status; // 'open' / 'done' (पुराने: 'closed')
  final String kind; // 'hire' = कारीगर चाहिए, 'available' = मैं खाली हूँ
  final String closeReason; // 'here' / 'elsewhere' / 'cancelled'
  final List<String> images;
  final DateTime? createdAt;
  final int likeCount;

  JobPost({
    required this.id,
    required this.ownerUid,
    required this.ownerName,
    required this.title,
    required this.category,
    required this.details,
    required this.date,
    required this.workersNeeded,
    required this.rate,
    required this.address,
    required this.status,
    this.kind = 'hire',
    this.closeReason = '',
    this.images = const [],
    this.createdAt,
    this.likeCount = 0,
  });

  bool get isOpen => status == 'open';
  bool get isAvailableKind => kind == 'available';
  /// 15 दिन से पुरानी चालू पोस्ट – सबके सामने से हट जाती है, मालिक से "काम हो गया?" पूछा जाता है
  bool get isStale =>
      isOpen && createdAt != null && DateTime.now().difference(createdAt!).inDays >= 15;

  factory JobPost.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return JobPost(
      id: doc.id,
      ownerUid: (d['ownerUid'] ?? '') as String,
      ownerName: (d['ownerName'] ?? '') as String,
      title: (d['title'] ?? '') as String,
      category: (d['category'] ?? 'other') as String,
      details: (d['details'] ?? '') as String,
      date: (d['date'] ?? '') as String,
      workersNeeded: _int(d['workersNeeded']),
      rate: _int(d['rate']),
      address: Address.fromMap(d),
      status: (d['status'] ?? 'open') as String,
      kind: (d['kind'] ?? 'hire') as String,
      closeReason: (d['closeReason'] ?? '') as String,
      images: [for (final x in (d['images'] as List? ?? const [])) x.toString()],
      createdAt: _date(d['createdAt']),
      likeCount: _int(d['likeCount']),
    );
  }
}

/// दो लोगों की चैट (chats/{id})
class ChatInfo {
  final String id, last, lastBy;
  final List<String> users;
  final DateTime? lastAt;
  final Map<String, int> unread;
  ChatInfo(this.id, this.users, this.last, this.lastBy, this.lastAt, this.unread);

  String other(String me) => users.firstWhere((u) => u != me, orElse: () => '');
  int unreadFor(String me) => unread[me] ?? 0;

  factory ChatInfo.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final un = <String, int>{};
    if (d['unread'] is Map) {
      (d['unread'] as Map).forEach((k, v) => un[k.toString()] = _int(v));
    }
    return ChatInfo(doc.id, _strList(d['users']), (d['last'] ?? '') as String, (d['lastBy'] ?? '') as String,
        _date(d['lastAt']), un);
  }
}

class ChatMessage {
  final String id, from, text;
  final DateTime? at;
  ChatMessage(this.id, this.from, this.text, this.at);
  factory ChatMessage.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ChatMessage(doc.id, (d['from'] ?? '') as String, (d['text'] ?? '') as String, _date(d['at']));
  }
}

class Review {
  final String uid, name, text;
  final int stars;
  final DateTime? at;
  Review(this.uid, this.name, this.text, this.stars, this.at);
  factory Review.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Review(doc.id, (d['name'] ?? '') as String, (d['text'] ?? '') as String,
        _int(d['stars']), _date(d['at']));
  }
}

/// "मेरे लोग" फ़ीड की एक ख़बर
class Activity {
  final String id, uid, name, photo, type, text, jobId;
  final List<String> images;
  final DateTime? at;
  Activity({
    required this.id,
    required this.uid,
    required this.name,
    required this.photo,
    required this.type,
    required this.text,
    required this.jobId,
    required this.images,
    this.at,
  });
  factory Activity.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Activity(
      id: doc.id,
      uid: (d['uid'] ?? '') as String,
      name: (d['name'] ?? '') as String,
      photo: (d['photo'] ?? '') as String,
      type: (d['type'] ?? '') as String,
      text: (d['text'] ?? '') as String,
      jobId: (d['jobId'] ?? '') as String,
      images: _strList(d['images']),
      at: _date(d['at']),
    );
  }
}

class Complaint {
  final String id, topic, text, status, reply;
  final DateTime? at;
  Complaint(this.id, this.topic, this.text, this.status, this.reply, this.at);
  factory Complaint.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return Complaint(doc.id, (d['topic'] ?? '') as String, (d['text'] ?? '') as String,
        (d['status'] ?? 'open') as String, (d['reply'] ?? '') as String, _date(d['createdAt']));
  }
}

class Place {
  final String id, name;
  final String alt; // अंग्रेज़ी नाम (खोज के लिए)
  const Place(this.id, this.name, {this.alt = ''});
}
