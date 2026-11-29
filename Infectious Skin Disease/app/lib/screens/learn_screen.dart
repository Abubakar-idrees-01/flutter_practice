import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/condition_info.dart';
import '../services/classifier.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Learn tab: plain-language facts about the three diseases.
class LearnScreen extends StatelessWidget {
  const LearnScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Learn')),
      body: FutureBuilder<Classifier>(
        future: AppScope.of(context).classifier,
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final rashes = snap.data!.info.values.where((i) => i.isRash).toList();
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
              child: Text('Three infections that cause a rash. All three spread from person to person.',
                  style: t.bodyMedium?.copyWith(color: AppColors.inkSoft)),
            ),
            for (final i in rashes) ...[
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  leading: ClassAvatar(i.name),
                  title: Text(i.display, style: t.titleMedium),
                  subtitle: Text(i.local),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: (_) => ConditionScreen(info: i))),
                ),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            const NotADiagnosis(),
          ]);
        },
      ),
    );
  }
}

class ConditionScreen extends StatelessWidget {
  const ConditionScreen({super.key, required this.info});
  final ConditionInfo info;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: Text(info.display)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Row(children: [
          ClassAvatar(info.name, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(info.display, style: t.headlineSmall),
              Text(info.local, style: t.titleSmall?.copyWith(color: AppColors.inkSoft)),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        ConditionDetails(info),
        const SizedBox(height: 16),
        Text('General information only, based on public health guidance (WHO, CDC, NHS). '
            'Your doctor knows best.', style: t.bodySmall?.copyWith(color: AppColors.inkSoft)),
      ]),
    );
  }
}
