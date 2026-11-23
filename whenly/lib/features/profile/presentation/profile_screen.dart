import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_mode_controller.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/app_background.dart';
import '../../../core/widgets/art3d.dart';
import '../../../core/widgets/soft_card.dart';
import '../../auth/data/auth_repository.dart';
import '../../notifications/alarm_service.dart';
import '../../notifications/push_service.dart';
import '../data/profile_repository.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _editName(
    BuildContext context,
    WidgetRef ref,
    Profile profile,
  ) async {
    final controller = TextEditingController(text: profile.fullName);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Your name'),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(88, 44)),
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.length < 2 || name == profile.fullName) return;
    try {
      await ref.read(profileRepositoryProvider).updateName(profile.id, name);
      ref.invalidate(myProfileProvider);
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await confirmAction(
      context,
      title: 'Sign out?',
      message: 'You will stop getting reminders on this phone.',
      confirmLabel: 'Sign out',
    );
    if (!confirmed) return;
    // Unlink the phone first, while we are still allowed to.
    await ref.read(pushServiceProvider).unregister();
    await ref.read(authRepositoryProvider).signOut();
  }

  Future<void> _deleteAccount(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => const _DeleteAccountDialog(),
    );
    if (confirmed != true) return;
    try {
      await ref.read(pushServiceProvider).unregister();
      await ref.read(profileRepositoryProvider).deleteAccount();
      scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('Your account has been deleted.')),
      );
    } catch (error) {
      if (context.mounted) showMessage(context, friendlyError(error));
      return;
    }
    // The account no longer exists, so the server cannot confirm a sign-out;
    // just forget the session on this phone.
    try {
      await ref.read(supabaseProvider).auth.signOut(scope: SignOutScope.local);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = ref.watch(myProfileProvider);
    final email = ref.watch(currentUserProvider)?.email ?? '';
    final themeMode = ref.watch(themeModeProvider);
    final alarmsEnabled = ref.watch(alarmsEnabledProvider);

    return AppScaffold(
      background: false,
      appBar: AppBar(title: const Text('Profile')),
      body: profile.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => EmptyState(
          art: Art.cloud,
          title: 'Could not load your profile',
          message: friendlyError(error),
          action: OutlinedButton(
            onPressed: () => ref.invalidate(myProfileProvider),
            child: const Text('Try again'),
          ),
        ),
        data: (profile) {
          if (profile == null) return const SizedBox.shrink();
          final name = profile.fullName.isEmpty ? 'No name' : profile.fullName;
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              SoftCard(
                gradient: AppColors.brandGradient,
                radius: 28,
                padding: const EdgeInsets.all(20),
                onTap: () => _editName(context, ref, profile),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: Colors.white.withValues(alpha: 0.22),
                      child: Text(
                        name.characters.first.toUpperCase(),
                        style: theme.textTheme.headlineSmall?.copyWith(
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.edit_rounded, color: Colors.white),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SoftCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Appearance', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.phone_android_rounded),
                            label: Text('Auto'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded),
                            label: Text('Light'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded),
                            label: Text('Dark'),
                          ),
                        ],
                        selected: {themeMode},
                        onSelectionChanged: (selection) => ref
                            .read(themeModeProvider.notifier)
                            .select(selection.first),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SoftCard(
                child: Row(
                  children: [
                    Art3D(profile.isPro ? Art.trophy : Art.sparkles, size: 40),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.isPro ? 'Pro plan' : 'Free plan',
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            profile.isPro
                                ? 'Thank you for supporting Whenly.'
                                : 'Everything you need to get started.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (AlarmService.supported) ...[
                const SizedBox(height: 16),
                SoftCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: SwitchListTile(
                    secondary: const Art3D(Art.alarm, size: 36),
                    title: const Text('Alarms on this phone'),
                    subtitle: Text(
                      alarmsEnabled
                          ? 'Alarm tasks ring until you respond.'
                          : 'Alarm tasks show a normal notification.',
                    ),
                    value: alarmsEnabled,
                    onChanged: (value) =>
                        ref.read(alarmsEnabledProvider.notifier).set(value),
                  ),
                ),
              ],
              if (profile.isStaff) ...[
                const SizedBox(height: 16),
                SoftCard(
                  onTap: () => context.push('/admin'),
                  child: Row(
                    children: [
                      const Art3D(Art.lock, size: 40),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Admin', style: theme.textTheme.titleMedium),
                            Text(
                              'Reports, users, groups and bans',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: theme.colorScheme.error,
                ),
                onPressed: () => _signOut(context, ref),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Sign out'),
              ),
              const SizedBox(height: 4),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: theme.colorScheme.error,
                ),
                onPressed: () => _deleteAccount(context, ref),
                child: const Text('Delete my account'),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Asks the user to type DELETE, so the account cannot go by a stray tap.
class _DeleteAccountDialog extends StatefulWidget {
  const _DeleteAccountDialog();

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final confirmed = _controller.text.trim().toUpperCase() == 'DELETE';
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This removes your account, your progress and the tasks '
              'assigned only to you. Groups you own pass to another member, '
              'or are deleted if you are the only one in them.\n\n'
              'This cannot be undone.',
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _controller,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Type DELETE to confirm',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          onPressed: confirmed ? () => Navigator.pop(context, true) : null,
          child: const Text('Delete account'),
        ),
      ],
    );
  }
}
