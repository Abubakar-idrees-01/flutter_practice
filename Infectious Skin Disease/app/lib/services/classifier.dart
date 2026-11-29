import 'dart:async';
import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';

import '../models/condition_info.dart';
import '../models/scan_result.dart';
import 'preprocess.dart';

/// Facts about the bundled model, from `assets/model/model_meta.json`
/// (written by `ml/export_tflite.py`).
class ModelMeta {
  const ModelMeta({
    required this.version,
    required this.threshold,
    required this.cvAccuracy,
    required this.testPictures,
    required this.recall,
  });

  final String version;

  /// Below this top-class probability the app says "Not sure".
  final double threshold;

  /// Accuracy over all 5 cross-validation test folds.
  final double cvAccuracy;
  final int testPictures;

  /// Per class: share of that class's test pictures the model found.
  final Map<String, double> recall;

  factory ModelMeta.fromJson(Map<String, dynamic> j) => ModelMeta(
        version: j['version'] as String,
        threshold: (j['threshold'] as num).toDouble(),
        cvAccuracy: (j['cv_accuracy'] as num).toDouble(),
        testPictures: (j['cv_test_pictures'] as num).toInt(),
        recall: {
          for (final e in (j['recall'] as Map<String, dynamic>? ?? const {}).entries)
            e.key: (e.value as num).toDouble(),
        },
      );
}

/// A check: the result plus a small thumbnail for the history list.
class Scan {
  const Scan(this.result, this.thumbnail);
  final ScanResult result;
  final Uint8List thumbnail;
}

/// Anything that can turn photo bytes into a [Scan]. The app uses
/// [TfliteClassifier]; tests use a fake.
abstract class Classifier {
  List<String> get labels;
  Map<String, ConditionInfo> get info;
  ModelMeta get meta;
  Future<Scan> classify(Uint8List photoBytes);
}

class TfliteClassifier implements Classifier {
  TfliteClassifier._(this._interpreter, this.labels, this.info, this.meta);

  static const _dir = 'assets/model';

  final Interpreter _interpreter;
  @override
  final List<String> labels;
  @override
  final Map<String, ConditionInfo> info;
  @override
  final ModelMeta meta;
  Future<void> _queue = Future.value();

  static Future<TfliteClassifier> load() async {
    final options = InterpreterOptions()..threads = 4;
    final interpreter = await Interpreter.fromAsset('$_dir/skinsight.tflite', options: options);
    interpreter.allocateTensors();
    final labels = (await rootBundle.loadString('$_dir/labels.txt'))
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();
    final info = ConditionInfo.parseAll(await rootBundle.loadString('$_dir/condition_info.json'));
    final meta = ModelMeta.fromJson(
        jsonDecode(await rootBundle.loadString('$_dir/model_meta.json')) as Map<String, dynamic>);
    return TfliteClassifier._(interpreter, labels, info, meta);
  }

  @override
  Future<Scan> classify(Uint8List photoBytes) async {
    // One check at a time: the interpreter must not run twice at once.
    final done = Completer<void>();
    final previous = _queue;
    _queue = done.future;
    await previous;
    try {
      return await _run(photoBytes);
    } finally {
      done.complete();
    }
  }

  Future<Scan> _run(Uint8List photoBytes) async {
    final address = _interpreter.address;
    final threshold = meta.threshold;
    final labels = this.labels;
    // Decoding, resizing and the model all run off the UI thread.
    return Isolate.run(() {
      final watch = Stopwatch()..start();
      final decoded = img.decodeImage(photoBytes);
      if (decoded == null) throw const FormatException('Could not read this picture.');
      final input = preprocessImage(decoded);
      final thumb = img.encodeJpg(
          img.copyResize(centerSquare(img.bakeOrientation(decoded)), width: 96, height: 96),
          quality: 80);

      final interpreter = Interpreter.fromAddress(address, allocated: true);
      interpreter.getInputTensor(0).setTo(input.buffer.asUint8List());
      interpreter.invoke();
      final out = Uint8List(labels.length * 4);
      final bytes = interpreter.getOutputTensor(0).copyTo(out) as Uint8List;
      final probs = bytes.buffer.asFloat32List(bytes.offsetInBytes, labels.length);

      return Scan(
        ScanResult.fromProbabilities(probs.toList(), labels,
            threshold: threshold, millis: watch.elapsedMilliseconds),
        thumb,
      );
    });
  }
}
