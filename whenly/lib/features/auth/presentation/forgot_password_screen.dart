import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/utils/feedback.dart';
import '../../../core/widgets/art3d.dart';
import '../data/auth_repository.dart';
import 'auth_layout.dart';

/// Step 1: ask for the email and send a code. Step 2: enter the code and a
/// new password.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _codeSent = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .sendPasswordResetCode(_email.text.trim());
      if (mounted) setState(() => _codeSent = true);
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(authRepositoryProvider)
          .resetPassword(
            email: _email.text.trim(),
            code: _code.text.trim(),
            newPassword: _password.text,
          );
      // Verifying the code signs the user in, so this screen may already be
      // gone; the global messenger still reaches them.
      scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(content: Text('Password changed. You are signed in.')),
      );
    } catch (error) {
      if (mounted) showMessage(context, friendlyError(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthLayout(
      art: Art.key,
      title: _codeSent ? 'Check your email' : 'Forgot your password?',
      subtitle: _codeSent
          ? 'We sent a code to ${_email.text.trim()}. '
                'Enter it below with your new password.'
          : 'Enter your email and we will send you a code.',
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _email,
              enabled: !_codeSent,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Email',
                prefixIcon: Icon(Icons.mail_outline_rounded),
              ),
              validator: validateEmail,
            ),
            if (_codeSent) ...[
              const SizedBox(height: 14),
              TextFormField(
                controller: _code,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                maxLength: 10,
                decoration: const InputDecoration(
                  labelText: 'Code from the email',
                  prefixIcon: Icon(Icons.pin_outlined),
                  counterText: '',
                ),
                validator: (value) =>
                    RegExp(r'^\d{6,10}$').hasMatch(value?.trim() ?? '')
                    ? null
                    : 'Enter the code from the email',
              ),
              const SizedBox(height: 14),
              PasswordField(
                controller: _password,
                label: 'New password',
                helperText: 'At least 8 characters',
                autofillHints: const [AutofillHints.newPassword],
                onSubmitted: _reset,
                validator: validateNewPassword,
              ),
            ],
            const SizedBox(height: 20),
            FilledButton(
              onPressed: _busy ? null : (_codeSent ? _reset : _sendCode),
              child: _busy
                  ? buttonSpinner
                  : Text(_codeSent ? 'Change password' : 'Send code'),
            ),
            if (_codeSent)
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _codeSent = false;
                        _code.clear();
                      }),
                child: const Text('Use a different email'),
              ),
          ],
        ),
      ),
      footer: TextButton(
        onPressed: _busy ? null : () => context.go('/auth/sign-in'),
        child: const Text('Back to sign in'),
      ),
    );
  }
}
