import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/class_info.dart';
import '../models/scan_result.dart';
import '../services/classifier.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Shows what the model thinks a photo is.
class ResultScreen extends StatefulWidget {
  const ResultScreen({super.key, required this.photo, required this.scan, required this.entry});

  final Uint8List photo;
  final Scan scan;

  /// The history entry this scan was saved as (for corrections).
  final HistoryEntry entry;

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  /// What the user (or the model) says the item is.
  late String? _chosen =
      widget.scan.result.verdict == Verdict.confident ? widget.scan.result.top.label : null;

  ScanResult get _r => widget.scan.result;

  Future<void> _correct(Map<String, ClassInfo> info) async {
    final pick = await pickItem(context, info);
    if (pick == null || !mounted) return;
    AppScope.of(context).store.correct(widget.entry, pick);
    setState(() => _chosen = pick);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(pick == _r.top.label ? 'Thanks — kept as $pick.' : 'Thanks! Saved as $pick.'),
    ));
  }

  void _choose(String label) {
    AppScope.of(context).store.correct(widget.entry, label);
    setState(() => _chosen = label);
  }

  void _addToList(String name) {
    final added = AppScope.of(context).store.addToList(name);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(added ? '$name added to your list.' : '$name is already on your list.'),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return FutureBuilder<Classifier>(
      future: scope.classifier,
      builder: (context, snap) {
        final info = snap.data?.info ?? const <String, ClassInfo>{};
        final chosenInfo = _chosen == null ? null : info[_chosen];
        return Scaffold(
          appBar: AppBar(title: const Text('Result')),
          body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            _Photo(widget.photo),
            const SizedBox(height: 16),
            if (_chosen == null)
              _UnsureCard(result: _r, info: info, onPick: _choose, onOther: () => _correct(info))
            else
              _AnswerCard(
                label: _chosen!,
                info: chosenInfo,
                result: _r,
                corrected: _chosen != _r.top.label,
              ),
            if (chosenInfo != null) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _addToList(chosenInfo.name),
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Add to shopping list'),
              ),
              const SizedBox(height: 14),
              InfoCard(chosenInfo),
            ],
            const SizedBox(height: 14),
            _OtherGuesses(result: _r, info: info),
            const SizedBox(height: 8),
            if (_chosen != null)
              TextButton.icon(
                onPressed: () => _correct(info),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Wrong? Pick the right item'),
              ),
            Text(
              'Checked on your phone in ${_r.millis} ms. Nothing was uploaded.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(color: AppColors.inkSoft),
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
        child: Stack(fit: StackFit.expand, children: [
          Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true),
          // Same centre square the model looked at.
          IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 2),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _AnswerCard extends StatelessWidget {
  const _AnswerCard({required this.label, required this.info, required this.result, required this.corrected});
  final String label;
  final ClassInfo? info;
  final ScanResult result;
  final bool corrected;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final conf = result.guesses.where((g) => g.label == label).firstOrNull;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (info != null) CategoryChip(info!.category),
            const Spacer(),
            if (corrected)
              const Text('Your answer', style: TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
          ]),
          const SizedBox(height: 10),
          Text(label, key: const Key('answer'), style: t.headlineMedium),
          if (info != null)
            Text(info!.urdu, style: t.titleMedium?.copyWith(color: AppColors.inkSoft, fontWeight: FontWeight.w500)),
          if (!corrected && conf != null) ...[
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: ConfidenceBar(value: conf.confidence, sure: true)),
              const SizedBox(width: 12),
              Text('${conf.percent}% sure', style: const TextStyle(fontWeight: FontWeight.w700)),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _UnsureCard extends StatelessWidget {
  const _UnsureCard({required this.result, required this.info, required this.onPick, required this.onOther});
  final ScanResult result;
  final Map<String, ClassInfo> info;
  final ValueChanged<String> onPick;
  final VoidCallback onOther;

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
        const Text('It could be one of these. Tap the right one — or try a closer photo in better light.'),
        const SizedBox(height: 12),
        for (final g in result.guesses)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => onPick(g.label),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(children: [
                    CategoryAvatar(info[g.label]?.category ?? '', size: 34),
                    const SizedBox(width: 12),
                    Expanded(child: Text(g.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                    Text('${g.percent}%', style: const TextStyle(color: AppColors.inkSoft)),
                    const Icon(Icons.chevron_right, color: AppColors.inkSoft),
                  ]),
                ),
              ),
            ),
          ),
        TextButton(onPressed: onOther, child: const Text('Something else…')),
      ]),
    );
  }
}

class _OtherGuesses extends StatelessWidget {
  const _OtherGuesses({required this.result, required this.info});
  final ScanResult result;
  final Map<String, ClassInfo> info;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Top 3 guesses', style: t.titleMedium),
          const SizedBox(height: 12),
          for (final (i, g) in result.guesses.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                SizedBox(width: 110, child: Text(g.label, overflow: TextOverflow.ellipsis)),
                Expanded(
                  child: ConfidenceBar(
                      value: g.confidence, sure: i == 0 && g.confidence >= result.threshold, height: 8),
                ),
                const SizedBox(width: 10),
                SizedBox(width: 40, child: Text('${g.percent}%', textAlign: TextAlign.right)),
              ]),
            ),
          Text(
            'The app answers only when it is at least ${(result.threshold * 100).round()}% sure.',
            style: t.bodySmall?.copyWith(color: AppColors.inkSoft),
          ),
        ]),
      ),
    );
  }
}
