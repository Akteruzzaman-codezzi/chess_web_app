import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';

typedef _Data = ({Json t, MyTournament? mine});

/// One tournament: information, pairings and results, standings, and the player's own entry.
class TournamentScreen extends StatefulWidget {
  const TournamentScreen(this.id, {super.key, this.name});
  final String id;

  /// The tournament's name for the title, where the caller knows it.
  final String? name;
  @override
  State<TournamentScreen> createState() => _TournamentScreenState();
}

class _TournamentScreenState extends State<TournamentScreen> {
  final _reference = TextEditingController();
  int _method = 2;

  @override
  void dispose() {
    _reference.dispose();
    super.dispose();
  }

  Future<_Data> _load() async {
    final session = context.session;
    MyTournament? mine;
    if (session.player != null) {
      final items = list(await session.api.get('/api/v1/me/tournaments'), MyTournament.fromJson);
      mine = items.where((t) => t.id == widget.id).firstOrNull;
    }
    final t = await session.api.get('/api/v1/public/tournaments/${widget.id}') as Json;
    return (t: t, mine: mine);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.name ?? context.t('tournaments'), overflow: TextOverflow.ellipsis),
        bottom: TabBar(
          tabs: [
            Tab(text: context.t('info')),
            Tab(text: context.t('pairings')),
            Tab(text: context.t('standings')),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          AsyncView<_Data>(load: _load, builder: _info),
          AsyncView<_Data>(load: _load, builder: _pairings),
          AsyncView<_Data>(load: _load, builder: _standings),
        ],
      ),
    ),
  );

  List<Widget> _info(BuildContext context, _Data data, Future<void> Function() reload) {
    final t = data.t;
    String text(String key) => context.pick(t['${key}En'] as String?, t['${key}Bn'] as String?);
    final status = t['status'] as String;
    return [
      Text(
        context.pick(t['nameEn'] as String?, t['nameBn'] as String?),
        style: Theme.of(context).textTheme.headlineSmall?.copyWith(color: Bcf.deep),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: StatusChip(context.t('status.$status'), color: StatusChip.colorFor(status)),
      ),
      const SizedBox(height: 12),
      Fact(
        context.t('schedule'),
        '${context.day(date(t['startDate']))} – ${context.day(date(t['endDate']))}',
      ),
      Fact(context.t('district'), '${t['venue']}, ${text('district')}'),
      Fact(context.t('closes'), context.day(date(t['registrationDeadline']))),
      Fact(context.t('entryFee'), context.money(t['entryFee'] as num)),
      Fact(context.t('rounds'), context.number(t['rounds'] as int)),
      Fact(context.t('timeControl'), t['timeControl'] as String?),
      Fact(
        context.t('entries'),
        '${context.number(t['entryCount'] as int)} / ${context.number(t['capacity'] as int)}',
      ),
      if (data.mine != null && status == 'Published') ..._entry(context, data.mine!, reload),
      for (final key in const ['overview', 'regulations', 'schedule'])
        if (text(key).isNotEmpty) ...[Section(context.t(key)), Text(text(key))],
    ];
  }

  List<Widget> _entry(BuildContext context, MyTournament mine, Future<void> Function() reload) {
    final path = '/api/v1/me/tournaments/${mine.id}';
    Future<void> act(String question, Future<void> Function(ApiClient api) call) async {
      final api = context.api;
      if (!await confirm(context, question)) return;
      await call(api);
      await reload();
    }

    if (!mine.entered) {
      return [
        const SizedBox(height: 12),
        if (mine.refusal != null)
          Banner2(context.t('refusal.${mine.refusal}'))
        else
          ActionButton(
            label: context.t(mine.full ? 'joinWaitlist' : 'enter'),
            action: () => act(context.t('enterAsk'), (api) => api.post('$path/entry')),
          ),
      ];
    }
    return [
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          StatusChip(
            context.t(mine.waitlisted ? 'waitlisted' : 'entered'),
            color: mine.waitlisted ? Bcf.warning : Bcf.success,
          ),
          if (mine.paid) StatusChip(context.t('paid'), color: Bcf.success),
          if (!mine.paid && mine.paymentReference != null)
            StatusChip(context.t('paymentSent'), color: Bcf.warning),
        ],
      ),
      if (mine.entryFee > 0 && !mine.paid) ...[
        Section(context.t('pay')),
        Text(context.t('payHelp')),
        const SizedBox(height: 8),
        PaymentFields(method: _method, reference: _reference, onMethod: (v) => setState(() => _method = v)),
        ActionButton(
          label: context.t('send'),
          action: () async {
            await context.api.put('$path/payment', {
              'paymentMethod': _method,
              'paymentReference': _reference.text.trim(),
            });
            _reference.clear();
            await reload();
          },
        ),
      ],
      if (mine.canWithdraw) ...[
        const SizedBox(height: 12),
        ActionButton(
          label: context.t('withdraw'),
          outlined: true,
          action: () => act(context.t('withdrawAsk'), (api) => api.delete('$path/entry')),
        ),
      ],
    ];
  }

  /// A junior's name is not published.
  String _name(BuildContext context, Object? seat) {
    if (seat == null) return context.t('bye');
    final s = seat as Json;
    final name = context.pick(s['nameEn'] as String?, s['nameBn'] as String?);
    return name.isEmpty ? context.t('junior') : name;
  }

  bool _isMe(BuildContext context, Object? seat) {
    final number = context.session.player?.bcfNumber;
    return number != null && (seat as Json?)?['bcfNumber'] == number;
  }

  List<Widget> _pairings(BuildContext context, _Data data, Future<void> Function() reload) {
    final rounds = (data.t['pairedRounds'] as List).cast<Json>();
    return [
      if (rounds.isEmpty) const Empty(),
      // The latest round is the one people look for.
      for (final round in rounds.reversed) ...[
        Section('${context.t('round')} ${context.number(round['round'] as int)}'),
        for (final g in (round['games'] as List).cast<Json>())
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            color: _isMe(context, g['white']) || _isMe(context, g['black']) ? const Color(0xFFFBF5E6) : null,
            child: ListTile(
              dense: true,
              leading: Text(context.number(g['board'] as int)),
              title: Text('□ ${_name(context, g['white'])}\n■ ${_name(context, g['black'])}'),
              trailing: Text(
                Result.symbols[Result.fromName(g['result'] as String)],
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    ];
  }

  List<Widget> _standings(BuildContext context, _Data data, Future<void> Function() reload) {
    final rows = (data.t['standings'] as List).cast<Json>();
    final teams = (data.t['teamStandings'] as List).cast<Json>();
    return [
      if (rows.isEmpty) const Empty(),
      if (teams.isNotEmpty) Section(context.t('teams')),
      for (final team in teams)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            dense: true,
            leading: Text(context.number(team['rank'] as int)),
            title: Text(context.pick(team['nameEn'] as String?, team['nameBn'] as String?)),
            trailing: Text(
              '${context.number(team['matchPoints'] as num)} · ${context.number(team['boardPoints'] as num)}',
            ),
          ),
        ),
      if (teams.isNotEmpty) Section(context.t('standings')),
      for (final (i, row) in rows.indexed)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          color: _isMe(context, row['player']) ? const Color(0xFFFBF5E6) : null,
          child: ListTile(
            dense: true,
            leading: Text(context.number(i + 1)),
            title: Text(_name(context, row['player'])),
            subtitle: Text(
              'BH ${context.number(row['buchholz'] as num)} · SB ${context.number(row['sonnebornBerger'] as num)}',
            ),
            trailing: Text(
              '${context.number(row['points'] as num)} ${context.t('points')}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
    ];
  }
}
