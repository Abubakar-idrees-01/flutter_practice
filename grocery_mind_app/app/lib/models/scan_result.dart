/// One guess of the model: a class and how sure the model is (0..1).
class Guess {
  const Guess(this.label, this.confidence);
  final String label;
  final double confidence;

  /// Shown to people. Never "100%": a model is never certain.
  int get percent => (confidence * 100).round().clamp(0, 99);
}

/// How the app should present a scan.
enum Verdict {
  /// Top guess is above the confidence threshold: show it as the answer.
  confident,

  /// Below the threshold: say "Not sure" and show the top guesses as options.
  unsure,
}

/// The result of classifying one photo.
class ScanResult {
  ScanResult({required this.guesses, required this.threshold, required this.millis})
      : assert(guesses.isNotEmpty);

  /// Best first.
  final List<Guess> guesses;
  final double threshold;

  /// Time spent on preprocessing + model, for the "how fast" line.
  final int millis;

  Guess get top => guesses.first;
  Verdict get verdict => top.confidence >= threshold ? Verdict.confident : Verdict.unsure;

  /// Turns the model's probability list into the top [k] guesses.
  static ScanResult fromProbabilities(
    List<double> probs,
    List<String> labels, {
    required double threshold,
    int k = 3,
    int millis = 0,
  }) {
    if (probs.length != labels.length) {
      throw ArgumentError('model gave ${probs.length} scores for ${labels.length} labels');
    }
    final order = List<int>.generate(probs.length, (i) => i)
      ..sort((a, b) => probs[b].compareTo(probs[a]));
    return ScanResult(
      guesses: [for (final i in order.take(k)) Guess(labels[i], probs[i])],
      threshold: threshold,
      millis: millis,
    );
  }
}
