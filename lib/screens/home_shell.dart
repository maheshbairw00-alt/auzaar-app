import 'package:flutter/material.dart';

import '../models/models.dart';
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

  void go(int i) => setState(() => tab = i);

  @override
  Widget build(BuildContext context) {
    final me = widget.me;
    return Scaffold(
      body: IndexedStack(index: tab, children: [
        SearchTab(me: me, openFeed: () => go(2)),
        JobsTab(me: me),
        FeedTab(me: me),
        MeTab(me: me),
      ]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: go,
        destinations: const [
          NavigationDestination(icon: Icon(Icons.search), label: 'खोजें'),
          NavigationDestination(icon: Icon(Icons.work_outline), selectedIcon: Icon(Icons.work), label: 'काम'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'मेरे लोग'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'प्रोफ़ाइल'),
        ],
      ),
    );
  }
}
