import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/utils/feedback.dart';
import '../data/group_repository.dart';

/// Scans the QR code from another member's "Invite people" sheet and joins
/// that group.
class ScanInviteScreen extends ConsumerStatefulWidget {
  const ScanInviteScreen({super.key});

  @override
  ConsumerState<ScanInviteScreen> createState() => _ScanInviteScreenState();
}

class _ScanInviteScreenState extends ConsumerState<ScanInviteScreen> {
  // Invite codes are 16 hex characters; ignore any other QR code in view.
  static final _inviteCode = RegExp(r'^[0-9a-f]{16}$');

  bool _joining = false;

  Future<void> _onDetect(BarcodeCapture capture) async {
    if (_joining) return;
    String? code;
    for (final barcode in capture.barcodes) {
      final value = barcode.rawValue?.trim().toLowerCase() ?? '';
      if (_inviteCode.hasMatch(value)) {
        code = value;
        break;
      }
    }
    if (code == null) return;

    setState(() => _joining = true);
    try {
      final groupId = await ref
          .read(groupRepositoryProvider)
          .joinByInvite(code);
      ref.invalidate(myGroupsProvider);
      if (mounted) context.pushReplacement('/groups/$groupId');
    } catch (error) {
      if (!mounted) return;
      showMessage(context, friendlyError(error));
      // Give the user a moment before the camera tries the same code again.
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Scan invite code'),
        foregroundColor: Colors.white,
        titleTextStyle: theme.textTheme.titleLarge?.copyWith(
          color: Colors.white,
        ),
      ),
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            onDetect: _onDetect,
            errorBuilder: (context, error) => Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  'The camera is not available. Allow camera access for '
                  'Whenly in your phone settings, or type the invite code '
                  'instead.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          Center(
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                border: Border.all(color: Colors.white, width: 3),
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 48,
            child: Text(
              _joining
                  ? 'Joining...'
                  : 'Point the camera at the QR code on the '
                        'other person\'s "Invite people" screen.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
