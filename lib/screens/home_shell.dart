import 'package:flutter/material.dart';

import '../models/models.dart';
import '../services/app_config.dart';
import 'feed_tab.dart';
import 'jobs_tab.dart';
import 'me_tab.dart';
import 'search_tab.dart';

/// नीचे 4 टैब: खोजें · काम · मेरे लोग · प्रोफ़ाइल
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
              SearchTab(key: ValueKey('s$v'), me: me, openFeed: () => go(2)),
              JobsTab(me: me),
              FeedTab(me: me),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.search), label: 'खोजें'),
          NavigationDestination(icon: Icon(Icons.work_outline), selectedIcon: Icon(Icons.work), label: 'काम पोस्ट'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'मेरे लोग'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'प्रोफ़ाइल'),
        ],
      ),
    );
  }
}
