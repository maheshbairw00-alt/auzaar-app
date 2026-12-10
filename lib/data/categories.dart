/// सारे काम (कैटेगरी), सेक्शन के हिसाब से।
/// नया काम जोड़ना हो तो बस यहाँ एक लाइन जोड़ दें। id कभी न बदलें।
class Category {
  final String id;
  final String emoji;
  final String name;
  final List<String> keywords; // सर्च के लिए दूसरे नाम
  const Category(this.id, this.emoji, this.name, [this.keywords = const []]);
}

class Section {
  final String id;
  final String emoji;
  final String name;
  final List<Category> items;
  const Section(this.id, this.emoji, this.name, this.items);
}

const _baseSections = <Section>[
  Section('ghar', '🏠', 'घर-निर्माण', [
    Category('rajmistri', '🧱', 'राजमिस्त्री', ['mistri', 'मिस्त्री', 'मकान', 'चिनाई']),
    Category('majdoor', '💪', 'मज़दूर', ['मजदूर', 'labour', 'लेबर', 'बेलदार']),
    Category('thekedar', '👷', 'ठेकेदार', ['contractor', 'ठेका']),
    Category('bijli', '⚡', 'बिजली', ['electrician', 'बिजली मिस्त्री', 'वायरिंग']),
    Category('plumber', '🚰', 'प्लंबर', ['नल', 'पाइप', 'फिटिंग']),
    Category('painter', '🎨', 'पेंटर', ['पुताई', 'रंग']),
    Category('badhai', '🪚', 'बढ़ई', ['carpenter', 'खाती', 'फर्नीचर']),
    Category('welder', '🔥', 'वेल्डर', ['वेल्डिंग', 'गेट', 'ग्रिल']),
  ]),
  Section('kheti', '🌾', 'खेती-बाड़ी', [
    Category('sinchai', '💧', 'सिंचाई / पानी देना', ['पानी', 'पिलाना', 'क्यारी']),
    Category('khet_majdoor', '🧑‍🌾', 'खेत मज़दूर', ['बुवाई', 'निराई', 'कटाई', 'लावणी']),
    Category('spray', '🧴', 'दवा / स्प्रे', ['छिड़काव', 'खाद']),
    Category('thresher', '🌾', 'थ्रेशर / हार्वेस्टर', ['कंबाइन', 'मशीन']),
    Category('tractor', '🚜', 'ट्रैक्टर / JCB किराया', ['जुताई', 'jcb', 'ट्रैक्टर']),
    Category('boring', '🕳️', 'बोरिंग', ['ट्यूबवेल', 'कुआँ']),
    Category('tarbandi', '🚧', 'तारबंदी / बाड़', ['बाड़', 'तार', 'fencing']),
    Category('ladai', '🛻', 'लदाई / ढुलाई', ['भराई', 'माल']),
  ]),
  Section('pashu', '🐄', 'पशुपालन', [
    Category('pashu_dekhbhal', '🐄', 'पशु देखभाल', ['गाय', 'भैंस', 'दूध', 'चारा-पानी']),
    Category('chara', '🌿', 'चारा कटाई', ['कुट्टी', 'घास']),
    Category('charwaha', '🐐', 'चरवाहा', ['बकरी', 'चराना', 'ग्वाला']),
    Category('pashu_doctor', '🩺', 'पशु डॉक्टर', ['टीका', 'इलाज', 'वेटनरी']),
  ]),
  Section('driver', '🚗', 'ड्राइवर', [
    Category('tractor_driver', '🚜', 'ट्रैक्टर ड्राइवर', ['ड्राइवर']),
    Category('truck_driver', '🚚', 'पिकअप / ट्रक / डंपर', ['ड्राइवर', 'pickup']),
    Category('dj_gadi', '🔊', 'डीजे गाड़ी ड्राइवर', ['ड्राइवर', 'dj']),
    Category('car_driver', '🚙', 'कार / जीप', ['ड्राइवर', 'गाड़ी']),
    Category('jcb_operator', '🏗️', 'JCB ऑपरेटर', ['ड्राइवर', 'jcb']),
    Category('auto', '🛺', 'ऑटो / ई-रिक्शा', ['ड्राइवर', 'रिक्शा']),
    Category('bus_driver', '🚌', 'बस ड्राइवर', ['ड्राइवर']),
    Category('harvester_driver', '🌾', 'हार्वेस्टर ड्राइवर', ['ड्राइवर', 'कंबाइन']),
  ]),
  Section('shadi', '🎉', 'शादी-समारोह', [
    Category('tent', '🎪', 'टेंट वाला', ['टेंट', 'tent', 'शामियाना']),
    Category('tent_lagane', '⛺', 'टेंट लगाने वाले', ['टेंट', 'tent']),
    Category('dj', '🔊', 'डीजे वाला', ['dj', 'साउंड']),
    Category('dj_operator', '🎧', 'डीजे ऑपरेटर', ['dj']),
    Category('halwai', '👨‍🍳', 'हलवाई', ['खाना', 'कैटरिंग']),
    Category('waiter', '🍽️', 'वेटर / परोसने वाले', ['परोसना']),
    Category('light', '💡', 'लाइट-सजावट', ['डेकोरेशन', 'सजावट']),
    Category('band', '🥁', 'बैंड-ढोल', ['ढोल', 'बाजा']),
    Category('photo', '📸', 'फ़ोटो-वीडियो', ['फोटो', 'वीडियो', 'कैमरा']),
    Category('ghodi', '🐎', 'घोड़ी / बग्गी', ['बग्गी']),
    Category('pandit', '🙏', 'पंडित जी', ['पूजा', 'शादी']),
    Category('mehndi', '💄', 'मेहंदी / ब्यूटी', ['पार्लर', 'ब्यूटी']),
  ]),
  Section('sewa', '🔧', 'मरम्मत और सेवाएँ', [
    Category('dj_mechanic', '🎛️', 'डीजे / साउंड मैकेनिक', ['dj', 'रिपेयर', 'साउंड']),
    Category('motor', '🔧', 'मोटर / सोलर', ['सोलर', 'पंप', 'मोटर']),
    Category('gadi_mechanic', '🏍️', 'गाड़ी मैकेनिक', ['बाइक', 'मैकेनिक', 'पंचर']),
    Category('tv_fridge', '📺', 'टीवी / फ्रिज रिपेयर', ['रिपेयर', 'फ्रिज']),
    Category('ac', '❄️', 'AC / कूलर', ['कूलर', 'एसी']),
    Category('mobile', '📱', 'मोबाइल', ['मोबाइल रिपेयर']),
    Category('nai', '✂️', 'नाई', ['बाल', 'कटिंग']),
    Category('darji', '🧵', 'दर्जी', ['सिलाई', 'टेलर']),
    Category('other', '➕', 'अन्य', []),
  ]),
];

/// एडमिन पैनल से जोड़ी गई नई श्रेणियाँ (Firestore: config/categories)
/// – बिना नया APK बनाए। हर एक का section, ऊपर वाले 6 में से कोई एक।
class ExtraCategory {
  final Category cat;
  final String sectionId;
  const ExtraCategory(this.cat, this.sectionId);
}

List<ExtraCategory> extraCategories = [];

/// सारे सेक्शन – पहले से बने + एडमिन वाले जोड़कर
List<Section> get sections => [
      for (final s in _baseSections)
        Section(s.id, s.emoji, s.name, [
          // "अन्य" हमेशा सबसे आख़िर में रहे
          ...s.items.where((c) => c.id != 'other'),
          for (final e in extraCategories)
            if (e.sectionId == s.id) e.cat,
          ...s.items.where((c) => c.id == 'other'),
        ]),
    ];

List<Section> get baseSections => _baseSections;

final Map<String, Category> _byId = {
  for (final s in _baseSections)
    for (final c in s.items) c.id: c,
};

Category categoryById(String id) {
  final c = _byId[id];
  if (c != null) return c;
  for (final e in extraCategories) {
    if (e.cat.id == id) return e.cat;
  }
  return const Category('other', '➕', 'अन्य');
}

List<Category> get allCategories => [for (final s in sections) ...s.items];

/// सर्च बार के लिए: नाम या दूसरे नाम से मिलते काम
List<Category> searchCategories(String q) {
  final t = q.trim().toLowerCase();
  if (t.isEmpty) return [];
  return allCategories
      .where((c) =>
          c.name.toLowerCase().contains(t) ||
          c.keywords.any((k) => k.toLowerCase().contains(t)))
      .toList();
}
