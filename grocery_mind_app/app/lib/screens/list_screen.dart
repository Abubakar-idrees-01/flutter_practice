import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme.dart';

/// Simple shopping list. Scans can add to it; you can type items too.
class ListScreen extends StatefulWidget {
  const ListScreen({super.key});

  @override
  State<ListScreen> createState() => _ListScreenState();
}

class _ListScreenState extends State<ListScreen> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _add() {
    final store = AppScope.of(context).store;
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    if (!store.addToList(text)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$text is already on your list.')));
    }
    _ctrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context).store;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final items = store.shoppingList;
        final open = items.where((i) => !i.done).toList();
        final done = items.where((i) => i.done).toList();
        return Scaffold(
          appBar: AppBar(
            title: const Text('Shopping list'),
            actions: [
              if (done.isNotEmpty)
                TextButton(onPressed: store.clearDone, child: const Text('Clear ticked')),
            ],
          ),
          body: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _ctrl,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Add an item…',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                    onSubmitted: (_) => _add(),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  style: IconButton.styleFrom(minimumSize: const Size(52, 52)),
                ),
              ]),
            ),
            Expanded(
              child: items.isEmpty
                  ? const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32),
                        child: Text('Your list is empty.\nScan something and tap "Add to shopping list".',
                            textAlign: TextAlign.center, style: TextStyle(color: AppColors.inkSoft)),
                      ),
                    )
                  : ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
                      for (final it in [...open, ...done])
                        Dismissible(
                          key: ObjectKey(it),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            color: AppColors.red.withValues(alpha: 0.1),
                            child: const Icon(Icons.delete_outline, color: AppColors.red),
                          ),
                          onDismissed: (_) => store.remove(it),
                          child: CheckboxListTile(
                            value: it.done,
                            onChanged: (_) => store.toggle(it),
                            controlAffinity: ListTileControlAffinity.leading,
                            title: Text(
                              it.name,
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                decoration: it.done ? TextDecoration.lineThrough : null,
                                color: it.done ? AppColors.inkSoft : AppColors.ink,
                              ),
                            ),
                          ),
                        ),
                    ]),
            ),
          ]),
        );
      },
    );
  }
}
