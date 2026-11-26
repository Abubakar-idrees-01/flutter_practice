import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One past scan, kept on the phone.
class HistoryEntry {
  HistoryEntry({
    required this.label,
    required this.confidence,
    required this.time,
    this.correctedTo,
    this.thumbnail,
  });

  final String label;
  final double confidence;
  final DateTime time;

  /// Set when the user said "Wrong?" and picked the right item. These
  /// corrections are exactly the photos worth adding to the next training set.
  String? correctedTo;

  /// Small JPEG (96 px) of the scanned photo.
  final Uint8List? thumbnail;

  String get finalLabel => correctedTo ?? label;

  Map<String, dynamic> toJson() => {
        'label': label,
        'confidence': confidence,
        'time': time.toIso8601String(),
        if (correctedTo != null) 'correctedTo': correctedTo,
        if (thumbnail != null) 'thumb': base64Encode(thumbnail!),
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        label: j['label'] as String,
        confidence: (j['confidence'] as num).toDouble(),
        time: DateTime.parse(j['time'] as String),
        correctedTo: j['correctedTo'] as String?,
        thumbnail: j['thumb'] == null ? null : base64Decode(j['thumb'] as String),
      );
}

/// One line on the shopping list.
class ListItem {
  ListItem(this.name, {this.done = false});
  final String name;
  bool done;

  Map<String, dynamic> toJson() => {'name': name, 'done': done};
  factory ListItem.fromJson(Map<String, dynamic> j) =>
      ListItem(j['name'] as String, done: j['done'] as bool? ?? false);
}

/// History + shopping list, saved with shared_preferences.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs) {
    _load();
  }

  static const maxHistory = 60;
  static const _historyKey = 'history_v1';
  static const _listKey = 'shopping_list_v1';

  final SharedPreferences _prefs;
  final List<HistoryEntry> _history = [];
  final List<ListItem> _list = [];

  /// Newest first.
  List<HistoryEntry> get history => List.unmodifiable(_history);
  List<ListItem> get shoppingList => List.unmodifiable(_list);
  int get openItems => _list.where((i) => !i.done).length;

  static Future<AppStore> open() async => AppStore(await SharedPreferences.getInstance());

  void _load() {
    try {
      final h = _prefs.getString(_historyKey);
      if (h != null) {
        _history.addAll((jsonDecode(h) as List).map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>)));
      }
      final l = _prefs.getString(_listKey);
      if (l != null) {
        _list.addAll((jsonDecode(l) as List).map((e) => ListItem.fromJson(e as Map<String, dynamic>)));
      }
    } catch (e) {
      debugPrint('Could not read saved data, starting fresh: $e');
      _history.clear();
      _list.clear();
    }
  }

  Future<void> _saveHistory() =>
      _prefs.setString(_historyKey, jsonEncode([for (final e in _history) e.toJson()]));
  Future<void> _saveList() =>
      _prefs.setString(_listKey, jsonEncode([for (final i in _list) i.toJson()]));

  // ---- history ----

  HistoryEntry addScan(String label, double confidence, {Uint8List? thumbnail, DateTime? time}) {
    final entry = HistoryEntry(
      label: label,
      confidence: confidence,
      time: time ?? DateTime.now(),
      thumbnail: thumbnail,
    );
    _history.insert(0, entry);
    if (_history.length > maxHistory) _history.removeRange(maxHistory, _history.length);
    _saveHistory();
    notifyListeners();
    return entry;
  }

  void correct(HistoryEntry entry, String rightLabel) {
    entry.correctedTo = rightLabel == entry.label ? null : rightLabel;
    _saveHistory();
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    _saveHistory();
    notifyListeners();
  }

  // ---- shopping list ----

  bool onList(String name) =>
      _list.any((i) => !i.done && i.name.toLowerCase() == name.toLowerCase());

  /// Adds [name] unless it is already on the list (not ticked). Returns
  /// false when it was already there.
  bool addToList(String name) {
    final clean = name.trim();
    if (clean.isEmpty || onList(clean)) return false;
    _list.removeWhere((i) => i.done && i.name.toLowerCase() == clean.toLowerCase());
    _list.insert(0, ListItem(clean));
    _saveList();
    notifyListeners();
    return true;
  }

  void toggle(ListItem item) {
    item.done = !item.done;
    _saveList();
    notifyListeners();
  }

  void remove(ListItem item) {
    _list.remove(item);
    _saveList();
    notifyListeners();
  }

  void clearDone() {
    _list.removeWhere((i) => i.done);
    _saveList();
    notifyListeners();
  }
}
