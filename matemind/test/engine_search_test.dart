import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/engine/engine.dart';
import 'package:matemind/engine/evaluate.dart';
import 'package:matemind/engine/position.dart';
import 'package:matemind/engine/search.dart';

EngineReply best(String fen, {int timeMs = 1500, List<String> moves = const []}) => think(
      EngineRequest(
        startFen: fen,
        moves: moves,
        strength: EngineStrength(maxDepth: 64, timeMs: timeMs),
        seed: 1,
      ),
    )!;

void main() {
  test('start position is roughly equal', () {
    expect(evaluate(Position()), 0);
  });

  test('finds mate in one', () {
    // Back-rank mate: Ra8#.
    expect(best('6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1').move, 'a1a8');
  });

  test('sees a forced mate with two rooks', () {
    final reply = best('6k1/8/6K1/8/8/8/8/R6R w - - 0 1');
    expect(reply.isMate, isTrue);
    expect(reply.score, greaterThan(0));
  });

  test('takes a free queen', () {
    expect(best('4k3/8/8/3q4/8/8/8/3QK3 w - - 0 1').move, 'd1d5');
  });

  test('does not grab a poisoned pawn that loses the queen', () {
    // The e5 pawn is defended by d6: Qxe5+ dxe5 loses the queen for a pawn.
    final reply = best('4k3/8/3p4/4p3/8/8/8/4QK2 w - - 0 1');
    expect(reply.move, isNot('e1e5'));
  });

  test('avoids stalemating when winning', () {
    // K+Q vs K: Qg6?? would be stalemate; the engine must not play it.
    final reply = best('7k/8/5K2/8/8/8/8/6Q1 w - - 0 1');
    expect(reply.move, isNot('g1g6'));
    expect(reply.score, greaterThan(500));
  });

  test('weak levels choose among good-enough moves, deterministically by seed', () {
    const weak = EngineStrength(maxDepth: 2, timeMs: 0, marginCp: 150);
    EngineReply move(int seed) => think(EngineRequest(
          startFen: Position.startFen,
          moves: const [],
          strength: weak,
          seed: seed,
        ))!;
    expect(move(3).move, move(3).move);
    final variety = {for (var s = 0; s < 12; s++) move(s).move};
    expect(variety.length, greaterThan(1));
  });

  test('weak levels still take a hanging queen', () {
    const weak = EngineStrength(maxDepth: 2, timeMs: 0, marginCp: 150);
    for (var seed = 0; seed < 5; seed++) {
      final reply = think(EngineRequest(
        startFen: '4k3/8/8/3q4/8/8/8/3QK3 w - - 0 1',
        moves: const [],
        strength: weak,
        seed: seed,
      ))!;
      expect(reply.move, 'd1d5');
    }
  });

  test('respects the time budget', () {
    final watch = Stopwatch()..start();
    final p = Position('r3k2r/p1ppqpb1/bn2pnp1/3PN3/1p2P3/2N2Q1p/PPPBBPPP/R3K2R w KQkq - 0 1');
    final r = Searcher(p).search(timeMs: 400);
    expect(watch.elapsedMilliseconds, lessThan(1200));
    expect(r.depth, greaterThanOrEqualTo(3));
  });
}
