import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/condition_info.dart';
import '../services/classifier.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Past checks, newest first. Kept only on this phone.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _confirmClear(BuildContext context, AppStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete all history?'),
        content: const Text('The photos and results are removed from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) store.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final store = scope.store;
    return FutureBuilder<Classifier>(
      future: scope.classifier,
      builder: (context, snap) {
        final info = snap.data?.info ?? const <String, ConditionInfo>{};
        return ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final items = store.history;
            return Scaffold(
              appBar: AppBar(title: const Text('History'), actions: [
                if (items.isNotEmpty)
                  IconButton(
                    tooltip: 'Delete all',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _confirmClear(context, store),
                  ),
              ]),
              body: items.isEmpty
                  ? const _Empty()
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) => _Row(entry: items[i], info: info, store: store),
                    ),
            );
          },
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.info, required this.store});
  final HistoryEntry entry;
  final Map<String, ConditionInfo> info;
  final AppStore store;

  String _name(String label) =>
      label == 'Other' ? 'Something else' : (info[label]?.isRash ?? true) ? info[label]?.display ?? label : 'No rash';

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final d = entry.time;
    final when = '${d.day}/${d.month}/${d.year} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () async {
          final pick = await pickCondition(context, info, title: 'What did the doctor say?');
          if (pick != null) store.setDoctorSaid(entry, pick);
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: entry.thumbnail == null
                  ? ClassAvatar(entry.label, size: 56)
                  : Image.memory(entry.thumbnail!, width: 56, height: 56, fit: BoxFit.cover),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(entry.unsure ? 'Not sure (closest: ${_name(entry.label)})' : _name(entry.label),
                    style: t.titleMedium),
                Text('${(entry.probability * 100).round().clamp(0, 99)}% · $when',
                    style: t.bodySmall?.copyWith(color: AppColors.inkSoft)),
                if (entry.doctorSaid != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('Doctor: ${_name(entry.doctorSaid!)}',
                        style: const TextStyle(color: AppColors.teal, fontWeight: FontWeight.w700)),
                  ),
              ]),
            ),
            IconButton(
              tooltip: 'Delete',
              icon: const Icon(Icons.close, size: 20, color: AppColors.inkSoft),
              onPressed: () => store.remove(entry),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.history, size: 48, color: AppColors.inkSoft),
          SizedBox(height: 12),
          Text('No checks yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          SizedBox(height: 6),
          Text('Your checks show up here. They never leave this phone.', textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}
