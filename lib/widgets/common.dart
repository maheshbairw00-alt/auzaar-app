import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/categories.dart';
import '../models/models.dart';
import '../services/db.dart';

// ───────────── रंग (हरा थीम) ─────────────
const kGreen = Color(0xFF1E8E3E);
const kDark = Color(0xFF0F5A26);
const kSoft = Color(0xFFE8F5EC);
const kRed = Color(0xFFC62828);
const kGold = Color(0xFFF2A900);

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: kGreen).copyWith(
    primary: kGreen,
    onPrimary: Colors.white,
    secondary: kDark,
    error: kRed,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: Colors.white,
    appBarTheme: const AppBarTheme(
      backgroundColor: kGreen,
      foregroundColor: Colors.white,
      centerTitle: false,
      titleTextStyle: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Colors.white),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: kGreen,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        foregroundColor: kGreen,
        side: const BorderSide(color: kGreen, width: 1.6),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: kGreen, width: 2),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    ),
    navigationBarTheme: NavigationBarThemeData(
      indicatorColor: kSoft,
      labelTextStyle: WidgetStateProperty.all(const TextStyle(fontSize: 12)),
    ),
  );
}

// ───────────── छोटे काम ─────────────

void toast(BuildContext context, String msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(msg)));
}

String timeAgo(DateTime? t) {
  if (t == null) return 'अभी';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'अभी';
  if (d.inMinutes < 60) return '${d.inMinutes} मिनट पहले';
  if (d.inHours < 24) return '${d.inHours} घंटे पहले';
  if (d.inDays == 1) return 'कल';
  if (d.inDays < 30) return '${d.inDays} दिन पहले';
  return '${t.day}/${t.month}/${t.year}';
}

String initials(String name) {
  final t = name.trim();
  if (t.isEmpty) return '?';
  final chars = t.characters.toList();
  // देवनागरी में मात्रा के साथ दो अक्षर अच्छे लगते हैं (जैसे "रा")
  return chars.take(chars.length > 1 && _isMatra(chars[1]) ? 2 : 1).join();
}

bool _isMatra(String c) => RegExp(r'[ा-्ँ-ः]').hasMatch(c);

const _avatarColors = [kGreen, Color(0xFF6A4C93), Color(0xFFC77700), Color(0xFF1565C0), kDark, Color(0xFFAD1457)];

class Avatar extends StatelessWidget {
  final String name;
  final String photo;
  final double size;
  final bool? available;
  const Avatar({super.key, required this.name, this.photo = '', this.size = 56, this.available});

  @override
  Widget build(BuildContext context) {
    Widget inner;
    if (photo.isNotEmpty) {
      inner = ClipOval(
        child: Image.memory(base64Decode(photo),
            width: size, height: size, fit: BoxFit.cover, gaplessPlayback: true,
            errorBuilder: (_, __, ___) => _letter()),
      );
    } else {
      inner = _letter();
    }
    if (available == null) return inner;
    return Stack(children: [
      inner,
      Positioned(
        right: 1,
        bottom: 1,
        child: Container(
          width: size * .24,
          height: size * .24,
          decoration: BoxDecoration(
            color: available! ? const Color(0xFF2ECC40) : Colors.grey.shade400,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
        ),
      ),
    ]);
  }

  Widget _letter() => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _avatarColors[name.hashCode.abs() % _avatarColors.length],
          shape: BoxShape.circle,
        ),
        child: Text(initials(name),
            style: TextStyle(color: Colors.white, fontSize: size * .38, fontWeight: FontWeight.bold)),
      );
}

class Base64Image extends StatelessWidget {
  final String data;
  final double? height;
  const Base64Image(this.data, {super.key, this.height});
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(base64Decode(data),
            height: height, width: double.infinity, fit: BoxFit.cover, gaplessPlayback: true,
            errorBuilder: (_, __, ___) => Container(color: Colors.grey.shade300)),
      );
}

class Chip2 extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const Chip2(this.text, {super.key, this.bg = const Color(0xFFF1F1F1), this.fg = const Color(0xFF444444)});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(fontSize: 12, color: fg)),
      );
}

class StatusChip extends StatelessWidget {
  final bool available;
  const StatusChip(this.available, {super.key});
  @override
  Widget build(BuildContext context) => available
      ? const Chip2('🟢 खाली', bg: Color(0xFFE3F4E6), fg: Color(0xFF1B5E20))
      : const Chip2('⚪ व्यस्त', bg: Color(0xFFEEEEEE), fg: Color(0xFF666666));
}

class WarningBox extends StatelessWidget {
  const WarningBox({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF4D6),
          border: Border.all(color: const Color(0xFFF2C14E)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Text.rich(TextSpan(children: [
          TextSpan(text: '⚠️ सावधान: ', style: TextStyle(fontWeight: FontWeight.bold)),
          TextSpan(text: 'काम देखे बिना कोई एडवांस पैसा न दें। नंबर किसी के साथ शेयर न करें।'),
        ]), style: TextStyle(fontSize: 13, color: Color(0xFF7A5200))),
      );
}

class SectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  const SectionTitle(this.text, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 16, 0, 8),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, color: kDark))),
          if (trailing != null) trailing!,
        ]),
      );
}

class CategoryTile extends StatelessWidget {
  final Category c;
  final VoidCallback onTap;
  final bool selected, main;
  final double emojiSize;
  const CategoryTile(this.c,
      {super.key, required this.onTap, this.selected = false, this.main = false, this.emojiSize = 28});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Stack(clipBehavior: Clip.none, children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(2, 10, 2, 8),
          decoration: BoxDecoration(
            color: selected ? kSoft : Colors.white,
            border: Border.all(
                color: selected ? kGreen : const Color(0xFFE6E6E6), width: selected ? 2.4 : 1.5),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(c.emoji, style: TextStyle(fontSize: emojiSize)),
            const SizedBox(height: 4),
            Text(c.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12, height: 1.25)),
          ]),
        ),
        if (main)
          Positioned(
            top: -8,
            right: -4,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(color: kGold, borderRadius: BorderRadius.circular(8)),
              child: const Text('⭐ मुख्य',
                  style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
            ),
          )
        else if (selected)
          const Positioned(
            top: -8,
            right: -4,
            child: CircleAvatar(
                radius: 10,
                backgroundColor: kGreen,
                child: Icon(Icons.check, size: 14, color: Colors.white)),
          ),
      ]),
    );
  }
}

class Stars extends StatelessWidget {
  final double value;
  final double size;
  const Stars(this.value, {super.key, this.size = 16});
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 1; i <= 5; i++)
          Icon(i <= value.round() ? Icons.star_rounded : Icons.star_outline_rounded,
              color: kGold, size: size),
      ]);
}

// ───────────── कॉल / WhatsApp ─────────────

/// बटन दबाने पर ही नंबर लाया जाता है (पूरा नंबर सामने वाले के फ़ोन/WhatsApp में खुलता है)।
Future<void> contactUser(BuildContext context, String otherUid, {required bool whatsapp, String message = ''}) async {
  final phone = await Db.i.getPhone(otherUid, whatsapp: whatsapp);
  if (!context.mounted) return;
  if (phone == null) {
    toast(context, 'इन्होंने ये संपर्क नहीं जोड़ा। चैट से बात करें');
    return;
  }
  final digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
  final uri = whatsapp
      ? Uri.parse('https://wa.me/$digits${message.isEmpty ? '' : '?text=${Uri.encodeComponent(message)}'}')
      : Uri(scheme: 'tel', path: phone);
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    toast(context, whatsapp ? 'WhatsApp नहीं खुला' : 'कॉल नहीं लगी');
  }
}

Future<void> emailUser(BuildContext context, String otherUid) async {
  final e = await Db.i.getEmail(otherUid);
  if (!context.mounted) return;
  if (e == null) {
    toast(context, 'इन्होंने ईमेल नहीं जोड़ा');
    return;
  }
  final ok = await launchUrl(Uri(scheme: 'mailto', path: e), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) toast(context, 'ईमेल ऐप नहीं खुला');
}

/// चैट (अगर onChat दी हो), कॉल और WhatsApp – कॉल/WhatsApp तभी जब उस आदमी ने नंबर जोड़ा हो
class ContactButtons extends StatelessWidget {
  final String otherUid;
  final AppUser? user;
  final VoidCallback? onChat;
  final String message;
  final double height;
  const ContactButtons(
      {super.key, required this.otherUid, this.user, this.onChat, this.message = '', this.height = 52});

  @override
  Widget build(BuildContext context) {
    final canCall = user?.canCall ?? true;
    final canWa = user?.canWa ?? true;
    final items = <Widget>[
      if (onChat != null)
        FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: Size.fromHeight(height), padding: const EdgeInsets.symmetric(horizontal: 6)),
          onPressed: onChat,
          icon: const Icon(Icons.chat_bubble_outline),
          label: const Text('चैट'),
        ),
      if (canCall)
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: Size.fromHeight(height),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            foregroundColor: kGreen,
            side: const BorderSide(color: kGreen, width: 2),
          ),
          onPressed: () => contactUser(context, otherUid, whatsapp: false),
          icon: const Icon(Icons.call),
          label: const Text('कॉल'),
        ),
      if (canWa)
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            minimumSize: Size.fromHeight(height),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            foregroundColor: const Color(0xFF128C3E),
            side: const BorderSide(color: Color(0xFF25D366), width: 2),
          ),
          onPressed: () => contactUser(context, otherUid, whatsapp: true, message: message),
          icon: const Icon(Icons.chat),
          label: const Text('WhatsApp'),
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Row(children: [
      for (var i = 0; i < items.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: SizedBox(height: height, child: items[i])),
      ],
    ]);
  }
}

/// सादा पेज: लोडिंग / ख़ाली / एरर
class Centered extends StatelessWidget {
  final String text;
  final bool loading;
  const Centered(this.text, {super.key, this.loading = false});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (loading) const CircularProgressIndicator(),
            if (loading) const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, color: Colors.black54)),
          ]),
        ),
      );
}

Future<bool> confirm(BuildContext context, String title, String body,
    {String yes = 'हाँ', Color color = kGreen}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('रद्द')),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size(90, 44)),
          onPressed: () => Navigator.pop(c, true),
          child: Text(yes),
        ),
      ],
    ),
  );
  return r == true;
}
