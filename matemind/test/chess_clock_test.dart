import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/game/chess_clock.dart';
import 'package:matemind/game/chess_game.dart';

void main() {
  late Duration now;
  Duration fakeNow() => now;

  setUp(() => now = Duration.zero);

  test('only the running side loses time', () {
    final clock = ChessClock(const TimeControl(3), now: fakeNow);
    clock.start(Side.black);
    now = const Duration(seconds: 10);
    expect(clock.timeLeft(Side.black), const Duration(minutes: 2, seconds: 50));
    expect(clock.timeLeft(Side.white), const Duration(minutes: 3));
    clock.dispose();
  });

  test('switching adds the increment to the side that moved', () {
    final clock = ChessClock(const TimeControl(3, 2), now: fakeNow);
    clock.start(Side.black);
    now = const Duration(seconds: 5);
    clock.switchTo(Side.white);
    expect(clock.timeLeft(Side.black), const Duration(minutes: 2, seconds: 57));
    expect(clock.running, Side.white);
    clock.dispose();
  });

  test('stop freezes both clocks', () {
    final clock = ChessClock(const TimeControl(1), now: fakeNow);
    clock.start(Side.white);
    now = const Duration(seconds: 20);
    clock.stop();
    now = const Duration(seconds: 50);
    expect(clock.timeLeft(Side.white), const Duration(seconds: 40));
    clock.dispose();
  });

  test('running out calls onFlag once, and warns about low time first', () {
    final flagged = <Side>[];
    final warned = <Side>[];
    final clock = ChessClock(const TimeControl(1),
        now: fakeNow, onFlag: flagged.add, onLowTime: warned.add);
    clock.start(Side.white);
    now = const Duration(seconds: 55); // 5 s left, under the 6 s warning
    clock.tick();
    expect(warned, [Side.white]);
    now = const Duration(seconds: 61);
    clock.tick();
    clock.tick();
    expect(flagged, [Side.white]);
    expect(clock.isFlagged, isTrue);
    expect(clock.timeLeft(Side.white), Duration.zero);
    clock.dispose();
  });

  test('clock text', () {
    expect(formatClock(const Duration(minutes: 4, seconds: 59)), '4:59');
    expect(formatClock(const Duration(seconds: 10)), '0:10');
    expect(formatClock(const Duration(seconds: 8, milliseconds: 340)), '0:08.3');
    expect(const TimeControl(3, 2).label, '3 | 2');
    expect(const TimeControl(10).speed, 'Rapid');
    expect(const TimeControl(1).speed, 'Bullet');
    expect(TimeControl.fromId('15+10'), const TimeControl(15, 10));
  });

  group('flag fall in the game', () {
    test('the opponent wins on time', () {
      final game = ChessGame()..move('e2', 'e4');
      game.flag(Side.black);
      expect(game.outcome?.reason, EndReason.timeout);
      expect(game.outcome?.winner, Side.white);
      expect(game.canUndo, isFalse);
    });

    test('a lone king cannot win on time', () {
      final game = ChessGame(fen: '4k3/8/8/8/8/8/4Q3/4K3 b - - 0 1');
      game.flag(Side.white);
      expect(game.outcome?.reason, EndReason.timeoutNoMaterial);
      expect(game.outcome?.isDraw, isTrue);
    });
  });
}
