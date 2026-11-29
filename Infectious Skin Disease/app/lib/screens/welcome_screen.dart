import 'package:flutter/material.dart';

import '../app_scope.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// First launch: what SkinSight is, and what it is not. The user has to
/// tick "I understand" before using the app.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  bool _understood = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(24, 32, 24, 24), children: [
          Container(
            width: 72,
            height: 72,
            decoration: BoxDecoration(color: AppColors.teal, borderRadius: BorderRadius.circular(22)),
            child: const Icon(Icons.center_focus_strong_outlined, color: Colors.white, size: 40),
          ),
          const SizedBox(height: 20),
          Text('Welcome to SkinSight', style: t.headlineMedium),
          const SizedBox(height: 10),
          Text(
            'Take a photo of a skin rash. SkinSight says whether it looks more like '
            'chickenpox, measles, mpox or healthy skin. It works offline and nothing leaves your phone.',
            style: t.bodyLarge?.copyWith(height: 1.4),
          ),
          const SizedBox(height: 24),
          Text('Before you start', style: t.titleMedium),
          const SizedBox(height: 10),
          const Bullets([
            'SkinSight is a student project, not a medical device. It does not diagnose anything.',
            'It only knows 4 kinds of picture. Allergies, eczema, scabies, acne, shingles and many '
                'other conditions will still be shown as one of the 4.',
            'It learned from about 700 web pictures. Your photo, skin tone or light may be very '
                'different, and then it can be wrong.',
            'Always see a doctor about a rash, and get help at once if someone is very unwell.',
          ], icon: Icons.info_outline, iconSize: 18),
          const SizedBox(height: 16),
          CheckboxListTile(
            key: const Key('understand'),
            value: _understood,
            onChanged: (v) => setState(() => _understood = v ?? false),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('I understand that SkinSight cannot tell me what I have.'),
          ),
          const SizedBox(height: 12),
          FilledButton(
            key: const Key('start'),
            onPressed: _understood ? () => AppScope.of(context).store.acceptDisclaimer() : null,
            child: const Text('Start'),
          ),
        ]),
      ),
    );
  }
}
