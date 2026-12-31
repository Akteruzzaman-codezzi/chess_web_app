import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../api/models.dart';
import '../../ui/app_scope.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'event_screen.dart';

class ResultsTab extends StatefulWidget {
  const ResultsTab({super.key, required this.id, required this.event});
  final String id;
  final OfficialTournament event;
  @override
  State<ResultsTab> createState() => _ResultsTabState();
}

class _ResultsTabState extends State<ResultsTab> with AutomaticKeepAliveClientMixin {
  List<Game>? _games;
  Object? _error;
  int? _round;

  /// Results chosen but not yet saved, by board number.
  final _changes = <int, int>{};

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<List<Game>> _fetch() async => (await loadEvent(context, widget.id)).games;

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final games = await _fetch();
      if (!mounted) return;
      setState(() {
        _games = games;
        _error = null;
        _round ??= games.isEmpty ? 1 : games.map((g) => g.round).reduce((a, b) => a > b ? a : b);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  List<Game> _boards(List<Game> games) =>
      games.where((g) => g.round == _round).toList()..sort((a, b) => a.board.compareTo(b.board));

  Future<bool> _discard() async {
    if (_changes.isEmpty) return true;
    final yes = await confirm(context, context.t('unsaved'), yes: context.t('discard'));
    if (yes) setState(_changes.clear);
    return yes;
  }

  /// One board at a time, saying what was on screen, so another arbiter's entry is never overwritten.
  Future<void> _save() async {
    final round = _round!;
    final api = context.api;
    var conflict = false;
    // Changing a result that is already recorded needs a reason (the server insists).
    String? reason;
    if (_boards(_games!).any((g) => _changes.containsKey(g.board) && g.result != Result.pending)) {
      reason = await _askReason();
      if (reason == null || !mounted) return;
    }
    for (final game in _boards(_games!)) {
      final result = _changes[game.board];
      if (result == null) continue;
      try {
        await api.put('/api/v1/me/arbiter/events/${widget.id}/rounds/$round/boards/${game.board}', {
          'result': result,
          'expected': game.result,
          'reason': reason,
        });
      } on ApiException catch (e) {
        if (e.status != 409) rethrow;
        conflict = true;
      }
      _changes.remove(game.board);
    }
    if (!mounted) return;
    setState(() {});
    await _load();
    if (mounted) context.notify(context.t(conflict ? 'conflict' : 'saved'));
  }

  Future<String?> _askReason() async {
    var text = '';
    final reason = await showDialog<String>(
      context: context,
      builder:
          (dialog) => AlertDialog(
            content: TextField(
              autofocus: true,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(labelText: context.t('correctionReason')),
              onChanged: (value) => text = value,
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog), child: Text(context.t('cancel'))),
              FilledButton(
                onPressed: () {
                  if (text.trim().isNotEmpty) Navigator.pop(dialog, text.trim());
                },
                child: Text(context.t('confirm')),
              ),
            ],
          ),
    );
    return reason;
  }

  Future<void> _choose(Game game) async {
    final value = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder:
          (sheet) => SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var r = Result.pending; r <= Result.bothForfeit; r++)
                    ListTile(
                      title: Text(context.t('result.$r')),
                      trailing: Text(Result.symbols[r]),
                      selected: r == (_changes[game.board] ?? game.result),
                      onTap: () => Navigator.pop(sheet, r),
                    ),
                ],
              ),
            ),
          ),
    );
    if (value == null || !mounted) return;
    setState(() => value == game.result ? _changes.remove(game.board) : _changes[game.board] = value);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final games = _games;
    if (games == null) {
      return Center(
        child:
            _error == null
                ? const CircularProgressIndicator()
                : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Empty(context.problem(_error!)),
                    OutlinedButton(onPressed: _load, child: Text(context.t('retry'))),
                  ],
                ),
      );
    }
    final names = {for (final e in widget.event.entries) e.id: e.nameEn};
    final allowed = widget.event.status == 'Published';
    final boards = _boards(games);
    return PopScope(
      canPop: _changes.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _discard()) navigator.pop();
      },
      child: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                for (var r = 1; r <= widget.event.rounds; r++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('${context.t('round')} ${context.number(r)}'),
                      selected: r == _round,
                      onSelected: (_) async {
                        if (r != _round && await _discard()) setState(() => _round = r);
                      },
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                if (await _discard()) await _load();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  if (boards.isEmpty) Empty(context.t('noPairings')),
                  for (final g in boards)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        color: _changes.containsKey(g.board) ? const Color(0xFFFBF5E6) : null,
                        child: ListTile(
                          leading: Text(
                            context.number(g.board),
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          title: Text(
                            '□ ${names[g.white] ?? '?'}\n'
                            '■ ${g.black == null ? context.t('bye') : names[g.black] ?? '?'}',
                          ),
                          trailing: Text(
                            Result.symbols[_changes[g.board] ?? g.result],
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: Bcf.primary,
                            ),
                          ),
                          // A bye is decided by the pairing.
                          onTap: allowed && g.black != null ? () => _choose(g) : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (_changes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: ActionButton(
                  label: context.t('saveResults', {'count': _changes.length}),
                  action: _save,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
