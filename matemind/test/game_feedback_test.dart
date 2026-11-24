import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:matemind/feedback/game_feedback.dart';
import 'package:matemind/game/chess_game.dart';
import 'package:matemind/settings/settings.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final buzzes = <String?>[];

  setUp(() {
    buzzes.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') buzzes.add(call.arguments as String?);
      return null;
    });
  });

  test('each kind of move gets its own vibration', () {
    final feedback = GameFeedback(AppSettings());
    final game = ChessGame(fen: '4k3/8/8/3p4/4P3/8/8/4K3 w - - 0 1');
    game.move('e1', 'e2');
    feedback.moved(game);
    game.move('d5', 'e4'); // capture
    feedback.moved(game);
    expect(buzzes, ['HapticFeedbackType.lightImpact', 'HapticFeedbackType.mediumImpact']);
  });

  test('vibration can be switched off', () {
    final feedback = GameFeedback(AppSettings()..haptics = false);
    final game = ChessGame()..move('e2', 'e4');
    feedback.moved(game);
    expect(buzzes, isEmpty);
  });

  test('checkmate gives the strong "game over" buzz', () {
    final feedback = GameFeedback(AppSettings());
    final game = ChessGame();
    for (final m in ['f2f3', 'e7e5', 'g2g4', 'd8h4']) {
      game.playUci(m);
    }
    expect(game.outcome?.reason, EndReason.checkmate);
    feedback.moved(game, me: Side.white);
    expect(buzzes, ['HapticFeedbackType.heavyImpact']);
  });
}
