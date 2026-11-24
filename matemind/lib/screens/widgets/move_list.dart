import 'package:flutter/material.dart';

import '../../game/chess_game.dart';
import '../../theme/app_theme.dart';

/// A one-line, sideways-scrolling list of moves: "1. e4 e5 2. Nf3 …".
/// Keeps the newest move in view.
class MoveList extends StatefulWidget {
  const MoveList({super.key, required this.moves});

  final List<PlayedMove> moves;

  @override
  State<MoveList> createState() => _MoveListState();
}

class _MoveListState extends State<MoveList> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(MoveList old) {
    super.didUpdateWidget(old);
    if (widget.moves.length != old.moves.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final moves = widget.moves;
    return Container(
      height: 44,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
      ),
      child: moves.isEmpty
          ? const Center(
              child: Text(
                'Make the first move',
                style: TextStyle(color: AppColors.textMuted, fontSize: 14),
              ),
            )
          : ListView.builder(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: moves.length,
              itemBuilder: (context, i) {
                final isLatest = i == moves.length - 1;
                return Row(
                  children: [
                    if (i.isEven)
                      Padding(
                        padding: const EdgeInsets.only(left: 8, right: 2),
                        child: Text(
                          '${i ~/ 2 + 1}.',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: isLatest
                            ? AppColors.gold.withValues(alpha: 0.18)
                            : null,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        moves[i].san,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: isLatest
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isLatest ? AppColors.goldSoft : AppColors.text,
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
    );
  }
}
