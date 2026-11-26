import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/class_info.dart';
import '../widgets/common.dart';

/// Info page for one item (from history or the "all items" list).
class ItemScreen extends StatelessWidget {
  const ItemScreen({super.key, required this.info});
  final ClassInfo info;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final store = AppScope.of(context).store;
    return Scaffold(
      appBar: AppBar(title: Text(info.name)),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
        Row(children: [
          CategoryAvatar(info.category, size: 64),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(info.name, style: t.headlineSmall),
              Text(info.urdu, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w500)),
              const SizedBox(height: 6),
              CategoryChip(info.category),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        FilledButton.icon(
          onPressed: () {
            final added = store.addToList(info.name);
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(added ? '${info.name} added to your list.' : '${info.name} is already on your list.'),
            ));
          },
          icon: const Icon(Icons.add_shopping_cart),
          label: const Text('Add to shopping list'),
        ),
        const SizedBox(height: 14),
        InfoCard(info),
      ]),
    );
  }
}
