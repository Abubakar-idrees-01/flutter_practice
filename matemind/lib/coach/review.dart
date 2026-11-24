import 'dart:math';

import 'package:chess/chess.dart' as ch;

import '../game/chess_game.dart';
import 'coach.dart';

/// The coach's verdict on every move of a game, with accuracy per side.
class GameReview {
  GameReview({required this.notes, required this.firstMover});

  /// notes[i] is about move i.
  final List<CoachNote> notes;

  /// Who made move 0 (White unless the game began from a set-up position).
  final Side firstMover;

  Side moverOf(int ply) => ply.isEven ? firstMover : firstMover.opponent;

  /// 0–100, like Lichess: every move scores by how much winning chance it
  /// kept, then the side's moves are averaged.
  double accuracy(Side side) {
    final scores = [
      for (var i = 0; i < notes.length; i++)
        if (moverOf(i) == side) moveAccuracy(notes[i]),
    ];
    if (scores.isEmpty) return 100;
    return scores.reduce((a, b) => a + b) / scores.length;
  }

  Map<MoveQuality, int> counts(Side side) {
    final out = {for (final q in MoveQuality.values) q: 0};
    for (var i = 0; i < notes.length; i++) {
      if (moverOf(i) == side) out[notes[i].quality] = out[notes[i].quality]! + 1;
    }
    return out;
  }

  /// The score after each move from White's side, in pawns, kept between
  /// −10 and +10 for the graph (mates show as ±10).
  List<double> whiteScores() => [
        for (var i = 0; i < notes.length; i++)
          _clampPawns(moverOf(i) == Side.white ? notes[i].scoreAfter : -notes[i].scoreAfter),
      ];

  static double _clampPawns(int cp) => (cp / 100).clamp(-10, 10).toDouble();
}

/// Accuracy of a single move, 0–100.
double moveAccuracy(CoachNote note) {
  final lostPercent = note.winDrop * 50; // winning chance lost, in %
  return (103.1668 * exp(-0.04354 * lostPercent) - 3.1669).clamp(0, 100).toDouble();
}

/// Who moves first from [fen].
Side firstMoverOf(String fen) => ch.Chess.fromFEN(fen).turn == ch.Color.WHITE ? Side.white : Side.black;

/// Judges every move, one at a time in the background. [onProgress] gets
/// the number of moves done so far. Stops early (returning null) if
/// [cancelled] becomes true.
Future<GameReview?> reviewGame({
  required String startFen,
  required List<String> moves,
  void Function(int done)? onProgress,
  bool Function()? cancelled,
  int timeMs = 250,
}) async {
  final notes = <CoachNote>[];
  for (var i = 0; i < moves.length; i++) {
    if (cancelled?.call() ?? false) return null;
    notes.add(await coachMoveInBackground(CoachRequest(
      startFen: startFen,
      movesBefore: moves.sublist(0, i),
      played: moves[i],
      timeMs: timeMs,
    )));
    onProgress?.call(i + 1);
  }
  return GameReview(notes: notes, firstMover: firstMoverOf(startFen));
}
