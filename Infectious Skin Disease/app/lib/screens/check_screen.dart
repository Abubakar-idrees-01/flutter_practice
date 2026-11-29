import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app_scope.dart';
import '../models/scan_result.dart';
import '../services/classifier.dart';
import '../theme.dart';
import 'about_screen.dart';
import 'result_screen.dart';

/// Home tab: take a photo, pick one, or try a bundled sample.
class CheckScreen extends StatefulWidget {
  const CheckScreen({super.key});

  @override
  State<CheckScreen> createState() => _CheckScreenState();
}

class _CheckScreenState extends State<CheckScreen> {
  bool _working = false;

  Future<void> _check(Uint8List bytes, {String? truth}) async {
    final scope = AppScope.of(context);
    setState(() => _working = true);
    try {
      final classifier = await scope.classifier;
      final scan = await classifier.classify(bytes);
      final r = scan.result;
      final entry = scope.store.addCheck(r.top.label, r.top.probability,
          unsure: r.verdict == Verdict.unsure, thumbnail: scan.thumbnail);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResultScreen(photo: bytes, scan: scan, entry: entry, sampleTruth: truth),
      ));
    } on FormatException catch (e) {
      _toast(e.message);
    } catch (e) {
      _toast('Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 92);
      if (file == null) return;
      await _check(await file.readAsBytes());
    } on PlatformException catch (e) {
      _toast(e.code == 'camera_access_denied'
          ? 'Camera permission is off. Turn it on in Settings.'
          : 'Could not open ${source == ImageSource.camera ? 'the camera' : 'the gallery'}.');
    }
  }

  Future<void> _samples() async {
    final picked = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      builder: (_) => const _SampleSheet(),
    );
    if (picked == null) return;
    final data = await rootBundle.load('assets/samples/${picked['file']}');
    await _check(data.buffer.asUint8List(), truth: picked['label'] as String?);
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('SkinSight'),
        actions: [
          IconButton(
            tooltip: 'How it works',
            icon: const Icon(Icons.info_outline),
            onPressed: () =>
                Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AboutScreen())),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
          _Hero(working: _working),
          const SizedBox(height: 20),
          FilledButton.icon(
            key: const Key('camera'),
            onPressed: _working ? null : () => _pick(ImageSource.camera),
            icon: const Icon(Icons.photo_camera),
            label: const Text('Take a photo'),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _working ? null : () => _pick(ImageSource.gallery),
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Choose from gallery'),
          ),
          const SizedBox(height: 4),
          TextButton.icon(
            key: const Key('samples'),
            onPressed: _working ? null : _samples,
            icon: const Icon(Icons.collections_outlined),
            label: const Text('Try a sample picture'),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('For a useful photo', style: t.titleMedium),
                const SizedBox(height: 10),
                const _Tip(Icons.crop_free, 'Get close: the spots should fill most of the picture.'),
                const _Tip(Icons.center_focus_strong_outlined, 'Hold still and tap to focus; a blurry photo is guessed badly.'),
                const _Tip(Icons.wb_sunny_outlined, 'Daylight is best. No flash, no filters.'),
                const _Tip(Icons.crop_square, 'Keep the rash in the middle: the app looks at the centre square.'),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          FutureBuilder<Classifier>(
            future: scope.classifier,
            builder: (context, snap) {
              final String text;
              if (snap.hasError) {
                text = 'Model failed to load: ${snap.error}';
              } else if (!snap.hasData) {
                text = 'Loading the model…';
              } else {
                text = 'Model ${snap.data!.meta.version} · works offline · photos stay on your phone';
              }
              return Row(children: [
                Icon(snap.hasError ? Icons.error_outline : Icons.lock_outline,
                    size: 16, color: snap.hasError ? AppColors.red : AppColors.inkSoft),
                const SizedBox(width: 6),
                Expanded(child: Text(text, style: t.bodySmall?.copyWith(color: AppColors.inkSoft))),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.working});
  final bool working;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(color: AppColors.teal, borderRadius: BorderRadius.circular(24)),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(working ? 'Looking…' : 'Check a rash', style: t.headlineSmall?.copyWith(color: Colors.white)),
            const SizedBox(height: 8),
            Text(
              'Compare a photo with chickenpox, measles and mpox pictures. '
              'A first look, never a diagnosis.',
              style: t.bodyMedium?.copyWith(color: Colors.white.withValues(alpha: 0.88), height: 1.35),
            ),
          ]),
        ),
        const SizedBox(width: 14),
        Container(
          width: 76,
          height: 76,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(22),
          ),
          child: working
              ? const Padding(
                  padding: EdgeInsets.all(24),
                  child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                )
              : const Icon(Icons.center_focus_strong_outlined, color: Colors.white, size: 40),
        ),
      ]),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip(this.icon, this.text);
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(icon, size: 18, color: AppColors.teal),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ]),
    );
  }
}

/// Grid of bundled sample pictures (`assets/samples/samples.json`).
class _SampleSheet extends StatelessWidget {
  const _SampleSheet();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.75,
      child: FutureBuilder<String>(
        future: rootBundle.loadString('assets/samples/samples.json'),
        builder: (context, snap) {
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final items = (jsonDecode(snap.data!) as List).cast<Map<String, dynamic>>();
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text('Sample pictures', style: Theme.of(context).textTheme.titleLarge),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text('Test pictures the model never saw while learning. '
                  'Some show skin disease up close.'),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, mainAxisSpacing: 8, crossAxisSpacing: 8),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final path = 'assets/samples/${items[i]['file']}';
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.pop(context, items[i]),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: Image.asset(path, fit: BoxFit.cover),
                    ),
                  );
                },
              ),
            ),
          ]);
        },
      ),
    );
  }
}
