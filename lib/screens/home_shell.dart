import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/db.dart';
import '../widgets/common.dart';
import 'chat_tab.dart';
import '../services/app_config.dart';
import 'home_tab.dart';
import 'jobs_tab.dart';
import 'me_tab.dart';
import 'bazaar_tab.dart';

/// नीचे 5 टैब: होम · काम · चैट · बाज़ार · प्रोफ़ाइल
class HomeShell extends StatefulWidget {
  final AppUser me;
  const HomeShell({super.key, required this.me});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  String _hidden = '';

  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return Scaffold(
      body: ValueListenableBuilder<AppConfig>(
        valueListenable: appConfig,
        builder: (context, cfg, _) {
          final show = cfg.announcementOn && cfg.announcement.isNotEmpty && _hidden != cfg.announcement;
          final tabs = ValueListenableBuilder<int>(
            valueListenable: categoriesVersion,
            builder: (context, v, _) => IndexedStack(index: tab, children: [
              HomeTab(key: ValueKey('h$v'), me: me, openWork: () => go(1)),
              JobsTab(key: ValueKey('j$v'), me: me),
              ChatTab(me: me),
              BazaarTab(me: me),
              MeTab(me: me),
            ]),
          );
          if (!show) return tabs;
          return Column(children: [
            Material(
              color: const Color(0xFFFFF4D6),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
                  child: Row(children: [
                    const Text('📢 ', style: TextStyle(fontSize: 18)),
                    Expanded(
                        child: Text(cfg.announcement,
                            style: const TextStyle(
                                fontSize: 14, color: Color(0xFF5C3D00), fontWeight: FontWeight.w600))),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => setState(() => _hidden = cfg.announcement),
                    ),
                  ]),
                ),
              ),
            ),
            Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: tabs)),
          ]);
        },
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE8E8E8))),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
            child: Row(children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: i == 2
                      ? StreamBuilder<List<ChatInfo>>(
                          stream: Db.i.myChats(),
                          builder: (context, s) {
                            final n = (s.data ?? []).fold<int>(0, (a, x) => a + x.unreadFor(Db.i.uid));
                            return _NavButton(item: _items[i], selected: tab == i, badge: n, onTap: () => go(i));
                          })
                      : _NavButton(item: _items[i], selected: tab == i, onTap: () => go(i)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon, activeIcon;
  final Color color;
  const _NavItem(this.label, this.icon, this.activeIcon, this.color);
}

const _items = [
  _NavItem('होम', Icons.home_outlined, Icons.home_rounded, Color(0xFF1E8E3E)),
  _NavItem('काम', Icons.handyman_outlined, Icons.handyman_rounded, Color(0xFFEF6C00)),
  _NavItem('चैट', Icons.chat_bubble_outline_rounded, Icons.chat_bubble_rounded, Color(0xFF1565C0)),
  _NavItem('बाज़ार', Icons.storefront_outlined, Icons.storefront_rounded, Color(0xFF8E24AA)),
  _NavItem('प्रोफ़ाइल', Icons.person_outline_rounded, Icons.person_rounded, Color(0xFFD81B60)),
];

/// रंगीन बटन: चुनते ही आइकन उछलता है और पीछे रंगीन गोली खिल जाती है
class _NavButton extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final int badge;
  final VoidCallback onTap;
  const _NavButton({required this.item, required this.selected, required this.onTap, this.badge = 0});

  @override
  Widget build(BuildContext context) {
    final c = selected ? item.color : const Color(0xFF7A7A7A);
    Widget icon = AnimatedScale(
      scale: selected ? 1.25 : 1.0,
      duration: const Duration(milliseconds: 450),
      curve: Curves.elasticOut,
      child: Icon(selected ? item.activeIcon : item.icon, color: c, size: 26),
    );
    if (badge > 0) {
      icon = Badge(
        backgroundColor: kRed,
        label: Text(badge > 99 ? '99+' : '$badge'),
        child: icon,
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          width: selected ? 58 : 40,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? item.color.withOpacity(0.16) : Colors.transparent,
            borderRadius: BorderRadius.circular(17),
          ),
          child: icon,
        ),
        const SizedBox(height: 2),
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 250),
          style: TextStyle(fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w500, color: c),
          child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ]),
    );
  }
}
