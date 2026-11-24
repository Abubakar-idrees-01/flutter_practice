import 'package:flutter/material.dart';

import '../engine/engine.dart';

/// A computer opponent with a name, a look and a playing strength.
@immutable
class Bot {
  const Bot({
    required this.name,
    required this.level,
    required this.rating,
    required this.tagline,
    required this.colors,
    required this.strength,
    this.bookPlies = 0,
  });

  final String name;

  /// "Beginner", "Easy", …
  final String level;

  /// Rough playing strength, shown as "~1200".
  final int rating;
  final String tagline;

  /// Gradient for the avatar.
  final List<Color> colors;
  final EngineStrength strength;

  /// For this many half-moves the bot plays known opening moves when it can.
  final int bookPlies;
}

const bots = [
  Bot(
    name: 'Pip',
    level: 'Beginner',
    rating: 400,
    tagline: 'Just learned how the pieces move.',
    colors: [Color(0xFF8FD3A8), Color(0xFF3E9C6B)],
    strength: EngineStrength(
      maxDepth: 1,
      timeMs: 0,
      marginCp: 250,
      blunderChance: 0.25,
    ),
  ),
  Bot(
    name: 'Rosa',
    level: 'Easy',
    rating: 800,
    tagline: 'Plays for fun and sometimes misses things.',
    colors: [Color(0xFFF7A8B8), Color(0xFFC2577A)],
    bookPlies: 4,
    strength: EngineStrength(
      maxDepth: 2,
      timeMs: 0,
      marginCp: 120,
      blunderChance: 0.1,
    ),
  ),
  Bot(
    name: 'Atlas',
    level: 'Medium',
    rating: 1200,
    tagline: 'A solid club player. Punishes big mistakes.',
    colors: [Color(0xFF8EC5FF), Color(0xFF3F6FD1)],
    bookPlies: 8,
    strength: EngineStrength(
      maxDepth: 3,
      timeMs: 0,
      marginCp: 60,
      blunderChance: 0.04,
    ),
  ),
  Bot(
    name: 'Viktor',
    level: 'Hard',
    rating: 1600,
    tagline: 'Sharp and tactical. Few free gifts.',
    colors: [Color(0xFFC6A2FF), Color(0xFF6E45C9)],
    bookPlies: 12,
    strength: EngineStrength(maxDepth: 4, timeMs: 0, marginCp: 20),
  ),
  Bot(
    name: 'Nova',
    level: 'Master',
    rating: 2000,
    tagline: 'Calculates deep. Bring your best.',
    colors: [Color(0xFFF3D493), Color(0xFFC98A1E)],
    bookPlies: 16,
    strength: EngineStrength(maxDepth: 64, timeMs: 2000, varietyPlies: 6),
  ),
];

/// Round avatar with the bot's initial on its gradient.
class BotAvatar extends StatelessWidget {
  const BotAvatar({super.key, required this.bot, this.size = 40});

  final Bot bot;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.3),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: bot.colors,
        ),
      ),
      child: Text(
        bot.name[0],
        style: TextStyle(
          fontSize: size * 0.5,
          fontWeight: FontWeight.w800,
          color: Colors.white,
          shadows: const [Shadow(color: Colors.black26, blurRadius: 4)],
        ),
      ),
    );
  }
}
