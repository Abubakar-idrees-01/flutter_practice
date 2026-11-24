// ignore_for_file: avoid_print
// Prints the first moves each bot plays in a few games against itself:
//   flutter test tool/bot_openings_test.dart
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/engine/engine.dart';
import 'package:matemind/engine/position.dart';
import 'package:matemind/game/bots.dart';

void main() {
  test('openings', () {
    for (final bot in bots.take(4)) {
      for (var game = 0; game < 3; game++) {
        final moves = <String>[];
        for (var ply = 0; ply < 10; ply++) {
          final reply = think(EngineRequest(
            startFen: Position.startFen,
            moves: moves,
            strength: bot.strength,
            seed: game * 100 + ply,
          ));
          moves.add(reply!.move);
        }
        print('${bot.name}: ${moves.join(' ')}');
      }
    }
  });
}
