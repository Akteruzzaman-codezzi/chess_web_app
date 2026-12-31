import 'package:flutter/material.dart';

import '../api/models.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// The account's messages, newest first. Opening the screen does not mark them; the button does.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('notifications'))),
    body: AsyncView<Json>(
      load: () async => await context.api.get('/api/v1/me/notifications') as Json,
      builder: (context, data, reload) {
        final items = (data['items'] as List).cast<Json>();
        return [
          if ((data['unread'] as int) > 0)
            OutlinedButton(
              onPressed: () async {
                try {
                  await context.api.post('/api/v1/me/notifications/read');
                  reload();
                } catch (e) {
                  if (context.mounted) context.notify(context.problem(e));
                }
              },
              child: Text(context.t('markAllRead')),
            ),
          if (items.isEmpty) const Empty(),
          for (final n in items)
            ListTile(
              title: Text(
                '${context.t('note.${n['code']}')} — ${n['subject']}',
                style: TextStyle(fontWeight: n['read'] as bool ? FontWeight.normal : FontWeight.w700),
              ),
              subtitle: Text(context.day(date(n['createdAt'])), style: const TextStyle(color: Bcf.muted)),
            ),
        ];
      },
    ),
  );
}
