import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/chess_clock.dart';
import '../game/game_history.dart';

/// Colours for the board squares.
enum BoardTheme {
  walnut('Walnut', Color(0xFFEBD7B7), Color(0xFFB08562)),
  tournament('Tournament', Color(0xFFEEEED2), Color(0xFF769656)),
  ocean('Ocean', Color(0xFFDEE3E6), Color(0xFF8CA2AD)),
  slate('Slate', Color(0xFFCDD2D9), Color(0xFF66768A)),
  rose('Rose', Color(0xFFF3DEDC), Color(0xFFB5737C)),
  midnight('Midnight', Color(0xFFA3ADC2), Color(0xFF46557A));

  const BoardTheme(this.label, this.light, this.dark);

  final String label;
  final Color light;
  final Color dark;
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
    _botClock = TimeControl.fromId(p.getString('botClock'));
    _passPlayClock = TimeControl.fromId(p.getString('passPlayClock'));
  }

  static Future<AppSettings> load() async =>
      AppSettings(prefs: await SharedPreferences.getInstance());

  final SharedPreferences? _prefs;

  /// Finished games, for review.
  final GameHistory history;

  BoardTheme _boardTheme = BoardTheme.walnut;
  PieceStyle _pieceStyle = PieceStyle.classic;
  bool _sounds = true;
  bool _haptics = true;
  bool _animations = true;
  bool _showLegalMoves = true;
  bool _showCoordinates = true;
  bool _autoQueen = false;
  bool _autoFlip = false;
  bool _coachTips = true;
  TimeControl? _botClock;
  TimeControl? _passPlayClock;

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

  /// The clock last chosen for games against the computer (null = none).
  TimeControl? get botClock => _botClock;
  set botClock(TimeControl? v) => _set(() => _botClock = v, 'botClock', v?.id ?? 'none');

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
