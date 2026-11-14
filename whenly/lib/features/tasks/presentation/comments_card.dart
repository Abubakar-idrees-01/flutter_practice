import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/feedback.dart';
import '../../../core/widgets/soft_card.dart';
import '../data/task_models.dart';
import '../data/task_repository.dart';

/// The discussion under a task. Everyone in the group can read it; viewers
/// cannot write (the server refuses them).
class CommentsCard extends ConsumerStatefulWidget {
  const CommentsCard({super.key, required this.task});

  final Task task;

  @override
  ConsumerState<CommentsCard> createState() => _CommentsCardState();
}

class _CommentsCardState extends ConsumerState<CommentsCard> {
  final _input = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final body = _input.text.trim();
    if (body.isEmpty || _sending) return;
    setState(() => _sending = true);
    try {
      await ref.read(taskRepositoryProvider).addComment(widget.task.id, body);
      _input.clear();
      ref.invalidate(taskCommentsProvider(widget.task.id));
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _delete(TaskComment comment) async {
    final confirmed = await confirmAction(
      context,
      title: 'Delete this comment?',
      message: comment.body,
      confirmLabel: 'Delete',
    );
    if (!confirmed) return;
    try {
      await ref.read(taskRepositoryProvider).deleteComment(comment.id);
      ref.invalidate(taskCommentsProvider(widget.task.id));
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final comments = ref.watch(taskCommentsProvider(widget.task.id));
    final myId = ref.watch(currentUserProvider)?.id;

    return SoftCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Comments', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          comments.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (error, _) => Text(friendlyError(error)),
            data: (comments) {
              if (comments.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'No comments yet.',
                    style: theme.textTheme.bodyMedium?.copyWith(color: muted),
                  ),
                );
              }
              return Column(
                children: [
                  for (final comment in comments)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 16,
                            child: Text(
                              comment.authorName.characters.first.toUpperCase(),
                              style: theme.textTheme.labelMedium,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: comment.authorName,
                                        style: theme.textTheme.titleSmall,
                                      ),
                                      TextSpan(
                                        text:
                                            '  ${formatWhen(comment.createdAt)}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(color: muted),
                                      ),
                                    ],
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(comment.body),
                              ],
                            ),
                          ),
                          if (comment.authorId == myId || widget.task.canManage)
                            IconButton(
                              tooltip: 'Delete comment',
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: muted,
                              ),
                              onPressed: () => _delete(comment),
                            ),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  maxLength: 1000,
                  minLines: 1,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Write a comment',
                    counterText: '',
                    isDense: true,
                  ),
                  onSubmitted: (_) => _send(),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                tooltip: 'Send comment',
                onPressed: _sending ? null : _send,
                icon: const Icon(Icons.send_rounded),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
