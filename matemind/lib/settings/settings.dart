import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/chess_clock.dart';
import '../game/game_history.dart';

/// Colours for the board squares. Textured boards draw wood or marble over
/// these colours once the textures have loaded.
enum BoardTheme {
  walnut('Walnut', Color(0xFFE6CFA6), Color(0xFF9C6B45), texture: 'wood'),
  tournament('Tournament', Color(0xFFEEEED2), Color(0xFF769656)),
  marble('Marble', Color(0xFFEDEEF0), Color(0xFF3A7D6E), texture: 'marble'),
  ocean('Ocean', Color(0xFFDEE3E6), Color(0xFF8CA2AD)),
  slate('Slate', Color(0xFFCDD2D9), Color(0xFF66768A)),
  rose('Rose', Color(0xFFF3DEDC), Color(0xFFB5737C)),
  midnight('Midnight', Color(0xFFA3ADC2), Color(0xFF46557A));

  const BoardTheme(this.label, this.light, this.dark, {this.texture});

  final String label;
  final Color light;
  final Color dark;

  /// Name of the square textures (see BoardArt), or null for flat colours.
  final String? texture;
}

/// Colours for the pieces.
enum PieceStyle {
  classic(
    'Classic',
    Color(0xFFFFFFFF),
    Color(0xFF000000),
    Color(0xFF000000),
    Color(0xFF000000),
    Color(0xFFFFFFFF),
  ),
  ivory(
    'Ivory',
    Color(0xFFF7EEDB),
    Color(0xFF3B2A1A),
    Color(0xFF3B2A1A),
    Color(0xFF1E140B),
    Color(0xFFEADBBE),
  ),
  gold(
    'Gold',
    Color(0xFFF6DB9A),
    Color(0xFF4A3410),
    Color(0xFF1F2733),
    Color(0xFF0B0F14),
    Color(0xFFF3D493),
  ),
  marble(
    'Marble',
    Color(0xFFEEF1F5),
    Color(0xFF2D3540),
    Color(0xFF2D3540),
    Color(0xFF101418),
    Color(0xFFC9D1DB),
  );

  const PieceStyle(
    this.label,
    this.whiteFill,
    this.whiteStroke,
    this.blackFill,
    this.blackStroke,
    this.blackDetail,
  );

  final String label;
  final Color whiteFill;
  final Color whiteStroke;
  final Color blackFill;
  final Color blackStroke;

  /// The light lines drawn on black pieces.
  final Color blackDetail;
}

/// Everything the player can change in Settings. Saved on the phone.
class AppSettings extends ChangeNotifier {
  /// [prefs] is where settings are saved; without it they only last until
  /// the app closes (used by tests).
  AppSettings({SharedPreferences? prefs})
    : _prefs = prefs,
      history = GameHistory(prefs: prefs) {
    final p = prefs;
    if (p == null) return;
    _boardTheme = _byName(
      BoardTheme.values,
      p.getString('boardTheme'),
      _boardTheme,
    );
    _pieceStyle = _byName(
      PieceStyle.values,
      p.getString('pieceStyle'),
      _pieceStyle,
    );
    _sounds = p.getBool('sounds') ?? _sounds;
    _haptics = p.getBool('haptics') ?? _haptics;
    _animations = p.getBool('animations') ?? _animations;
    _showLegalMoves = p.getBool('showLegalMoves') ?? _showLegalMoves;
    _showCoordinates = p.getBool('showCoordinates') ?? _showCoordinates;
    _autoQueen = p.getBool('autoQueen') ?? _autoQueen;
    _autoFlip = p.getBool('autoFlip') ?? _autoFlip;
    _coachTips = p.getBool('coachTips') ?? _coachTips;
    _learned.addAll(p.getStringList('learnedOpenings') ?? const []);
    _puzzleRating = p.getInt('puzzleRating') ?? _puzzleRating;
    _puzzlesPlayed = p.getInt('puzzlesPlayed') ?? 0;
    _puzzleStreak = p.getInt('puzzleStreak') ?? 0;
    _bestStreak = p.getInt('bestStreak') ?? 0;
    _seenPuzzles.addAll(p.getStringList('seenPuzzles') ?? const []);
    _botClock = TimeControl.fromId(p.getString('botClock'));
    _lastBot = p.getString('lastBot') ?? _lastBot;
    _passPlayClock = TimeControl.fromId(p.getString('passPlayClock'));
    _onlineClock = TimeControl.fromId(p.getString('onlineClock') ?? '5+0');
  }

  static Future<AppSettings> load() async =>
      AppSettings(prefs: await SharedPreferences.getInstance());

  final SharedPreferences? _prefs;

  /// Finished games, for review.
  final GameHistory history;

  BoardTheme _boardTheme = BoardTheme.walnut;
  PieceStyle _pieceStyle = PieceStyle.ivory;
  bool _sounds = true;
  bool _haptics = true;
  bool _animations = true;
  bool _showLegalMoves = true;
  bool _showCoordinates = true;
  bool _autoQueen = false;
  bool _autoFlip = false;
  bool _coachTips = true;
  final Set<String> _learned = {};
  int _puzzleRating = 1000;
  int _puzzlesPlayed = 0;
  int _puzzleStreak = 0;
  int _bestStreak = 0;
  final List<String> _seenPuzzles = [];
  TimeControl? _botClock;
  String _lastBot = 'Atlas';
  TimeControl? _passPlayClock;
  TimeControl? _onlineClock = const TimeControl(5);

  BoardTheme get boardTheme => _boardTheme;
  set boardTheme(BoardTheme v) =>
      _set(() => _boardTheme = v, 'boardTheme', v.name);

  PieceStyle get pieceStyle => _pieceStyle;
  set pieceStyle(PieceStyle v) =>
      _set(() => _pieceStyle = v, 'pieceStyle', v.name);

  bool get sounds => _sounds;
  set sounds(bool v) => _set(() => _sounds = v, 'sounds', v);

  bool get haptics => _haptics;
  set haptics(bool v) => _set(() => _haptics = v, 'haptics', v);

  bool get animations => _animations;
  set animations(bool v) => _set(() => _animations = v, 'animations', v);

  bool get showLegalMoves => _showLegalMoves;
  set showLegalMoves(bool v) =>
      _set(() => _showLegalMoves = v, 'showLegalMoves', v);

  bool get showCoordinates => _showCoordinates;
  set showCoordinates(bool v) =>
      _set(() => _showCoordinates = v, 'showCoordinates', v);

  /// Promote straight to a queen without asking.
  bool get autoQueen => _autoQueen;
  set autoQueen(bool v) => _set(() => _autoQueen = v, 'autoQueen', v);

  /// In Pass & Play, turn the board round so the player to move is at the bottom.
  bool get autoFlip => _autoFlip;
  set autoFlip(bool v) => _set(() => _autoFlip = v, 'autoFlip', v);

  /// The coach comments on your moves in offline games.
  bool get coachTips => _coachTips;
  set coachTips(bool v) => _set(() => _coachTips = v, 'coachTips', v);

  /// Openings the player has completed in the trainer.
  Set<String> get learnedOpenings => Set.unmodifiable(_learned);

  void markOpeningLearned(String name) {
    if (!_learned.add(name)) return;
    notifyListeners();
    _prefs?.setStringList('learnedOpenings', _learned.toList());
  }

  int get puzzleRating => _puzzleRating;
  int get puzzlesPlayed => _puzzlesPlayed;
  int get puzzleStreak => _puzzleStreak;
  int get bestStreak => _bestStreak;

  /// Recently played puzzles (so they don't come back too soon).
  Set<String> get seenPuzzles => _seenPuzzles.toSet();

  /// Records a finished puzzle: the new rating and whether it was solved
  /// cleanly (no mistakes, no hint).
  void recordPuzzle(String id, int newRating, {required bool solved}) {
    _puzzleRating = newRating;
    _puzzlesPlayed++;
    _puzzleStreak = solved ? _puzzleStreak + 1 : 0;
    if (_puzzleStreak > _bestStreak) _bestStreak = _puzzleStreak;
    _seenPuzzles.remove(id);
    _seenPuzzles.add(id);
    if (_seenPuzzles.length > 800) _seenPuzzles.removeAt(0);
    notifyListeners();
    final p = _prefs;
    if (p == null) return;
    p.setInt('puzzleRating', _puzzleRating);
    p.setInt('puzzlesPlayed', _puzzlesPlayed);
    p.setInt('puzzleStreak', _puzzleStreak);
    p.setInt('bestStreak', _bestStreak);
    p.setStringList('seenPuzzles', _seenPuzzles);
  }

  /// The clock last chosen for games against the computer (null = none).
  TimeControl? get botClock => _botClock;
  set botClock(TimeControl? v) =>
      _set(() => _botClock = v, 'botClock', v?.id ?? 'none');

  /// The name of the bot played last (shown first on the home screen).
  String get lastBot => _lastBot;
  set lastBot(String v) => _set(() => _lastBot = v, 'lastBot', v);

  /// The clock last chosen for an online challenge.
  TimeControl? get onlineClock => _onlineClock;
  set onlineClock(TimeControl? v) =>
      _set(() => _onlineClock = v, 'onlineClock', v?.id ?? 'none');

  /// The clock last chosen for Pass & Play (null = none).
  TimeControl? get passPlayClock => _passPlayClock;
  set passPlayClock(TimeControl? v) =>
      _set(() => _passPlayClock = v, 'passPlayClock', v?.id ?? 'none');

  void _set(VoidCallback change, String key, Object value) {
    change();
    notifyListeners();
    final p = _prefs;
    if (p == null) return;
    if (value is bool) {
      p.setBool(key, value);
    } else {
      p.setString(key, value as String);
    }
  }

  static T _byName<T extends Enum>(List<T> values, String? name, T fallback) {
    for (final v in values) {
      if (v.name == name) return v;
    }
    return fallback;
  }
}

/// Makes [AppSettings] available to every screen and rebuilds them when a
/// setting changes.
class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static final _defaults = AppSettings();

  /// The current settings (defaults if there is no scope, e.g. in tests).
  static AppSettings of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsScope>()?.notifier ??
      _defaults;
}
