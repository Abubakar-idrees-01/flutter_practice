import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_mind/models/scan_result.dart';

void main() {
  const labels = ['Apple', 'Banana', 'Carrot', 'Milk'];

  test('top guesses are sorted best first and cut to k', () {
    final r = ScanResult.fromProbabilities([0.1, 0.6, 0.25, 0.05], labels, threshold: 0.5);
    expect(r.guesses.map((g) => g.label), ['Banana', 'Carrot', 'Apple']);
    expect(r.top.percent, 60);
  });

  test('verdict follows the threshold', () {
    expect(ScanResult.fromProbabilities([0.1, 0.6, 0.25, 0.05], labels, threshold: 0.5).verdict,
        Verdict.confident);
    expect(ScanResult.fromProbabilities([0.1, 0.4, 0.35, 0.15], labels, threshold: 0.5).verdict,
        Verdict.unsure);
    // Exactly at the threshold counts as sure.
    expect(ScanResult.fromProbabilities([0.5, 0.3, 0.1, 0.1], labels, threshold: 0.5).verdict,
        Verdict.confident);
  });

  test('wrong number of scores is an error, not a silent mix-up', () {
    expect(() => ScanResult.fromProbabilities([0.5, 0.5], labels, threshold: 0.5),
        throwsArgumentError);
  });
}
