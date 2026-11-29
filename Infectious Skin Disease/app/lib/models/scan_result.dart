/// One class and how likely the model thinks it is (0..1).
class Score {
  const Score(this.label, this.probability);
  final String label;
  final double probability;

  /// Shown to people. Never "100%": a model is never certain.
  int get percent => (probability * 100).round().clamp(0, 99);
}

/// How the app should present a check.
enum Verdict {
  /// Top class is above the confidence threshold.
  confident,

  /// Below the threshold: say "Not sure" and show all scores.
  unsure,
}

/// The result of checking one photo: all four scores, best first.
class ScanResult {
  ScanResult({required this.scores, required this.threshold, required this.millis})
      : assert(scores.isNotEmpty);

  final List<Score> scores;
  final double threshold;

  /// Time spent on preprocessing + model.
  final int millis;

  Score get top => scores.first;
  Verdict get verdict => top.probability >= threshold ? Verdict.confident : Verdict.unsure;

  double of(String label) => scores.firstWhere((s) => s.label == label).probability;

  static ScanResult fromProbabilities(
    List<double> probs,
    List<String> labels, {
    required double threshold,
    int millis = 0,
  }) {
    if (probs.length != labels.length) {
      throw ArgumentError('model gave ${probs.length} scores for ${labels.length} labels');
    }
    final order = List<int>.generate(probs.length, (i) => i)
      ..sort((a, b) => probs[b].compareTo(probs[a]));
    return ScanResult(
      scores: [for (final i in order) Score(labels[i], probs[i])],
      threshold: threshold,
      millis: millis,
    );
  }
}
