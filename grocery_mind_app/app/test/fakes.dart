import 'dart:io';
import 'dart:typed_data';

import 'package:grocery_mind/models/class_info.dart';
import 'package:grocery_mind/models/scan_result.dart';
import 'package:grocery_mind/services/classifier.dart';

/// Real labels and info cards from the app's assets, no model needed.
List<String> realLabels() => File('assets/model/labels.txt')
    .readAsLinesSync()
    .where((l) => l.trim().isNotEmpty)
    .toList();

Map<String, ClassInfo> realInfo() =>
    ClassInfo.parseAll(File('assets/model/class_info.json').readAsStringSync());

/// Classifier that returns whatever probabilities the test sets.
class FakeClassifier implements Classifier {
  FakeClassifier({this.threshold = 0.5});

  final double threshold;
  Map<String, double> next = {'Apple': 0.9, 'Pear': 0.06, 'Peach': 0.02};
  int calls = 0;

  @override
  final List<String> labels = realLabels();
  @override
  final Map<String, ClassInfo> info = realInfo();

  @override
  ModelMeta get meta =>
      ModelMeta(version: 'test', threshold: threshold, testAccuracy: 0.9, testTop3: 0.97);

  ScanResult result() => ScanResult.fromProbabilities(
        [for (final l in labels) next[l] ?? 0.0],
        labels,
        threshold: threshold,
        millis: 42,
      );

  @override
  Future<Scan> classify(Uint8List photoBytes) async {
    calls++;
    return Scan(result(), Uint8List(0));
  }
}
