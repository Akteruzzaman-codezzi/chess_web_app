import 'package:flutter/material.dart';

import '../ui/app_scope.dart';
import '../ui/widgets.dart';
import 'arbiter/events_screen.dart';
import 'live_screen.dart';
import 'notifications_screen.dart';
import 'player/home_screen.dart';
import 'player/membership_screen.dart';
import 'player/tournaments_screen.dart';
import 'profile_screen.dart';

/// The tabs depend on what the account is: a player, an official, or both.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  String? _selected;

  @override
  Widget build(BuildContext context) {
    final session = context.session;
    final isPlayer = session.player != null;
    final isOfficial = session.arbiter;
    final tabs = <({String key, IconData icon, Widget body})>[
      if (isPlayer) (key: 'home', icon: Icons.badge_outlined, body: const PlayerHomeScreen()),
      if (isOfficial) (key: 'events', icon: Icons.sports_outlined, body: const EventsScreen()),
      (key: 'tournaments', icon: Icons.emoji_events_outlined, body: const TournamentsScreen()),
      if (isPlayer) (key: 'membership', icon: Icons.card_membership_outlined, body: const MembershipScreen()),
      (key: 'profile', icon: Icons.person_outline, body: const ProfileScreen()),
    ];
    final found = tabs.indexWhere((t) => t.key == _selected);
    final index = found < 0 ? 0 : found;
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Logo(size: 28),
            const SizedBox(width: 10),
            Flexible(child: Text(context.t(tabs[index].key), overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.sensors),
            tooltip: context.t('live'),
            onPressed:
                () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const LiveScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            tooltip: context.t('notifications'),
            onPressed:
                () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(builder: (_) => const NotificationsScreen()),
                ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (session.offline)
            InkWell(
              onTap: session.restore,
              child: Banner2('${context.t('offlineSaved')} ${context.t('retry')} ↻'),
            ),
          if (session.me!.mfaRequired) Banner2(context.t('mfaNeeded')),
          Expanded(child: KeyedSubtree(key: ValueKey(tabs[index].key), child: tabs[index].body)),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => setState(() => _selected = tabs[i].key),
        destinations: [
          for (final t in tabs) NavigationDestination(icon: Icon(t.icon), label: context.t(t.key)),
        ],
      ),
    );
  }
}
