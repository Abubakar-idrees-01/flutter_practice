// ignore_for_file: avoid_print
// Prints engine speed and depth on a few positions:
//   flutter test tool/engine_bench_test.dart

import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/engine/position.dart';
import 'package:matemind/engine/search.dart';

void main() {
  test('bench', () {
    for (final fen in [
      Position.startFen,
      'r1bqkb1r/pppp1ppp/2n2n2/4p3/2B1P3/5N2/PPPP1PPP/RNBQK2R w KQkq - 4 4',
      'r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1',
    ]) {
      final w = Stopwatch()..start();
      final r = Searcher(Position(fen)).search(timeMs: 1500);
      print('depth ${r.depth} nodes ${r.nodes} ms ${w.elapsedMilliseconds} '
          'nps ${(r.nodes * 1000 / w.elapsedMilliseconds).round()} move ${moveToUci(r.move)} score ${r.score}');
      for (final d in [2, 3, 4]) {
        final w2 = Stopwatch()..start();
        Searcher(Position(fen)).scoreAllMoves(d);
        print('  scoreAllMoves($d): ${w2.elapsedMilliseconds} ms');
      }
    }
  });
}
