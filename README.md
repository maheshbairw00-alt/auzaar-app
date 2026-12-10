# 🔨 औज़ार – हर काम का औज़ार

गाँव के कारीगर, मज़दूर, ठेकेदार, ड्राइवर, टेंट-डीजे वाले – सब एक ऐप में।
Flutter + Firebase से बना है। APK अपने-आप GitHub पर बनता है, इसके लिए कंप्यूटर की ज़रूरत नहीं।

---

## ✅ ऐप चालू करने के 5 कदम

### कदम 1 – Firebase प्रोजेक्ट बनाएँ
1. https://console.firebase.google.com खोलें और **Add project** दबाएँ। नाम `auzaar` रखें।
2. **Build → Authentication → Get started → Sign-in method → Phone** को **Enable** करें।
   - टेस्ट करने के लिए नीचे **Phone numbers for testing** में अपना नंबर और कोई भी 6 अंकों का OTP डाल दें (जैसे 123456)। ऐसे नंबर पर SMS नहीं जाता और कोई पैसा नहीं लगता।
   - असली SMS भेजने के लिए Firebase **Blaze (pay-as-you-go)** प्लान माँग सकता है। शुरुआत में हर दिन कुछ SMS मुफ़्त मिलते हैं।
3. **Build → Firestore Database → Create database** दबाएँ:
   - Location: **asia-south1 (Mumbai)**
   - **Production mode** चुनें।
4. Firestore में **Rules** टैब खोलें। इस रिपॉज़िटरी की `firestore.rules` फ़ाइल पूरी कॉपी करके वहाँ पेस्ट करें और **Publish** दबाएँ।
5. (ज़रूरी नहीं, पर अच्छा है) **Indexes → Composite → Add index** में ये डालें:
   - Collection: `activities`
   - Fields: `uid` Ascending, `at` Descending

### कदम 2 – Android ऐप जोड़ें
1. Firebase में ⚙️ **Project settings → Your apps → Android आइकन** दबाएँ।
2. Package name में `com.auzaar.app` डालें।
3. **SHA-1** और **SHA-256** चाबियाँ डालें। ये आपको अलग फ़ाइल में भेजी गई हैं (`Auzaar signing key - GUPT.txt`)।
   - SHA-256 डालने के लिए बाद में Project settings में **Add fingerprint** दबाएँ।
4. **google-services.json** डाउनलोड करें और उसे किसी टेक्स्ट ऐप में खोलें।
5. GitHub पर `lib/firebase_options.dart` फ़ाइल खोलें, ✏️ (Edit) दबाएँ, और 4 जगह `PASTE_...` हटाकर ये वैल्यू डालें:

| फ़ाइल में | google-services.json में कहाँ मिलेगा |
|---|---|
| `apiKey` | `"current_key": "AIza…"` |
| `appId` | `"mobilesdk_app_id": "1:…:android:…"` |
| `messagingSenderId` | `"project_number": "…"` |
| `projectId` | `"project_id": "…"` |

6. **Commit changes** दबाएँ।

### कदम 3 – Signing key GitHub में डालें (एक बार)
GitHub रिपॉज़िटरी में **Settings → Secrets and variables → Actions → New repository secret** खोलें और दो secret बनाएँ:

| Name | Value |
|---|---|
| `KEYSTORE_BASE64` | `Auzaar signing key - GUPT.txt` में दी गई लंबी लाइन |
| `KEYSTORE_PASSWORD` | उसी फ़ाइल में दिया गया पासवर्ड |

⚠️ ये फ़ाइल किसी को न दें और GitHub पर अपलोड न करें। Play Store पर ऐप अपडेट करने के लिए यही चाबी चाहिए होगी, इसलिए इसे Google Drive में संभाल कर रखें।

### कदम 4 – APK बनवाएँ
- **Actions** टैब खोलें → **APK बनाओ** → **Run workflow** दबाएँ।
- 10-15 मिनट बाद हरा ✔ आ जाएगा।
- फिर रिपॉज़िटरी के **Releases** में जाएँ और **auzaar.apk** डाउनलोड करके फ़ोन में इंस्टॉल करें।
- इसके बाद जब भी कोई फ़ाइल बदलोगे, GitHub अपने-आप नया APK बना देगा।

लाल ❌ आए तो उस बिल्ड को खोलें, एरर वाली लाइन का स्क्रीनशॉट लें और Claude को भेज दें।

### कदम 5 – Play Store (जब तैयार हों)
1. https://play.google.com/console पर डेवलपर अकाउंट बनाएँ (एक बार $25 लगते हैं)।
2. Releases से **auzaar-playstore.aab** फ़ाइल अपलोड करें।
3. Privacy policy के लिए इस रिपॉज़िटरी की `PRIVACY_POLICY.md` फ़ाइल का लिंक दें।
4. Play App Signing चालू होने पर Play Console एक **नई SHA-1** देगा। वो भी Firebase में Add fingerprint करके डाल दें, वरना Play Store वाले ऐप में OTP नहीं आएगा।

---

## 👮 एडमिन का काम (Firebase Console → Firestore से)
- **reports:** रिपोर्ट यहाँ आती हैं। जिस प्रोफ़ाइल पर 3 या ज़्यादा रिपोर्ट आ जाएँ, वो सर्च से अपने-आप छिप जाती है।
  - जाँच के बाद सब ठीक निकले तो `users/{id}` में `reportCount` को 0 कर दें।
  - प्रोफ़ाइल फ़र्ज़ी हो तो पूरा document डिलीट कर दें।
- **complaints:** मदद / शिकायत यहाँ आती हैं। जवाब देने के लिए `reply` में जवाब लिखें और `status` को `resolved` कर दें। ये जवाब यूज़र को ऐप में दिख जाएगा।
- **Verified निशान:** किसी कारीगर से मिलकर या वीडियो कॉल पर जाँच लें, फिर `users/{id}` में `verified` को `true` कर दें।
- **नया काम (कैटेगरी) जोड़ना:** `lib/data/categories.dart` में एक लाइन जोड़ दें।
- **तहसील / गाँव:** लोग ऐप से खुद जोड़ते हैं, ये `tehsils` और `villages` में दिखते हैं। गलत नाम हो तो वहीं से डिलीट कर दें।

---

## 🔒 सुरक्षा कैसे काम करती है
- **नंबर छिपा रहता है:** स्क्रीन पर कभी नहीं दिखता। कोई "कॉल" दबाए तभी सर्वर से आता है और सीधे फ़ोन में खुलता है।
- **ब्लॉक:** ब्लॉक हुए आदमी को ब्लॉक करने वाले की आईडी, प्रोफ़ाइल और नंबर कुछ नहीं दिखता, और वो ऐप से कॉल भी नहीं कर सकता। ये सर्वर के नियमों से पक्का है।
  - ब्लॉक करने वाले को "ब्लॉक किए लोग" में उसकी आईडी दिखती है, ताकि वहाँ से अनब्लॉक कर सके।
- **रेटिंग:** सिर्फ़ वही दे सकता है जिसने ऐप से कॉल या WhatsApp किया हो। हर आदमी एक कारीगर को एक ही बार रेटिंग दे सकता है।
- **रिपोर्ट:** एक आदमी की रिपोर्ट एक ही बार गिनी जाती है। 3 रिपोर्ट आने पर प्रोफ़ाइल अपने-आप छिप जाती है।
- **उम्र:** 18+ का टिक लगाए बिना आईडी नहीं बनती।
- **अकाउंट डिलीट:** यूज़र खुद अपना सारा डेटा मिटा सकता है। ये Play Store के लिए भी ज़रूरी है।
- आधार, GPS लोकेशन या कॉन्टैक्ट लिस्ट – ऐप इनमें से कुछ नहीं लेता।

---

## 📁 फ़ाइलें
```
lib/
  main.dart                  ऐप की शुरुआत
  firebase_options.dart      ⚠️ यहाँ Firebase की चाबियाँ डालें
  data/categories.dart       सारे काम (6 सेक्शन, 49 काम)
  data/districts.dart        राजस्थान के 41 ज़िले
  models/models.dart         डेटा का ढाँचा
  services/db.dart           Firestore का सारा काम
  widgets/                   बटन, कार्ड, गाँव चुनने वाला
  screens/
    login_screen.dart        मोबाइल + OTP
    profile_form_screen.dart आईडी बनाना / प्रोफ़ाइल बदलना
    home_shell.dart          नीचे के 4 टैब
    search_tab.dart          होम (खोजें)
    worker_list_screen.dart  किसी काम के लोगों की लिस्ट
    worker_profile_screen.dart प्रोफ़ाइल, फ़ॉलो, रेटिंग, रिपोर्ट, ब्लॉक
    jobs_tab.dart            काम टैब + काम पोस्ट करो
    feed_tab.dart            मेरे लोग (फ़ीड)
    me_tab.dart              मेरी प्रोफ़ाइल, ब्लॉक लिस्ट, काम की फ़ोटो
    help_screen.dart         मदद / शिकायत
    policy_screen.dart       नियम, प्राइवेसी, हमारे बारे में
firestore.rules              सर्वर के सुरक्षा नियम
tools/patch_android.py       APK बनाते समय Android सेटिंग
.github/workflows/build-apk.yml  APK अपने-आप बनाने वाला
```
