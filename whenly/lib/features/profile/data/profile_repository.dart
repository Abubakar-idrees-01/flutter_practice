import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/supabase/supabase_providers.dart';

class Profile {
  const Profile({
    required this.id,
    required this.fullName,
    required this.appRole,
    required this.plan,
  });

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    fullName: json['full_name'] as String? ?? '',
    appRole: json['app_role'] as String? ?? 'user',
    plan: json['plan'] as String? ?? 'free',
  );

  final String id;
  final String fullName;
  final String appRole;
  final String plan;

  bool get isPro => plan == 'pro';

  /// Moderators and super admins, who can review reports.
  bool get isStaff => appRole == 'moderator' || appRole == 'super_admin';

  /// The app owner: can also manage staff, send announcements and read the
  /// admin history.
  bool get isSuperAdmin => appRole == 'super_admin';
}

final profileRepositoryProvider = Provider<ProfileRepository>(
  (ref) => ProfileRepository(ref.watch(supabaseProvider)),
);

/// The signed-in user's profile, or null when signed out.
final myProfileProvider = FutureProvider<Profile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  return ref.watch(profileRepositoryProvider).fetch(user.id);
});

class ProfileRepository {
  ProfileRepository(this._client);

  final SupabaseClient _client;

  Future<Profile> fetch(String userId) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', userId)
        .single();
    return Profile.fromJson(row);
  }

  Future<void> updateName(String userId, String fullName) {
    return _client
        .from('profiles')
        .update({'full_name': fullName})
        .eq('id', userId);
  }

  /// Permanently deletes the signed-in account on the server.
  Future<void> deleteAccount() => _client.rpc('delete_my_account');
}
