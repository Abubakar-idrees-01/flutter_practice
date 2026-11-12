import 'package:flutter/material.dart';

import '../../../core/widgets/art3d.dart';
import '../data/group_models.dart';

IconData visibilityIcon(GroupVisibility visibility) => switch (visibility) {
  GroupVisibility.public => Icons.public_rounded,
  GroupVisibility.private => Icons.lock_outline_rounded,
  GroupVisibility.hidden => Icons.visibility_off_outlined,
};

Art visibilityArt(GroupVisibility visibility) => switch (visibility) {
  GroupVisibility.public => Art.people,
  GroupVisibility.private => Art.lock,
  GroupVisibility.hidden => Art.ghost,
};

class RoleChip extends StatelessWidget {
  const RoleChip(this.role, {super.key});

  final GroupRole role;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground) = switch (role) {
      GroupRole.owner => (scheme.primary, scheme.onPrimary),
      GroupRole.admin => (scheme.primaryContainer, scheme.onPrimaryContainer),
      GroupRole.member || GroupRole.viewer => (
        scheme.surfaceContainerHighest,
        scheme.onSurfaceVariant,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        role.label,
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: foreground),
      ),
    );
  }
}
