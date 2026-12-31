import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../logic.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'tournament_screen.dart';

typedef _HomeData =
    ({
      Memberships memberships,
      List<MyTournament> tournaments,
      List<Json> ratings,
      String? website,
      bool offline,
    });

class PlayerHomeScreen extends StatelessWidget {
  const PlayerHomeScreen({super.key});

  @override
  Widget build(BuildContext context) => AsyncView<_HomeData>(
    load: () async {
      final session = context.session;
      final (memberships, offline) = await session.memberships();
      var tournaments = <MyTournament>[];
      try {
        tournaments = list(await session.api.get('/api/v1/me/tournaments'), MyTournament.fromJson);
      } on ApiException catch (e) {
        // The card must still show without a connection.
        if (!e.offline) rethrow;
      }
      var ratings = <Json>[];
      final number = session.player?.bcfNumber;
      if (number != null) {
        try {
          final found = await session.api.get('/api/v1/public/ratings/players/$number') as Json;
          ratings = (found['current'] as List? ?? const []).cast<Json>();
        } on ApiException {
          // Not published for juniors, and not needed for the card.
        }
      }
      return (
        memberships: memberships,
        tournaments: tournaments,
        ratings: ratings,
        website: await session.websiteUrl(),
        offline: offline,
      );
    },
    builder: (context, data, reload) {
      final now = DateTime.now();
      final alerts = alertsFor(data.memberships, data.tournaments, now);
      final next = nextEntered(data.tournaments, now);
      return [
        if (data.offline) Banner2(context.t('offlineSaved')),
        IdCard(player: context.session.player!, membership: data.memberships.current, website: data.website),
        if (data.ratings.isNotEmpty) ...[
          Section(context.t('ratings')),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final r in data.ratings)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Column(
                      children: [
                        Text('${r['rating']}', style: Theme.of(context).textTheme.titleLarge),
                        Text(context.t('rating.${r['type']}'), style: const TextStyle(color: Bcf.muted)),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
        if (next != null) ...[
          Section(context.t('nextTournament')),
          Card(
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              leading: const Icon(Icons.event_outlined, color: Bcf.primary),
              title: Text(context.pick(next.nameEn, next.nameBn)),
              subtitle: Text('${context.day(next.startDate)} · ${next.venue}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => TournamentScreen(next.id, name: context.pick(next.nameEn, next.nameBn)),
                  ),
                );
                await reload();
              },
            ),
          ),
        ],
        Section(context.t('alerts')),
        if (alerts.isEmpty) Empty(context.t('noAlerts'), 8),
        for (final alert in alerts)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.notifications_none, color: Bcf.warning),
                title: Text(
                  context.t('alert.${alert.kind.name}', {
                    if (alert.days != null) 'days': alert.days!,
                    if (alert.tournament != null)
                      'name': context.pick(alert.tournament!.nameEn, alert.tournament!.nameBn),
                  }),
                ),
                trailing: alert.tournament == null ? null : const Icon(Icons.chevron_right),
                onTap:
                    alert.tournament == null
                        ? null
                        : () async {
                          await Navigator.push(
                            context,
                            MaterialPageRoute<void>(builder: (_) => TournamentScreen(
                              alert.tournament!.id,
                              name: context.pick(alert.tournament!.nameEn, alert.tournament!.nameBn),
                            )),
                          );
                          await reload();
                        },
              ),
            ),
          ),
      ];
    },
  );
}

/// The digital ID card with the QR an arbiter scans.
class IdCard extends StatelessWidget {
  const IdCard({super.key, required this.player, required this.membership, required this.website});
  final MyPlayer player;
  final Membership? membership;
  final String? website;

  @override
  Widget build(BuildContext context) {
    final m = membership;
    final token = m?.cardToken;
    const light = TextStyle(color: Color(0xFFB7C9C2), fontSize: 12);
    return Container(
      decoration: BoxDecoration(
        color: Bcf.deep,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Bcf.gold, width: 1.5),
      ),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Logo(size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.t('app'),
                      style: const TextStyle(color: Bcf.surface, fontWeight: FontWeight.w700),
                    ),
                    Text(context.t('idCard'), style: light),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            context.pick(player.nameEn, player.nameBn),
            style: const TextStyle(color: Bcf.surface, fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            '${context.t('bcfId')}  ${player.bcfNumber ?? '–'}',
            style: const TextStyle(color: Bcf.gold, fontSize: 18, fontWeight: FontWeight.w600),
          ),
          if (m != null) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Container(
                  color: Bcf.surface,
                  child: StatusChip(context.t('status.${m.status}'), color: StatusChip.colorFor(m.status)),
                ),
                Text(
                  '${context.pick(m.tierEn, m.tierBn)} · ${context.t('validUntil')} ${context.day(m.endsOn)}',
                  style: light,
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          // Only a paid membership that has not run out gets a code.
          if (token != null && m!.status == 'Active') ...[
            Center(
              child: Container(
                color: Bcf.surface,
                padding: const EdgeInsets.all(8),
                // The same content as the portal's card: the public check, or the bare code.
                child: QrImageView(data: website == null ? token : '$website/en/verify/$token', size: 180),
              ),
            ),
            const SizedBox(height: 8),
            Text(context.t('showCard'), textAlign: TextAlign.center, style: light),
          ] else if (m == null)
            Text(context.t('noCard'), style: light),
        ],
      ),
    );
  }
}
