import 'dart:async';

import 'package:flutter/material.dart';

import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'tournament_screen.dart';

Future<void> _open(BuildContext context, String id, String name) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => TournamentScreen(id, name: name)));

class TournamentsScreen extends StatelessWidget {
  const TournamentsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    if (context.session.player == null) return const PublicTournamentList();
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Material(
            color: Bcf.deep,
            child: TabBar(tabs: [Tab(text: context.t('forMe')), Tab(text: context.t('all'))]),
          ),
          const Expanded(child: TabBarView(children: [_MyTournaments(), PublicTournamentList()])),
        ],
      ),
    );
  }
}

class _MyTournaments extends StatelessWidget {
  const _MyTournaments();
  @override
  Widget build(BuildContext context) => AsyncView<List<MyTournament>>(
    load: () async => list(await context.api.get('/api/v1/me/tournaments'), MyTournament.fromJson),
    builder:
        (context, items, reload) => [
          if (items.isEmpty) const Empty(),
          for (final t in items)
            _TournamentCard(
              title: context.pick(t.nameEn, t.nameBn),
              subtitle:
                  '${context.day(t.startDate)} · ${t.venue}\n'
                  '${context.t('closes')}: ${context.day(t.registrationDeadline)} · ${context.money(t.entryFee)}',
              chip:
                  t.waitlisted
                      ? StatusChip(context.t('waitlisted'), color: Bcf.warning)
                      : t.entered
                      ? StatusChip(context.t('entered'), color: Bcf.success)
                      : t.refusal != null
                      ? StatusChip(context.t('refusal.${t.refusal}'))
                      : null,
              onTap: () async {
                await _open(context, t.id, context.pick(t.nameEn, t.nameBn));
                await reload();
              },
            ),
        ],
  );
}

class _TournamentCard extends StatelessWidget {
  const _TournamentCard({required this.title, required this.subtitle, required this.onTap, this.chip});
  final String title, subtitle;
  final Widget? chip;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(subtitle, style: const TextStyle(color: Bcf.muted)),
              if (chip != null) ...[const SizedBox(height: 8), chip!],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Published tournaments, open to everyone.
class PublicTournamentList extends StatefulWidget {
  const PublicTournamentList({super.key});
  @override
  State<PublicTournamentList> createState() => _PublicTournamentListState();
}

class _PublicTournamentListState extends State<PublicTournamentList> {
  final _items = <Json>[];
  String _search = '';
  int _page = 0, _total = 0, _request = 0;
  bool _loading = false;
  Object? _error;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load(reset: true));
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _load({bool reset = false}) async {
    if (!mounted) return;
    final request = ++_request;
    final page = reset ? 1 : _page + 1;
    setState(() => _loading = true);
    try {
      final result =
          await context.api.get('/api/v1/public/tournaments', {
                'page': '$page',
                if (_search.isNotEmpty) 'search': _search,
              })
              as Json;
      if (!mounted || request != _request) return;
      setState(() {
        if (reset) _items.clear();
        _items.addAll((result['items'] as List).cast<Json>());
        _page = page;
        _total = result['total'] as int;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = e;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => RefreshIndicator(
    onRefresh: () => _load(reset: true),
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          maxLength: 100,
          decoration: InputDecoration(
            labelText: context.t('search'),
            prefixIcon: const Icon(Icons.search),
            counterText: '',
          ),
          onChanged: (value) {
            _debounce?.cancel();
            _debounce = Timer(const Duration(milliseconds: 400), () {
              _search = value.trim();
              _load(reset: true);
            });
          },
        ),
        const SizedBox(height: 12),
        for (final t in _items)
          _TournamentCard(
            title: context.pick(t['nameEn'] as String?, t['nameBn'] as String?),
            subtitle:
                '${context.day(date(t['startDate']))} – ${context.day(date(t['endDate']))}\n'
                '${t['venue']}, ${context.pick(t['districtEn'] as String?, t['districtBn'] as String?)}',
            chip: StatusChip(
              context.t('status.${t['status']}'),
              color: StatusChip.colorFor(t['status'] as String),
            ),
            onTap:
                () => _open(
                  context,
                  t['id'] as String,
                  context.pick(t['nameEn'] as String?, t['nameBn'] as String?),
                ),
          ),
        if (_loading)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (_error != null) ...[
          Empty(context.problem(_error!), 8),
          OutlinedButton(onPressed: () => _load(reset: _items.isEmpty), child: Text(context.t('retry'))),
        ] else if (_items.isEmpty)
          const Empty()
        else if (_items.length < _total)
          OutlinedButton(onPressed: _load, child: Text(context.t('loadMore'))),
      ],
    ),
  );
}
