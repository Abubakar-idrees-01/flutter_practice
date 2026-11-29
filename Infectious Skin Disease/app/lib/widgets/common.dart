import 'package:flutter/material.dart';

import '../models/condition_info.dart';
import '../models/scan_result.dart';
import '../theme.dart';

/// Round class icon.
class ClassAvatar extends StatelessWidget {
  const ClassAvatar(this.label, {super.key, this.size = 44});
  final String label;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = ClassStyle.of(label);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: s.color.withValues(alpha: 0.13), shape: BoxShape.circle),
      child: Icon(s.icon, color: s.color, size: size * 0.52),
    );
  }
}

/// All four scores as labelled bars, best first. The text is always ink
/// coloured; the bar colour only marks which class it is.
class ScoreBars extends StatelessWidget {
  const ScoreBars({super.key, required this.result, required this.info});
  final ScanResult result;
  final Map<String, ConditionInfo> info;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      for (final s in result.scores)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(children: [
            SizedBox(
              width: 118,
              child: Text(info[s.label]?.display ?? s.label,
                  overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: s.probability.clamp(0, 1),
                  minHeight: 10,
                  backgroundColor: AppColors.line,
                  color: ClassStyle.of(s.label).color,
                ),
              ),
            ),
            const SizedBox(width: 10),
            SizedBox(width: 40, child: Text('${s.percent}%', textAlign: TextAlign.right)),
          ]),
        ),
    ]);
  }
}

/// Bulleted list with an icon per line.
class Bullets extends StatelessWidget {
  const Bullets(this.items, {super.key, this.icon = Icons.circle, this.color = AppColors.teal, this.iconSize = 7});
  final List<String> items;
  final IconData icon;
  final Color color;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final t in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: EdgeInsets.only(top: iconSize < 10 ? 7 : 1, right: 10),
              child: Icon(icon, size: iconSize, color: color),
            ),
            Expanded(child: Text(t, style: const TextStyle(height: 1.35))),
          ]),
        ),
    ]);
  }
}

/// Red box: when to get help now.
class UrgentBox extends StatelessWidget {
  const UrgentBox(this.items, {super.key});
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.redSoft,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.red.withValues(alpha: 0.3)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.emergency_outlined, color: AppColors.red, size: 20),
          SizedBox(width: 8),
          Expanded(
            child: Text('Get medical help now if',
                style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.red)),
          ),
        ]),
        const SizedBox(height: 10),
        Bullets(items, icon: Icons.warning_amber_rounded, color: AppColors.red, iconSize: 16),
      ]),
    );
  }
}

/// The "this is not a diagnosis" line, shown on every result.
class NotADiagnosis extends StatelessWidget {
  const NotADiagnosis({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: AppColors.tealSoft, borderRadius: BorderRadius.circular(14)),
      child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.medical_services_outlined, color: AppColors.teal, size: 20),
        SizedBox(width: 10),
        Expanded(
          child: Text.rich(TextSpan(children: [
            TextSpan(text: 'This is not a diagnosis. ', style: TextStyle(fontWeight: FontWeight.w800)),
            TextSpan(
                text: 'SkinSight only compares your photo with pictures of chickenpox, measles and mpox. '
                    'Many other skin problems look similar. Please see a doctor about any rash.'),
          ])),
        ),
      ]),
    );
  }
}

/// Full information about one condition.
class ConditionDetails extends StatelessWidget {
  const ConditionDetails(this.info, {super.key});
  final ConditionInfo info;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(info.summary, style: t.bodyLarge?.copyWith(height: 1.4)),
      if (info.cause.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text('Cause: ${info.cause}', style: t.bodySmall?.copyWith(color: AppColors.inkSoft)),
      ],
      if (info.signs.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text('Typical signs', style: t.titleMedium),
        const SizedBox(height: 8),
        Bullets(info.signs),
      ],
      if (info.spread.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('How it spreads', style: t.titleMedium),
        const SizedBox(height: 6),
        Text(info.spread, style: const TextStyle(height: 1.35)),
      ],
      const SizedBox(height: 16),
      Text('What to do', style: t.titleMedium),
      const SizedBox(height: 8),
      Bullets(info.whatToDo, icon: Icons.check_circle_outline, iconSize: 18),
      if (info.urgent.isNotEmpty) ...[
        const SizedBox(height: 8),
        UrgentBox(info.urgent),
      ],
    ]);
  }
}

/// Bottom sheet: pick one of the classes (or "something else").
Future<String?> pickCondition(BuildContext context, Map<String, ConditionInfo> info, {required String title}) {
  return showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    backgroundColor: AppColors.paper,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        for (final i in info.values)
          ListTile(
            leading: ClassAvatar(i.name, size: 36),
            title: Text(i.isRash ? i.display : 'Healthy skin / no rash',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            onTap: () => Navigator.pop(context, i.name),
          ),
        ListTile(
          leading: const CircleAvatar(
              radius: 18, backgroundColor: AppColors.line, child: Icon(Icons.more_horiz, color: AppColors.inkSoft)),
          title: const Text('Something else', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const Text('e.g. allergy, eczema, scabies, acne'),
          onTap: () => Navigator.pop(context, 'Other'),
        ),
        const SizedBox(height: 8),
      ]),
    ),
  );
}
