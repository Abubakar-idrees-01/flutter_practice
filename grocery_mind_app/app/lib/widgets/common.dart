import 'package:flutter/material.dart';

import '../models/class_info.dart';
import '../theme.dart';

/// Small coloured pill with the category icon and name.
class CategoryChip extends StatelessWidget {
  const CategoryChip(this.category, {super.key});
  final String category;

  @override
  Widget build(BuildContext context) {
    final s = CategoryStyle.of(category);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: s.color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(s.icon, size: 15, color: s.color),
        const SizedBox(width: 5),
        Text(category,
            style: TextStyle(color: s.color, fontWeight: FontWeight.w700, fontSize: 12.5)),
      ]),
    );
  }
}

/// Round category icon used in lists.
class CategoryAvatar extends StatelessWidget {
  const CategoryAvatar(this.category, {super.key, this.size = 44});
  final String category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = CategoryStyle.of(category);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: s.color.withValues(alpha: 0.12), shape: BoxShape.circle),
      child: Icon(s.icon, color: s.color, size: size * 0.5),
    );
  }
}

/// "92% sure" bar. Green when above the threshold, amber when not.
class ConfidenceBar extends StatelessWidget {
  const ConfidenceBar({super.key, required this.value, required this.sure, this.height = 10});
  final double value;
  final bool sure;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1),
        minHeight: height,
        backgroundColor: AppColors.line,
        color: sure ? AppColors.green : AppColors.amber,
      ),
    );
  }
}

/// About, storage tip and nutrition for one item.
class InfoCard extends StatelessWidget {
  const InfoCard(this.info, {super.key});
  final ClassInfo info;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final n = info.nutrition;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('About', style: t.titleMedium),
          const SizedBox(height: 6),
          Text(info.about, style: t.bodyLarge),
          const SizedBox(height: 14),
          _TipRow(icon: Icons.inventory_2_outlined, title: 'How to store', text: info.tip),
          const SizedBox(height: 16),
          Row(children: [
            Text('Nutrition', style: t.titleMedium),
            const SizedBox(width: 6),
            Text(
                info.name == 'Coffee' || info.name == 'Tea'
                    ? 'per 100 ml, brewed'
                    : info.category == 'Dairy & Drinks' || info.name == 'Soda' || info.name == 'Water'
                        ? 'per 100 ml'
                        : 'per 100 g',
                style: t.bodySmall?.copyWith(color: AppColors.inkSoft)),
          ]),
          const SizedBox(height: 10),
          if (n == null)
            Text('Varies a lot — check the packet.', style: t.bodyMedium)
          else
            Row(children: [
              _Nutri('${n.kcal}', 'kcal', highlight: true),
              _Nutri('${n.carbs} g', 'carbs'),
              _Nutri('${n.protein} g', 'protein'),
              _Nutri('${n.fat} g', 'fat'),
              _Nutri('${n.fibre} g', 'fibre'),
            ]),
          if (n != null) ...[
            const SizedBox(height: 10),
            Text(
              info.isPackaged
                  ? 'Typical values. Brands differ — the label on the pack is the truth.'
                  : 'Typical values for the raw item.',
              style: t.bodySmall?.copyWith(color: AppColors.inkSoft),
            ),
          ],
        ]),
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  const _TipRow({required this.icon, required this.title, required this.text});
  final IconData icon;
  final String title, text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(14)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: AppColors.green, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: '$title\n', style: const TextStyle(fontWeight: FontWeight.w700)),
            TextSpan(text: text),
          ])),
        ),
      ]),
    );
  }
}

class _Nutri extends StatelessWidget {
  const _Nutri(this.value, this.label, {this.highlight = false});
  final String value, label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.only(right: 6),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: highlight ? AppColors.green : AppColors.paper,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(children: [
          FittedBox(
            child: Text(value,
                style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: highlight ? Colors.white : AppColors.ink)),
          ),
          const SizedBox(height: 2),
          Text(label,
              style: TextStyle(fontSize: 11, color: highlight ? Colors.white70 : AppColors.inkSoft)),
        ]),
      ),
    );
  }
}

/// Bottom sheet to pick any of the classes (search + grouped list).
Future<String?> pickItem(BuildContext context, Map<String, ClassInfo> info, {String? title}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.paper,
    builder: (context) => _ItemPicker(info: info, title: title ?? 'What is it really?'),
  );
}

class _ItemPicker extends StatefulWidget {
  const _ItemPicker({required this.info, required this.title});
  final Map<String, ClassInfo> info;
  final String title;

  @override
  State<_ItemPicker> createState() => _ItemPickerState();
}

class _ItemPickerState extends State<_ItemPicker> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.toLowerCase();
    final items = widget.info.values
        .where((i) => q.isEmpty || i.name.toLowerCase().contains(q) || i.urdu.toLowerCase().contains(q))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 12),
            TextField(
              autofocus: false,
              decoration: InputDecoration(
                hintText: 'Search, e.g. "seb" or "apple"',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
              onChanged: (v) => setState(() => _q = v),
            ),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            itemCount: items.length,
            itemBuilder: (context, i) {
              final it = items[i];
              return ListTile(
                leading: CategoryAvatar(it.category, size: 38),
                title: Text(it.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text(it.urdu),
                onTap: () => Navigator.pop(context, it.name),
              );
            },
          ),
        ),
      ]),
    );
  }
}
