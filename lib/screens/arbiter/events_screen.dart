import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'away_section.dart';
import 'event_screen.dart';

/// The tournaments this arbiter is appointed to.
class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  @override
  Widget build(BuildContext context) => AsyncView<List<Json>>(
    load: () async => (await context.api.get('/api/v1/me/arbiter/events') as List).cast<Json>(),
    builder:
        (context, events, reload) => [
          Text(context.t('eventsHelp'), style: const TextStyle(color: Bcf.muted)),
          const SizedBox(height: 12),
          if (events.isEmpty) const Empty(),
          for (final t in events)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                child: ListTile(
                  title: Text(context.pick(t['nameEn'] as String?, t['nameBn'] as String?)),
                  subtitle: Text(context.day(date(t['startDate']))),
                  trailing: const Icon(Icons.chevron_right),
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(builder: (_) => EventScreen(t['id'] as String)),
                      ),
                ),
              ),
            ),
          const AwaySection(),
        ],
  );
}
