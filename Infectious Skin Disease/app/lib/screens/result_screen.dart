import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/condition_info.dart';
import '../models/scan_result.dart';
import '../services/classifier.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// What the model thinks a photo looks like.
class ResultScreen extends StatelessWidget {
  const ResultScreen({super.key, required this.photo, required this.scan, required this.entry, this.sampleTruth});

  final Uint8List photo;
  final Scan scan;

  /// The history entry this check was saved as.
  final HistoryEntry entry;

  /// For bundled samples: the dataset's label, shown so testers can compare.
  final String? sampleTruth;

  ScanResult get _r => scan.result;

  Future<void> _doctor(BuildContext context, Map<String, ConditionInfo> info) async {
    final store = AppScope.of(context).store;
    final pick = await pickCondition(context, info, title: 'What did the doctor say?');
    if (pick == null || !context.mounted) return;
    store.setDoctorSaid(entry, pick);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Saved in your history.')));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return FutureBuilder<Classifier>(
      future: AppScope.of(context).classifier,
      builder: (context, snap) {
        final info = snap.data?.info ?? const <String, ConditionInfo>{};
        final top = info[_r.top.label];
        final confident = _r.verdict == Verdict.confident;
        return Scaffold(
          appBar: AppBar(title: const Text('Result')),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            _Photo(photo),
            const SizedBox(height: 16),
            if (confident) _AnswerCard(result: _r, info: top) else _UnsureCard(result: _r),
            if (sampleTruth != null) ...[
              const SizedBox(height: 10),
              _SampleTruth(truth: info[sampleTruth]?.display ?? sampleTruth!, right: sampleTruth == _r.top.label),
            ],
            const SizedBox(height: 14),
            const NotADiagnosis(),
            const SizedBox(height: 14),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('All four scores', style: t.titleMedium),
                  const SizedBox(height: 12),
                  ScoreBars(result: _r, info: info),
                  Text(
                    'The scores add up to 100% across these four only. '
                    'SkinSight gives an answer when the top score is at least '
                    '${(_r.threshold * 100).round()}%.',
                    style: t.bodySmall?.copyWith(color: AppColors.inkSoft),
                  ),
                ]),
              ),
            ),
            if (confident && top != null) ...[
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(top.isRash ? 'About ${top.display.toLowerCase()}' : 'What this means', style: t.titleMedium),
                    const SizedBox(height: 8),
                    ConditionDetails(top),
                  ]),
                ),
              ),
            ],
            if (!confident) ...[
              const SizedBox(height: 14),
              UrgentBox([
                'Someone has a rash with a high fever, is drowsy, confused or has trouble breathing',
                'The rash spreads fast, or does not fade when you press a glass on it',
              ]),
            ],
            const SizedBox(height: 8),
            TextButton.icon(
              key: const Key('doctor'),
              onPressed: () => _doctor(context, info),
              icon: const Icon(Icons.medical_information_outlined),
              label: const Text('Saw a doctor? Note what they said'),
            ),
            Text(
              'Checked on your phone in ${_r.millis} ms. Nothing was uploaded.',
              textAlign: TextAlign.center,
              style: t.bodySmall?.copyWith(color: AppColors.inkSoft),
            ),
          ]),
        );
      },
    );
  }
}

class _Photo extends StatelessWidget {
  const _Photo(this.bytes);
  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: AspectRatio(
        aspectRatio: 1,
        // Same centre square the model looked at.
        child: Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.result, required this.info});
  final ScanResult result;
  final ConditionInfo? info;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final label = result.top.label;
    final rash = info?.isRash ?? true;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClassAvatar(label, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(rash ? 'Looks most like' : 'Looks most like healthy skin',
                  style: t.bodyMedium?.copyWith(color: AppColors.inkSoft)),
              const SizedBox(height: 2),
              Text(info?.display ?? label, key: const Key('answer'), style: t.headlineSmall),
              if (info != null && info!.local.isNotEmpty)
                Text(info!.local, style: t.titleSmall?.copyWith(color: AppColors.inkSoft)),
              const SizedBox(height: 8),
              Text('${result.top.percent}% of the score',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _UnsureCard extends StatelessWidget {
  const _UnsureCard({required this.result});
  final ScanResult result;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.amberSoft,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.amber.withValues(alpha: 0.4)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.help_outline, color: AppColors.amber),
          const SizedBox(width: 8),
          Text('Not sure', key: const Key('unsure'), style: t.titleLarge),
        ]),
        const SizedBox(height: 6),
        const Text(
          'The photo does not clearly match any of the four. It may be another skin '
          'problem, or the photo may be too far, blurry or dark. Try a closer photo in daylight, '
          'and see a doctor if you are worried.',
          style: TextStyle(height: 1.35),
        ),
      ]),
    );
  }
}

class _SampleTruth extends StatelessWidget {
  const _SampleTruth({required this.truth, required this.right});
  final String truth;
  final bool right;

  @override
  Widget build(BuildContext context) {
    return Row(children: [
      Icon(right ? Icons.check_circle_outline : Icons.cancel_outlined,
          size: 18, color: right ? AppColors.teal : AppColors.red),
      const SizedBox(width: 8),
      Expanded(child: Text('Sample picture. The dataset calls it: $truth')),
    ]);
  }
}
