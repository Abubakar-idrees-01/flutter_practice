import 'package:flutter/material.dart';

import '../../game/reactions.dart';
import '../../theme/app_theme.dart';

/// Shows [message] in a speech bubble floating next to [child] (above it
/// when [below] is false), on top of everything else. Null hides it.
class SpeechAnchor extends StatefulWidget {
  const SpeechAnchor({
    super.key,
    required this.child,
    required this.message,
    this.below = true,
    this.accent = AppColors.text,
  });

  final Widget child;
  final String? message;

  /// Bubble hangs below the anchor (for the top player) or sits above it.
  final bool below;

  /// Bubble colour.
  final Color accent;

  @override
  State<SpeechAnchor> createState() => _SpeechAnchorState();
}

class _SpeechAnchorState extends State<SpeechAnchor> {
  final _link = LayerLink();
  final _portal = OverlayPortalController();

  @override
  void initState() {
    super.initState();
    _portal.show();
  }

  @override
  Widget build(BuildContext context) {
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Positioned(
          left: 0,
          top: 0,
          child: CompositedTransformFollower(
            link: _link,
            targetAnchor: widget.below ? Alignment.bottomLeft : Alignment.topLeft,
            followerAnchor: widget.below ? Alignment.topLeft : Alignment.bottomLeft,
            offset: Offset(10, widget.below ? 4 : -4),
            child: IgnorePointer(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutBack,
                transitionBuilder: (child, animation) => ScaleTransition(
                  scale: animation,
                  alignment: widget.below ? Alignment.topLeft : Alignment.bottomLeft,
                  child: FadeTransition(opacity: animation, child: child),
                ),
                child: widget.message == null
                    ? const SizedBox.shrink()
                    : _Bubble(
                        key: ValueKey(widget.message),
                        text: widget.message!,
                        below: widget.below,
                        color: widget.accent,
                      ),
              ),
            ),
          ),
        ),
        child: widget.child,
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({super.key, required this.text, required this.below, required this.color});

  final String text;
  final bool below;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final emoji = isEmojiOnly(text);
    final tail = CustomPaint(
      size: const Size(16, 9),
      painter: _TailPainter(color: color, pointsUp: below),
    );
    final body = Container(
      constraints: const BoxConstraints(maxWidth: 250),
      padding: EdgeInsets.symmetric(horizontal: emoji ? 12 : 14, vertical: emoji ? 6 : 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: emoji ? 30 : 14.5,
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
          height: 1.25,
          decoration: TextDecoration.none,
          fontFamily: appFont,
        ),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (below) Padding(padding: const EdgeInsets.only(left: 14), child: tail),
        body,
        if (!below) Padding(padding: const EdgeInsets.only(left: 14), child: tail),
      ],
    );
  }
}

class _TailPainter extends CustomPainter {
  _TailPainter({required this.color, required this.pointsUp});

  final Color color;
  final bool pointsUp;

  @override
  void paint(Canvas canvas, Size size) {
    final path = pointsUp
        ? (Path()
          ..moveTo(0, size.height)
          ..lineTo(size.width / 2, 0)
          ..lineTo(size.width, size.height))
        : (Path()
          ..moveTo(0, 0)
          ..lineTo(size.width / 2, size.height)
          ..lineTo(size.width, 0));
    canvas.drawPath(path..close(), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_TailPainter old) => old.color != color || old.pointsUp != pointsUp;
}

/// A sheet of emojis and quick phrases. Returns the one picked.
Future<String?> showReactionPicker(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: AppColors.surfaceHigh,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final e in reactionEmojis)
                  InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(context).pop(e),
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(e, style: const TextStyle(fontSize: 28)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (final p in reactionPhrases)
                  ActionChip(
                    label: Text(p),
                    onPressed: () => Navigator.of(context).pop(p),
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.outline),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
