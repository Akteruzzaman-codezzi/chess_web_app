import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/widgets.dart';

class MembershipScreen extends StatefulWidget {
  const MembershipScreen({super.key});
  @override
  State<MembershipScreen> createState() => _MembershipScreenState();
}

class _MembershipScreenState extends State<MembershipScreen> {
  final _reference = TextEditingController();
  String? _tier;
  int _method = 2;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AsyncView<(Memberships, bool)>(
    load: () => context.session.memberships(),
    builder: (context, data, reload) {
      final (memberships, offline) = data;
      final pending = memberships.history.any((m) => m.status == 'Pending');
      final tier = memberships.tiers.where((t) => t.id == _tier).firstOrNull;
      return [
        if (offline) Banner2(context.t('offlineSaved')),
        Section(context.t('history')),
        if (memberships.history.isEmpty) const Empty(),
        for (final m in memberships.history)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              child: ListTile(
                title: Text('${context.pick(m.tierEn, m.tierBn)} · ${context.money(m.fee)}'),
                subtitle: Text(
                  [
                    if (m.startsOn != null) '${context.day(m.startsOn)} – ${context.day(m.endsOn)}',
                    if (m.statusReason != null) m.statusReason!,
                  ].join('\n'),
                ),
                trailing: StatusChip(context.t('status.${m.status}'), color: StatusChip.colorFor(m.status)),
              ),
            ),
          ),
        if (!offline && !pending && memberships.tiers.isNotEmpty) ...[
          Section(context.t('applyMembership')),
          for (final t in memberships.tiers)
            Card(
              child: RadioListTile<String>(
                value: t.id,
                groupValue: _tier,
                onChanged: (v) => setState(() => _tier = v),
                title: Text(context.pick(t.nameEn, t.nameBn)),
                subtitle: Text(
                  [
                    '${context.money(t.fee)} · ${context.number(t.months)} ${context.t('months')}',
                    context.pick(t.benefitsEn, t.benefitsBn),
                  ].where((s) => s.isNotEmpty).join('\n'),
                ),
              ),
            ),
          if (tier != null) ...[
            const SizedBox(height: 12),
            if (tier.fee > 0) ...[
              Text(context.t('payHelp')),
              const SizedBox(height: 8),
              PaymentFields(
                method: _method,
                reference: _reference,
                onMethod: (v) => setState(() => _method = v),
              ),
            ],
            ActionButton(
              label: context.t('apply'),
              action: () async {
                await context.api.post('/api/v1/me/memberships', {
                  'tierId': tier.id,
                  'paymentMethod': tier.fee > 0 ? _method : 1,
                  'paymentReference': tier.fee > 0 ? _reference.text.trim() : null,
                });
                _reference.clear();
                _tier = null;
                await reload();
              },
            ),
          ],
        ],
      ];
    },
  );
}
