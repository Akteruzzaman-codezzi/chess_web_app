/// Just enough chess to replay published games: PGN in, positions out. A port of the website's chess.ts.
library;

class ChessGame {
  ChessGame(this.white, this.black, this.result, this.moves, this.positions);
  final String white, black, result;
  final List<String> moves;

  /// One board per half move, from the start; a square is '' or a FEN letter. Index 0 is a8.
  final List<List<String>> positions;
}

const _start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR';

List<ChessGame> parsePgn(String pgn) => [
  for (final text in pgn.split(RegExp(r'(?=\[Event )|\n\s*\n(?=\[)')))
    if (_parseGame(text) case final game?) game,
];

ChessGame? _parseGame(String text) {
  final tags = {
    for (final m in RegExp(r'\[(\w+)\s+"([^"]*)"\]').allMatches(text)) m[1]!: m[2]!,
  };
  var body = text
      .replaceAll(RegExp(r'\[\w+\s+"[^"]*"\]'), ' ')
      .replaceAll(RegExp(r'\{[^}]*\}'), ' ')
      .replaceAll(RegExp(r';[^\n]*'), ' ');
  // Variations can be nested.
  for (var previous = ''; previous != body;) {
    previous = body;
    body = body.replaceAll(RegExp(r'\([^()]*\)'), ' ');
  }
  final tokens = [
    for (final t in body.split(RegExp(r'\s+')))
      if (RegExp(r'^([KQRBNa-h]|O-O|0-0)').hasMatch(t.replaceFirst(RegExp(r'^\d+\.+'), '')))
        t.replaceFirst(RegExp(r'^\d+\.+'), ''),
  ];
  if ((tags['White'] ?? '').isEmpty && tokens.isEmpty) return null;

  final fen = (tags['FEN'] ?? _start).split(' ');
  var board = [
    for (final c in fen[0].replaceAll('/', '').split(''))
      if (int.tryParse(c) case final empty?) ...List.filled(empty, '') else c,
  ];
  if (board.length != 64) return null;
  var white = fen.length < 2 || fen[1] != 'b';
  final positions = [board];
  final moves = <String>[];
  for (final token in tokens) {
    final next = _play(board, token, white);
    // A feed can be cut off mid move; what came before is still right.
    if (next == null) break;
    board = next;
    white = !white;
    positions.add(board);
    moves.add(token);
  }
  return ChessGame(tags['White'] ?? '', tags['Black'] ?? '', tags['Result'] ?? '*', moves, positions);
}

List<String>? _play(List<String> board, String san, bool white) {
  final move = san.replaceFirst(RegExp(r'[+#!?]+$'), '');
  String own(String piece) => white ? piece : piece.toLowerCase();
  if (RegExp(r'^[O0]-[O0]').hasMatch(move)) {
    final next = [...board];
    final row = white ? 56 : 0;
    final long = RegExp(r'^[O0]-[O0]-[O0]').hasMatch(move);
    next[row + 4] = '';
    next[row + (long ? 0 : 7)] = '';
    next[row + (long ? 2 : 6)] = own('K');
    next[row + (long ? 3 : 5)] = own('R');
    return next;
  }
  final parts = RegExp(r'^([KQRBN])?([a-h])?([1-8])?x?([a-h])([1-8])(?:=?([QRBN]))?$').firstMatch(move);
  if (parts == null) return null;
  final piece = parts[1] ?? 'P';
  final file = parts[2], rank = parts[3], promotion = parts[6];
  int column(String letter) => letter.codeUnitAt(0) - 97;
  final to = (8 - int.parse(parts[5]!)) * 8 + column(parts[4]!);
  for (var from = 0; from < 64; from++) {
    if (board[from] != own(piece)) continue;
    if (file != null && from % 8 != column(file)) continue;
    if (rank != null && 8 - from ~/ 8 != int.parse(rank)) continue;
    // Of two pieces that could go there, a pinned one is not meant.
    if (!_reaches(board, from, to, white) || _inCheck(_moved(board, from, to), white)) continue;
    final result = _moved(board, from, to);
    if (promotion != null) result[to] = own(promotion);
    return result;
  }
  return null;
}

List<String> _moved(List<String> board, int from, int to) {
  final next = [...board];
  // A pawn taking onto an empty square is taking in passing.
  if (next[from].toUpperCase() == 'P' && from % 8 != to % 8 && next[to].isEmpty) {
    next[from ~/ 8 * 8 + to % 8] = '';
  }
  next[to] = next[from];
  next[from] = '';
  return next;
}

bool _reaches(List<String> board, int from, int to, bool white) {
  final dr = to ~/ 8 - from ~/ 8;
  final dc = to % 8 - from % 8;
  final r = dr.abs(), c = dc.abs();
  bool clear() {
    final step = dr.sign * 8 + dc.sign;
    for (var i = from + step; i != to; i += step) {
      if (board[i].isNotEmpty) return false;
    }
    return true;
  }

  switch (board[from].toUpperCase()) {
    case 'N':
      return r * c == 2;
    case 'K':
      return r <= 1 && c <= 1 && r + c > 0;
    case 'R':
      return (dr == 0 || dc == 0) && clear();
    case 'B':
      return r == c && clear();
    case 'Q':
      return (dr == 0 || dc == 0 || r == c) && clear();
    case 'P':
      final forward = white ? -1 : 1;
      if (c == 1) return dr == forward;
      if (c != 0 || board[to].isNotEmpty) return false;
      return dr == forward ||
          (dr == 2 * forward && from ~/ 8 == (white ? 6 : 1) && board[from + forward * 8].isEmpty);
    default:
      return false;
  }
}

bool _inCheck(List<String> board, bool white) {
  final king = board.indexOf(white ? 'K' : 'k');
  if (king < 0) return false;
  for (var i = 0; i < 64; i++) {
    final p = board[i];
    if (p.isEmpty || (p == p.toUpperCase()) == white) continue;
    final attacks =
        p.toUpperCase() == 'P'
            ? (i % 8 - king % 8).abs() == 1 && king ~/ 8 - i ~/ 8 == (white ? 1 : -1)
            : _reaches(board, i, king, !white);
    if (attacks) return true;
  }
  return false;
}
