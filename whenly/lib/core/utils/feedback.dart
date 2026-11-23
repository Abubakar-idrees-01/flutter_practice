import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Lets code without a BuildContext (push notifications, flows that finish
/// after their screen closed) show a message.
final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Turns an exception into a message that is safe to show to the user.
String friendlyError(Object error) {
  if (error is AuthException) {
    if (error.code == 'user_banned' ||
        error.message.toLowerCase().contains('banned')) {
      return 'This account is banned for breaking the Whenly rules. '
          'You can sign in again when the ban ends.';
    }
    return error.message;
  }
  if (error is PostgrestException) {
    // 42501: the database's own "not allowed" (row level security).
    if (error.code == '42501') return 'You are not allowed to do that.';
    return error.message;
  }
  return 'Something went wrong. Check your internet and try again.';
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Asks the user to confirm a destructive action. Returns true if confirmed.
Future<bool> confirmAction(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.error,
          ),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
