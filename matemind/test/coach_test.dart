import 'package:chess/chess.dart' as ch;
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/coach/coach.dart';

CoachNote judge(String fen, List<String> before, String played) => coachMove(
      CoachRequest(
        startFen: fen,
        movesBefore: before,
        played: played,
        timeMs: 60000,
        maxDepth: 5,
      ),
    );

void main() {
  const start = ch.Chess.DEFAULT_POSITION;
  const scholar = ['e2e4', 'e7e5', 'd1h5', 'b8c6', 'f1c4'];

  test('a normal opening move is not called a mistake', () {
    final note = judge(start, [], 'e2e4');
    expect(note.quality.isBad, isFalse);
  });

  test('opening theory is a book move, with the opening named', () {
    final note = judge(start, ['e2e4', 'c7c5', 'g1f3'], 'd7d6');
    expect(note.quality, MoveQuality.book);
    expect(note.message, contains('Sicilian'));
  });

  test('allowing mate in one is a blunder, and the coach names the mate', () {
    final note = judge(start, scholar, 'g8f6');
    expect(note.quality, MoveQuality.blunder);
    expect(note.message, contains('Qxf7#'));
    expect(note.message, contains('checkmate'));
  });

  test('missing mate in one is flagged', () {
    final note = judge(start, [...scholar, 'g8f6'], 'd2d3');
    expect(note.quality.isBad, isTrue);
    expect(note.bestSan, 'Qxf7#');
    expect(note.message, 'Qxf7# was checkmate!');
  });

  test('playing the mate is praised', () {
    final note = judge(start, [...scholar, 'g8f6'], 'h5f7');
    expect(note.quality, MoveQuality.best);
    expect(note.message, startsWith('Checkmate!'));
  });

  test('a missed knight fork is explained', () {
    const fen = '2q3k1/8/8/3N4/8/8/8/4K3 w - - 0 1';
    final note = judge(fen, [], 'e1e2');
    expect(note.quality, MoveQuality.blunder);
    expect(note.bestSan, 'Ne7+');
    expect(note.message, contains('fork'));
    expect(note.message, contains('king'));
    expect(note.message, contains('queen'));
  });

  test('hanging the queen is explained', () {
    final note = judge(start, ['e2e4', 'e7e5', 'g1f3', 'b8c6', 'f1c4'], 'd8g5');
    expect(note.quality, MoveQuality.blunder);
    expect(note.message, contains('Nxg5'));
    expect(note.message, contains('queen'));
  });

  test('score text', () {
    expect(scoreText(140), '+1.4');
    expect(scoreText(-35), '−0.3');
    expect(winChance(0), 0);
    expect(winChance(100000 - 3), 1);
  });
}
