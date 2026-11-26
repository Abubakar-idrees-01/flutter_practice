import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../models/class_info.dart';
import '../services/classifier.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'item_screen.dart';

/// How it works, model numbers, privacy, all items, credits.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('How it works')),
      body: FutureBuilder<Classifier>(
        future: AppScope.of(context).classifier,
        builder: (context, snap) {
          final c = snap.data;
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 32), children: [
            const _Step(1, 'You take a photo', 'Or pick one from your gallery.'),
            const _Step(2, 'The app looks at the centre square',
                'It shrinks it to 224 × 224 pixels — the size the model learned with.'),
            const _Step(3, 'A small neural network looks at it',
                'MobileNetV3, trained on about 7,000 shop photos of 65 kinds of groceries. '
                    'It runs on your phone — no internet, nothing uploaded.'),
            const _Step(4, 'It scores all 65 items',
                'The three best scores are shown. If the best one is too low, the app says "Not sure" '
                    'instead of guessing.'),
            const _Step(5, 'You can correct it',
                'Tap "Wrong?" to fix a mistake. Corrections are kept in your history.'),
            const SizedBox(height: 8),
            if (c != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('How good is it?', style: t.titleMedium),
                    const SizedBox(height: 12),
                    Row(children: [
                      _Stat('${(c.meta.testAccuracy * 100).toStringAsFixed(1)}%', 'right on the\nfirst guess'),
                      _Stat('${(c.meta.testTop3 * 100).toStringAsFixed(1)}%', 'right answer\nin the top 3'),
                      _Stat('${(c.meta.threshold * 100).round()}%', '"Not sure"\nbelow this'),
                    ]),
                    const SizedBox(height: 12),
                    Text(
                      'Measured on test photos the model never saw. Photos from your own kitchen '
                      'or of brands it has not seen will score lower.',
                      style: t.bodySmall?.copyWith(color: AppColors.inkSoft),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 20),
            Text('What it knows (${c?.labels.length ?? 65} items)', style: t.titleLarge),
            const SizedBox(height: 8),
            if (c != null)
              for (final cat in ['Fruit', 'Vegetables', 'Dairy & Drinks', 'Pantry'])
                _CategoryBlock(cat, [for (final l in c.labels) if (c.info[l]?.category == cat) c.info[l]!]),
            const SizedBox(height: 20),
            Text('Credits', style: t.titleLarge),
            const SizedBox(height: 8),
            const Text(
              'Photos for training: Grocery Store Dataset — M. Klasson, C. Zhang, H. Kjellström '
              '(WACV 2019, MIT licence, © 2019 Marcus Klasson) and Freiburg Groceries Dataset — '
              'P. Jund, N. Abdo, A. Eitel, W. Burgard (2016). Nutrition values are typical values '
              'from USDA FoodData Central, rounded.',
            ),
            const SizedBox(height: 12),
            Text('Model ${c?.meta.version ?? ''}', style: t.bodySmall?.copyWith(color: AppColors.inkSoft)),
          ]);
        },
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.title, this.text);
  final int n;
  final String title, text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CircleAvatar(
          radius: 15,
          backgroundColor: AppColors.green,
          child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 2),
            Text(text, style: const TextStyle(color: AppColors.inkSoft, height: 1.3)),
          ]),
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.value, this.label);
  final String value, label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.green)),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkSoft)),
      ]),
    );
  }
}

class _CategoryBlock extends StatelessWidget {
  const _CategoryBlock(this.category, this.items);
  final String category;
  final List<ClassInfo> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        CategoryChip(category),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (final i in items)
            ActionChip(
              label: Text(i.name),
              backgroundColor: Colors.white,
              side: const BorderSide(color: AppColors.line),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => ItemScreen(info: i))),
            ),
        ]),
      ]),
    );
  }
}
