import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';

enum NoticeKind { announcement, warning, info }

/// A message from the Whenly team: a warning to this user, a note (for
/// example that a ban was lifted), or an announcement for everyone.
class Notice {
  const Notice({
    required this.id,
    required this.kind,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.unread,
  });

  factory Notice.fromJson(Map<String, dynamic> json) => Notice(
    id: json['id'] as int,
    kind: NoticeKind.values.firstWhere(
      (kind) => kind.name == json['kind'],
      orElse: () => NoticeKind.info,
    ),
    title: json['title'] as String,
    body: json['body'] as String,
    createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    unread: json['unread'] as bool? ?? false,
  );

  final int id;
  final NoticeKind kind;
  final String title;
  final String body;
  final DateTime createdAt;
  final bool unread;
}

final noticesRepositoryProvider = Provider<NoticesRepository>(
  (ref) => NoticesRepository(ref.watch(supabaseProvider)),
);

/// The signed-in user's notices, newest first. Empty when signed out.
final myNoticesProvider = FutureProvider<List<Notice>>((ref) async {
  if (ref.watch(currentUserProvider) == null) return const [];
  return ref.watch(noticesRepositoryProvider).fetch();
});

class NoticesRepository {
  NoticesRepository(this._client);

  final SupabaseClient _client;

  Future<List<Notice>> fetch() async {
    final rows = await _client.rpc('my_notices') as List<dynamic>;
    return [
      for (final row in rows) Notice.fromJson(row as Map<String, dynamic>),
    ];
  }

  Future<void> markSeen() => _client.rpc('mark_notices_seen');
}
