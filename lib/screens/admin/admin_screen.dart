import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/admin_db.dart';
import '../../services/app_config.dart';
import '../../widgets/common.dart';
import 'admin_moderation.dart';
import 'admin_settings.dart';
import 'admin_users.dart';

/// 🛡️ एडमिन पैनल – सिर्फ़ मालिक और उसके बनाए हेल्पर को दिखता है
class AdminScreen extends StatefulWidget {
  final AppUser me;
  const AdminScreen({super.key, required this.me});
  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  late Future<Map<String, int>> _stats = AdminDb.i.stats();

  void _reload() => setState(() => _stats = AdminDb.i.stats());

  Future<void> _push(Widget w) async {
    await Navigator.push(context, MaterialPageRoute(builder: (_) => w));
    _reload();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('🛡️ एडमिन पैनल'),
          backgroundColor: kGreen,
          foregroundColor: Colors.white,
          actions: [IconButton(onPressed: _reload, icon: const Icon(Icons.refresh))],
        ),
        body: RefreshIndicator(
          onRefresh: () async => _reload(),
          child: FutureBuilder<Map<String, int>>(
            future: _stats,
            builder: (context, snap) {
              final s = snap.data ?? const <String, int>{};
              String n(String k) {
                final v = s[k];
                if (v == null) return '…';
                if (v < 0) return '–';
                return '$v';
              }

              final cfg = appConfig.value;
              return ListView(padding: const EdgeInsets.all(14), children: [
                if (cfg.maintenance)
                  _banner('🚧 ऐप अभी रुका हुआ है (मेंटेनेंस) – आम लोग इस्तेमाल नहीं कर पा रहे।', kRed),
                if (cfg.announcementOn && cfg.announcement.isNotEmpty)
                  _banner('📢 घोषणा चालू है: ${cfg.announcement}', kDark),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.1,
                  children: [
                    _stat('कुल लोग', n('users')),
                    _stat('कारीगर', n('workers')),
                    _stat('खुले काम', n('jobs')),
                    _stat('आज नए', '+${n('today')}'),
                  ],
                ),
                const SizedBox(height: 16),
                const SectionTitle('काम जो बाकी है'),
                _row(Icons.support_agent, 'शिकायतें', 'जवाब दें, बंद करें', s['complaints'] ?? 0,
                    () => _push(const ComplaintsAdminScreen())),
                _row(Icons.flag_outlined, 'रिपोर्ट हुई प्रोफ़ाइल', 'जाँचें, वापस लाएँ, बैन करें', s['reported'] ?? 0,
                    () => _push(const ReportsAdminScreen())),
                _row(Icons.photo_library_outlined, 'फ़ोटो जाँच', 'नई फ़ोटो देखें, गलत हटाएँ', s['photos'] ?? 0,
                    () => _push(const PhotoReviewScreen())),
                _row(Icons.verified_outlined, 'वेरिफ़ाई करें', 'भरोसेमंद कारीगर को ✔ टिक', 0,
                    () => _push(const VerifyScreen())),
                const SizedBox(height: 12),
                const SectionTitle('लोग और काम'),
                _row(Icons.people_outline, 'लोग खोजें', 'नाम से खोजें, बैन / वेरिफ़ाई, रिव्यू', 0,
                    () => _push(const UserSearchScreen())),
                _row(Icons.block, 'बैन किए लोग', 'कुल ${n('banned')}', 0, () => _push(const BannedUsersScreen())),
                _row(Icons.work_outline, 'काम की पोस्ट', 'फ़र्ज़ी पोस्ट हटाएँ', 0, () => _push(const JobsAdminScreen())),
                _row(Icons.place_outlined, 'नई तहसील / गाँव', 'नाम सुधारें, गलत हटाएँ', 0,
                    () => _push(const PlacesAdminScreen())),
                _row(Icons.bar_chart, 'जगह वार गिनती', 'किस ज़िले में कितने, कौन सा काम कम', 0,
                    () => _push(const RegionStatsScreen())),
                const SizedBox(height: 12),
                const SectionTitle('ऐप कंट्रोल'),
                _row(Icons.campaign_outlined, 'घोषणा · अपडेट · मेंटेनेंस', 'सबके ऐप पर संदेश, ऐप रोकना', 0,
                    () => _push(const AppControlScreen())),
                _row(Icons.category_outlined, 'काम की श्रेणी जोड़ें', 'बिना नया APK बनाए', 0,
                    () => _push(const CategoriesAdminScreen())),
                if (isOwner)
                  _row(Icons.admin_panel_settings_outlined, 'एडमिन / हेल्पर', 'किसे पैनल मिले – सिर्फ़ आप बदल सकते हैं', 0,
                      () => _push(const AdminsScreen())),
                const SizedBox(height: 24),
              ]);
            },
          ),
        ),
      );

  Widget _banner(String t, Color c) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: c.withOpacity(.08), borderRadius: BorderRadius.circular(12)),
        child: Text(t, style: TextStyle(color: c, fontWeight: FontWeight.w600)),
      );

  Widget _stat(String label, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(color: kSoft, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
          Text(label, style: const TextStyle(color: kDark, fontSize: 13)),
          Text(value, style: const TextStyle(color: kDark, fontSize: 24, fontWeight: FontWeight.bold)),
        ]),
      );

  Widget _row(IconData icon, String title, String sub, int badge, VoidCallback onTap) => Card(
        margin: const EdgeInsets.only(bottom: 8),
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFEAEAEA))),
        child: ListTile(
          leading: Icon(icon, color: kGreen, size: 28),
          title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
          subtitle: Text(sub),
          trailing: badge > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xFFFFEBEE), borderRadius: BorderRadius.circular(12)),
                  child: Text('$badge', style: const TextStyle(color: kRed, fontWeight: FontWeight.bold)),
                )
              : const Icon(Icons.chevron_right),
          onTap: onTap,
        ),
      );
}
