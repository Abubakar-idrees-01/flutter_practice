import 'package:flutter/material.dart';

/// The bundled 3D illustrations (Microsoft Fluent Emoji, MIT licence).
enum Art {
  alarm,
  bell,
  calendar,
  check,
  clipboard,
  cloud,
  envelope,
  fire,
  ghost,
  hourglass,
  key,
  lock,
  party,
  people,
  rocket,
  search,
  sparkles,
  trophy,
  wave,
  zzz,
}

/// The Whenly app logo.
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/brand/logo.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      semanticLabel: 'Whenly',
    );
  }
}

class Art3D extends StatelessWidget {
  const Art3D(this.art, {super.key, this.size = 64});

  final Art art;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/3d/${art.name}.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.medium,
      excludeFromSemantics: true,
    );
  }
}

/// Centered 3D picture + text used for empty and error states.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.art,
    required this.title,
    this.message,
    this.action,
  });

  final Art art;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Art3D(art, size: 112),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleLarge,
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 24), action!],
          ],
        ),
      ),
    );
  }
}
