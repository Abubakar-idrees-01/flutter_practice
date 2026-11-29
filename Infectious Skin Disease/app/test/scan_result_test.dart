import 'package:flutter_test/flutter_test.dart';
import 'package:skinsight/models/scan_result.dart';

void main() {
  const labels = ['Chickenpox', 'Measles', 'Monkeypox', 'Normal'];

  test('scores are sorted best first and all four are kept', () {
    final r = ScanResult.fromProbabilities([0.1, 0.2, 0.6, 0.1], labels, threshold: 0.5);
    expect(r.scores.map((s) => s.label).toList(), ['Monkeypox', 'Measles', 'Chickenpox', 'Normal']);
    expect(r.top.label, 'Monkeypox');
    expect(r.of('Measles'), 0.2);
  });

  test('verdict follows the threshold', () {
    expect(ScanResult.fromProbabilities([0.7, 0.1, 0.1, 0.1], labels, threshold: 0.7).verdict,
        Verdict.confident);
    expect(ScanResult.fromProbabilities([0.69, 0.11, 0.1, 0.1], labels, threshold: 0.7).verdict,
        Verdict.unsure);
  });

  test('never shows 100%', () {
    expect(const Score('Normal', 0.9999).percent, 99);
    expect(const Score('Normal', 0.004).percent, 0);
  });

  test('wrong number of scores is an error', () {
    expect(() => ScanResult.fromProbabilities([0.5, 0.5], labels, threshold: 0.5), throwsArgumentError);
  });
}
