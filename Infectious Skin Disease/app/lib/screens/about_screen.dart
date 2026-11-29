import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../services/classifier.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// How SkinSight works, how good it is, and its limits.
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
          final m = c?.meta;
          return ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 28), children: [
            _Section('From photo to answer', [
              'The app keeps the centre square of your photo and shrinks it to 224 × 224 pixels.',
              'A small neural network (MobileNetV3) looks at it on your phone and gives four scores '
                  'that add up to 100%.',
              'If the top score is high enough the app names it; otherwise it says "Not sure".',
            ]),
            const SizedBox(height: 14),
            if (m != null)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('How good is it?', style: t.titleMedium),
                    const SizedBox(height: 8),
                    Text(
                      'On ${m.testPictures} test pictures it had never seen (5-fold cross-validation, '
                      'duplicates kept apart), it was right ${(m.cvAccuracy * 100).toStringAsFixed(1)}% of the time.',
                      style: const TextStyle(height: 1.35),
                    ),
                    const SizedBox(height: 12),
                    for (final l in c!.labels)
                      if (m.recall[l] != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(children: [
                            ClassAvatar(l, size: 26),
                            const SizedBox(width: 10),
                            Expanded(child: Text(c.info[l]?.display ?? l)),
                            Text('finds ${(m.recall[l]! * 100).round()}%',
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                          ]),
                        ),
                    const SizedBox(height: 6),
                    Text('Those test pictures come from the same web sources as the training pictures. '
                        'On real phone photos it will do worse.',
                        style: t.bodySmall?.copyWith(color: AppColors.inkSoft)),
                  ]),
                ),
              ),
            const SizedBox(height: 14),
            _Section('What it cannot do', [
              'It knows only chickenpox, measles, mpox and healthy skin. Any other rash is still '
                  'put into one of these four.',
              'It learned from about 700 different web pictures; few show dark skin tones or phone photos.',
              'Healthy-skin pictures were mostly stock photos, so "No rash" really means '
                  '"looks like a stock photo of skin".',
              'It cannot see fever, how the rash started, or where else on the body it is, '
                  'which doctors use to tell these apart.',
            ]),
            const SizedBox(height: 14),
            _Section('Your privacy', [
              'Photos are checked on the phone. Nothing is uploaded, there is no account.',
              'History stays on this phone and can be deleted at any time.',
            ]),
            const SizedBox(height: 14),
            const NotADiagnosis(),
            const SizedBox(height: 14),
            if (m != null)
              Text('Model ${m.version}', textAlign: TextAlign.center,
                  style: t.bodySmall?.copyWith(color: AppColors.inkSoft)),
          ]);
        },
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, this.items);
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          Bullets(items),
        ]),
      ),
    );
  }
}
