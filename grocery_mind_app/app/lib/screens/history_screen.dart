import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/class_info.dart';
import '../services/classifier.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'item_screen.dart';

/// Past scans, newest first, with their small photos.
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  Future<void> _confirmClear(BuildContext context, AppStore store) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text('All past scans are removed from this phone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Clear')),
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
        final info = snap.data?.info ?? const <String, ClassInfo>{};
        return ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final h = store.history;
            final corrected = h.where((e) => e.correctedTo != null).length;
            return Scaffold(
              appBar: AppBar(
                title: const Text('History'),
                actions: [
                  if (h.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear history',
                      icon: const Icon(Icons.delete_sweep_outlined),
                      onPressed: () => _confirmClear(context, store),
                    ),
                ],
              ),
              body: h.isEmpty
                  ? const _Empty()
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      itemCount: h.length + 1,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        if (i == 0) {
                          return Padding(
                            padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
                            child: Text(
                              '${h.length} scan${h.length == 1 ? '' : 's'}'
                              '${corrected > 0 ? ' · $corrected corrected by you' : ''}',
                              style: const TextStyle(color: AppColors.inkSoft),
                            ),
                          );
                        }
                        final e = h[i - 1];
                        return _Row(entry: e, info: info[e.finalLabel]);
                      },
                    ),
            );
          },
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.entry, required this.info});
  final HistoryEntry entry;
  final ClassInfo? info;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: info == null
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ItemScreen(info: info!))),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: entry.thumbnail == null
                  ? CategoryAvatar(info?.category ?? '', size: 56)
                  : Image.memory(entry.thumbnail!, width: 56, height: 56, fit: BoxFit.cover),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(entry.finalLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 2),
                Text(
                  entry.correctedTo != null
                      ? 'You corrected it · model said ${entry.label}'
                      : '${(entry.confidence * 100).round().clamp(0, 99)}% sure',
                  style: TextStyle(
                      color: entry.correctedTo != null ? AppColors.amber : AppColors.inkSoft, fontSize: 13),
                ),
              ]),
            ),
            Text(_when(entry.time), style: const TextStyle(color: AppColors.inkSoft, fontSize: 12)),
            const SizedBox(width: 4),
          ]),
        ),
      ),
    );
  }

  static String _when(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'now';
    if (d.inHours < 1) return '${d.inMinutes} min';
    if (d.inDays < 1) return '${d.inHours} h';
    if (d.inDays < 7) return '${d.inDays} d';
    return '${t.day}/${t.month}';
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.history, size: 56, color: AppColors.line),
          const SizedBox(height: 12),
          Text('No scans yet', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 6),
          const Text('Your scans show up here.', textAlign: TextAlign.center),
        ]),
      ),
    );
  }
}
