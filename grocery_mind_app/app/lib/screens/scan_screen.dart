import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../app_scope.dart';
import '../services/classifier.dart';
import '../theme.dart';
import 'about_screen.dart';
import 'result_screen.dart';

/// Home tab: take a photo, pick one, or try a bundled sample.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _working = false;

  Future<void> _scanBytes(Uint8List bytes) async {
    final scope = AppScope.of(context);
    setState(() => _working = true);
    try {
      final classifier = await scope.classifier;
      final scan = await classifier.classify(bytes);
      final entry = scope.store.addScan(scan.result.top.label, scan.result.top.confidence,
          thumbnail: scan.thumbnail);
      if (!mounted) return;
      await Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => ResultScreen(photo: bytes, scan: scan, entry: entry),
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
      await _scanBytes(await file.readAsBytes());
    } on PlatformException catch (e) {
      _toast(e.code == 'camera_access_denied'
          ? 'Camera permission is off. Turn it on in Settings.'
          : 'Could not open ${source == ImageSource.camera ? 'the camera' : 'the gallery'}.');
    }
  }

  Future<void> _samples() async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.paper,
      builder: (_) => const _SampleSheet(),
    );
    if (picked == null) return;
    final data = await rootBundle.load(picked);
    await _scanBytes(data.buffer.asUint8List());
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
        title: const Text('GroceryMind'),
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
            onPressed: _working ? null : _samples,
            icon: const Icon(Icons.auto_awesome_outlined),
            label: const Text('No groceries nearby? Try a sample photo'),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('For the best result', style: t.titleMedium),
                const SizedBox(height: 10),
                const _Tip(Icons.filter_1, 'One kind of item in the photo.'),
                const _Tip(Icons.crop_free, 'Fill the frame — get close.'),
                const _Tip(Icons.wb_sunny_outlined, 'Good light, no strong shadows.'),
                const _Tip(Icons.crop_square, 'Keep it in the middle: the app looks at the centre square.'),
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
                final c = snap.data!;
                text = 'Model ${c.meta.version} · knows ${c.labels.length} items · works offline';
              }
              return Row(children: [
                Icon(snap.hasError ? Icons.error_outline : Icons.offline_bolt_outlined,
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
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(working ? 'Looking…' : 'What is this?',
                style: t.headlineSmall?.copyWith(color: Colors.white)),
            const SizedBox(height: 8),
            Text(
              'Snap a fruit, vegetable or pantry item. GroceryMind names it, '
              'tells you how to store it and adds it to your list.',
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
              : const Icon(Icons.shopping_basket_outlined, color: Colors.white, size: 40),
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
        Icon(icon, size: 18, color: AppColors.green),
        const SizedBox(width: 10),
        Expanded(child: Text(text)),
      ]),
    );
  }
}

/// Grid of bundled sample photos (`assets/samples/samples.json`).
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
              child: Text('Sample photos', style: Theme.of(context).textTheme.titleLarge),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text('Real shop photos the model never saw while learning.'),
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
                    onTap: () => Navigator.pop(context, path),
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
