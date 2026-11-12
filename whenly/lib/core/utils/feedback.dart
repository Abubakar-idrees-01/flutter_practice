import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Turns an exception into a message that is safe to show to the user.
String friendlyError(Object error) {
  if (error is AuthException) return error.message;
  if (error is PostgrestException) return error.message;
  return 'Something went wrong. Check your internet and try again.';
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
