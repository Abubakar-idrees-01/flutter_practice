import 'dart:io';
import 'dart:typed_data';

import 'package:skinsight/models/condition_info.dart';
import 'package:skinsight/models/scan_result.dart';
import 'package:skinsight/services/classifier.dart';

/// Real labels and info from the app's assets, no model needed.
List<String> realLabels() =>
    File('assets/model/labels.txt').readAsLinesSync().where((l) => l.trim().isNotEmpty).toList();

Map<String, ConditionInfo> realInfo() =>
    ConditionInfo.parseAll(File('assets/model/condition_info.json').readAsStringSync());

/// Classifier that returns whatever probabilities the test sets.
class FakeClassifier implements Classifier {
  FakeClassifier({this.threshold = 0.6});

  final double threshold;
  Map<String, double> next = {'Chickenpox': 0.86, 'Monkeypox': 0.10, 'Measles': 0.03, 'Normal': 0.01};
  int calls = 0;

  @override
  final List<String> labels = realLabels();
  @override
  final Map<String, ConditionInfo> info = realInfo();

  @override
  ModelMeta get meta => ModelMeta(
      version: 'test',
      threshold: threshold,
      cvAccuracy: 0.9,
      testPictures: 680,
      recall: const {'Chickenpox': 0.8, 'Measles': 0.85, 'Monkeypox': 0.9, 'Normal': 0.95});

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
