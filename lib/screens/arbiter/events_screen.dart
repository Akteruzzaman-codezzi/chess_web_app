import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'event_screen.dart';

/// Open tournaments inside the official's area. The API cannot yet say which ones they are appointed to.
class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});
  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  int _pages = 1;

  @override
  Widget build(BuildContext context) => AsyncView<({List<Json> items, int total})>(
    load: () async {
      final api = context.api;
      final items = <Json>[];
      var total = 0;
      for (var page = 1; page <= _pages; page++) {
        // TournamentStatus.Published is 4.
        final result = await api.get('/api/v1/tournaments', {'status': '4', 'page': '$page'}) as Json;
        items.addAll((result['items'] as List).cast<Json>());
        total = result['total'] as int;
      }
      return (items: items, total: total);
    },
    builder:
        (context, data, reload) => [
          Text(context.t('eventsHelp'), style: const TextStyle(color: Bcf.muted)),
          const SizedBox(height: 12),
          if (data.items.isEmpty) const Empty(),
          for (final t in data.items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(t['nameEn'] as String),
                  subtitle: Text(
                    '${context.day(date(t['startDate']))} · '
                    '${context.number(t['entryCount'] as int)} / ${context.number(t['capacity'] as int)}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => EventScreen(t['id'] as String)),
                      ),
                ),
              ),
            ),
          if (data.items.length < data.total)
            OutlinedButton(
              onPressed: () {
                _pages++;
                reload();
              },
              child: Text(context.t('loadMore')),
            ),
        ],
  );
}
