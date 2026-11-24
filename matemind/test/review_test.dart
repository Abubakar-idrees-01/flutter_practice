import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/coach/coach.dart';
import 'package:matemind/coach/review.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/game/game_history.dart';
import 'package:matemind/screens/review_screen.dart';
import 'package:matemind/settings/settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _start = 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1';
const _foolsMate = ['f2f3', 'e7e5', 'g2g4', 'd8h4'];

GameRecord _record() => GameRecord(
      id: '1',
      playedAt: DateTime(2026, 11, 24),
      startFen: _start,
      moves: _foolsMate,
      white: 'You',
      black: 'Atlas',
      winner: Side.black,
      reason: EndReason.checkmate,
      you: Side.white,
    );

void main() {
  test('games are saved, newest first, and an undo-replay replaces the same game', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final history = GameHistory(prefs: prefs);
    history.add(_record());
    history.add(_record()); // same id again
    expect(history.games, hasLength(1));

    final again = GameHistory(prefs: prefs);
    expect(again.games.single.moves, _foolsMate);
    expect(again.games.single.resultForYou, 'Lost');
    expect(again.games.single.score, '0-1');
  });

  test("review: the mated side's g4 is a blunder and Black's mate is best", () async {
    final notes = [
      for (var i = 0; i < _foolsMate.length; i++)
        coachMove(CoachRequest(
          startFen: _start,
          movesBefore: _foolsMate.sublist(0, i),
          played: _foolsMate[i],
          timeMs: 60000,
          maxDepth: 4,
        )),
    ];
    final review = GameReview(notes: notes, firstMover: Side.white);
    expect(notes[2].quality, MoveQuality.blunder);
    expect(notes[3].quality, MoveQuality.best);
    expect(review.accuracy(Side.black), greaterThan(review.accuracy(Side.white)));
    expect(review.counts(Side.white)[MoveQuality.blunder], 1);
    expect(review.whiteScores().last, -10);
  });

  testWidgets('the review screen analyses the game and shows accuracy', (tester) async {
    tester.view.physicalSize = const Size(412, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SettingsScope(
      settings: AppSettings(),
      child: MaterialApp(home: ReviewScreen(record: _record())),
    ));
    expect(find.textContaining('Coach is reviewing'), findsOneWidget);
    for (var i = 0; i < 60 && find.text('accuracy').evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pumpAndSettle();
    expect(find.text('accuracy'), findsNWidgets(2));
    // It opens on the first big mistake: White's g4.
    expect(find.textContaining('Blunder'), findsWidgets);
  });
}
