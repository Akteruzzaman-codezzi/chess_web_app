import 'package:bcf_mobile/chess.dart';
import 'package:flutter_test/flutter_test.dart';

/// The board part of a FEN.
String fen(List<String> board) => [
  for (var r = 0; r < 8; r++)
    board
        .sublist(r * 8, r * 8 + 8)
        .map((p) => p.isEmpty ? '1' : p)
        .join()
        .replaceAllMapped(RegExp('1+'), (m) => '${m[0]!.length}'),
].join('/');

void main() {
  test('replays castling, comments and variations', () {
    final game =
        parsePgn(
          '[White "A"]\n[Black "B"]\n\n1. e4 {best} e5 2. Nf3 (2. f4 (2. d4) exf4) Nc6 3. Bb5 a6 4. Ba4 Nf6 5. O-O *',
        ).single;
    expect(game.moves.length, 9);
    expect(fen(game.positions.last), 'r1bqkb1r/1ppp1ppp/p1n2n2/4p3/B3P3/5N2/PPPP1PPP/RNBQ1RK1');
  });

  test('takes in passing, promotes and leaves a pinned piece alone', () {
    final passing = parsePgn('1. e4 a6 2. e5 d5 3. exd6 *').single;
    expect(fen(passing.positions.last), 'rnbqkbnr/1pp1pppp/p2P4/8/8/8/PPPP1PPP/RNBQKBNR');
    final promoted = parsePgn('[FEN "8/P6k/8/8/8/8/7K/8 w - - 0 1"]\n\n1. a8=Q *').single;
    expect(fen(promoted.positions.last), 'Q7/7k/8/8/8/8/7K/8');
    // The knight on d2 is pinned, so Nf3 means the other one.
    final pinned = parsePgn('[FEN "4k3/8/8/8/1b6/8/3N4/4K1N1 w - - 0 1"]\n\n1. Nf3 *').single;
    expect(fen(pinned.positions.last), '4k3/8/8/8/1b6/5N2/3N4/4K3');
  });

  test('reads several games and stops at a half-sent move', () {
    final games = parsePgn('[Event "x"]\n[White "A"]\n\n1. d4 d5 *\n\n[Event "x"]\n[White "C"]\n\n1. c4 Nz *');
    expect(games.map((g) => g.moves.length), [2, 1]);
  });
}
