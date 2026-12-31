import 'dart:async';

import 'package:flutter/material.dart';

import '../api/models.dart';
import '../chess.dart';
import '../ui/app_scope.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// How often an open game asks for new moves; the website does the same.
const liveRefresh = Duration(seconds: 10);

/// Rounds that have moves or a broadcast address.
class LiveScreen extends StatelessWidget {
  const LiveScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(context.t('live'))),
    body: AsyncView<List<Json>>(
      load: () async => (await context.api.get('/api/v1/public/live') as List).cast<Json>(),
      builder:
          (context, items, reload) => [
            if (items.isEmpty) Empty(context.t('liveNone')),
            for (final item in items)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  leading: const Icon(Icons.sensors, color: Bcf.accent),
                  title: Text(context.pick(item['nameEn'] as String?, item['nameBn'] as String?)),
                  subtitle: Text(
                    '${context.t('round')} ${context.number(item['round'] as int)} · '
                    '${context.t('liveUpdated')} ${context.day(date(item['updatedAt'])?.toLocal())}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap:
                      () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => LiveRoundScreen(item['tournamentId'] as String, item['round'] as int),
                        ),
                      ),
                ),
              ),
          ],
    ),
  );
}

/// One round: the chosen board, its moves and the other boards. Follows the latest move.
class LiveRoundScreen extends StatefulWidget {
  const LiveRoundScreen(this.id, this.round, {super.key});
  final String id;
  final int round;
  @override
  State<LiveRoundScreen> createState() => _LiveRoundScreenState();
}

class _LiveRoundScreenState extends State<LiveRoundScreen> with WidgetsBindingObserver {
  Json? _data;
  Object? _error;
  List<ChessGame> _games = const [];
  String? _pgn;
  int _board = 0;
  bool _busy = false, _active = true;

  /// Null follows the latest move.
  int? _ply;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    _timer = Timer.periodic(liveRefresh, (_) {
      // Nothing is asked for while the app is in the background.
      if (_active) _load();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;
    if (_active) _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted || _busy) return;
    _busy = true;
    try {
      final data = await context.api.get('/api/v1/public/tournaments/${widget.id}/live/${widget.round}') as Json;
      if (!mounted) return;
      setState(() {
        final pgn = data['pgn'] as String? ?? '';
        if (pgn != _pgn) _games = parsePgn(_pgn = pgn);
        _data = data;
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          data == null
              ? context.t('live')
              : context.pick(data['nameEn'] as String?, data['nameBn'] as String?),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body:
          data == null
              ? Center(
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
              )
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: _content(context, data),
                ),
              ),
    );
  }

  List<Widget> _content(BuildContext context, Json data) {
    final link = data['externalUrl'] as String?;
    final game = _games.isEmpty ? null : _games[_board < _games.length ? _board : 0];
    final shown = game == null ? 0 : (_ply ?? game.moves.length).clamp(0, game.moves.length);
    return [
      if (_error != null) Banner2(context.problem(_error!)),
      Text(
        '${context.t('round')} ${context.number(widget.round)}',
        style: const TextStyle(color: Bcf.muted),
      ),
      const SizedBox(height: 8),
      if (game == null)
        Empty(context.t('liveNoMoves'))
      else ...[
        Text(game.black, style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: ChessBoard(game.positions[shown], label: game.moves.take(shown).join(' ')),
          ),
        ),
        const SizedBox(height: 6),
        Text('${game.white}   ${game.result}', style: const TextStyle(fontWeight: FontWeight.w700)),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              icon: const Icon(Icons.first_page),
              tooltip: context.t('moveFirst'),
              onPressed: () => setState(() => _ply = 0),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_left),
              tooltip: context.t('moveBack'),
              onPressed: shown == 0 ? null : () => setState(() => _ply = shown - 1),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right),
              tooltip: context.t('moveNext'),
              onPressed: shown >= game.moves.length ? null : () => setState(() => _ply = shown + 1),
            ),
            IconButton(
              icon: const Icon(Icons.last_page),
              tooltip: context.t('moveLast'),
              onPressed: () => setState(() => _ply = null),
            ),
          ],
        ),
        Text(
          [
            for (var i = 0; i < shown; i++) '${i.isEven ? '${i ~/ 2 + 1}. ' : ''}${game.moves[i]}',
          ].join(' '),
          style: const TextStyle(color: Bcf.muted),
        ),
        if (_games.length > 1) Section(context.t('liveBoards')),
        if (_games.length > 1)
          for (final (i, other) in _games.indexed)
            Card(
              margin: const EdgeInsets.only(bottom: 8),
              color: i == _board ? const Color(0xFFDCEAE4) : null,
              child: ListTile(
                dense: true,
                selected: i == _board,
                leading: Text(context.number(i + 1)),
                title: Text('${other.white} – ${other.black}'),
                trailing: Text(other.result),
                onTap:
                    () => setState(() {
                      _board = i;
                      _ply = null;
                    }),
              ),
            ),
      ],
      if (link != null) ...[Section(context.t('liveElsewhere')), SelectableText(link)],
    ];
  }
}

class ChessBoard extends StatelessWidget {
  const ChessBoard(this.squares, {super.key, this.label = ''});
  final List<String> squares;
  final String label;

  static const _pieces = {'k': '♚', 'q': '♛', 'r': '♜', 'b': '♝', 'n': '♞', 'p': '♟'};

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    image: true,
    child: ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder:
              (context, box) => GridView.count(
                crossAxisCount: 8,
                padding: EdgeInsets.zero,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final (i, piece) in squares.indexed)
                    ColoredBox(
                      color: (i ~/ 8 + i) % 2 == 1 ? const Color(0xFF8FB3A3) : const Color(0xFFEDF2EF),
                      child:
                          piece.isEmpty
                              ? null
                              : Center(
                                child: Text(
                                  _pieces[piece.toLowerCase()]!,
                                  textScaler: TextScaler.noScaling,
                                  style: TextStyle(
                                    fontFamily: 'ChessPieces',
                                    fontSize: box.maxWidth / 8 * 0.78,
                                    height: 1,
                                    color: piece == piece.toUpperCase() ? Bcf.surface : Bcf.ink,
                                    shadows:
                                        piece == piece.toUpperCase()
                                            ? const [
                                              Shadow(blurRadius: 2),
                                              Shadow(blurRadius: 2),
                                            ]
                                            : null,
                                  ),
                                ),
                              ),
                    ),
                ],
              ),
        ),
      ),
    ),
  );
}
