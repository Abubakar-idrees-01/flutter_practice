import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One past check, kept only on the phone.
class HistoryEntry {
  HistoryEntry({
    required this.label,
    required this.probability,
    required this.unsure,
    required this.time,
    this.doctorSaid,
    this.thumbnail,
  });

  final String label;
  final double probability;

  /// True when the app said "Not sure" for this photo.
  final bool unsure;
  final DateTime time;

  /// Optional: what a doctor later said it was. Photos where this differs
  /// from [label] are exactly the ones worth learning from.
  String? doctorSaid;

  /// Small JPEG (96 px) of the photo.
  final Uint8List? thumbnail;

  Map<String, dynamic> toJson() => {
        'label': label,
        'p': probability,
        'unsure': unsure,
        'time': time.toIso8601String(),
        if (doctorSaid != null) 'doctor': doctorSaid,
        if (thumbnail != null) 'thumb': base64Encode(thumbnail!),
      };

  factory HistoryEntry.fromJson(Map<String, dynamic> j) => HistoryEntry(
        label: j['label'] as String,
        probability: (j['p'] as num).toDouble(),
        unsure: j['unsure'] as bool? ?? false,
        time: DateTime.parse(j['time'] as String),
        doctorSaid: j['doctor'] as String?,
        thumbnail: j['thumb'] == null ? null : base64Decode(j['thumb'] as String),
      );
}

/// History + "disclaimer accepted", saved with shared_preferences.
class AppStore extends ChangeNotifier {
  AppStore(this._prefs) {
    _load();
  }

  static const maxHistory = 50;
  static const _historyKey = 'history_v1';
  static const _acceptedKey = 'disclaimer_accepted_v1';

  final SharedPreferences _prefs;
  final List<HistoryEntry> _history = [];

  /// Newest first.
  List<HistoryEntry> get history => List.unmodifiable(_history);

  bool get disclaimerAccepted => _prefs.getBool(_acceptedKey) ?? false;

  static Future<AppStore> open() async => AppStore(await SharedPreferences.getInstance());

  void _load() {
    try {
      final h = _prefs.getString(_historyKey);
      if (h != null) {
        _history.addAll((jsonDecode(h) as List).map((e) => HistoryEntry.fromJson(e as Map<String, dynamic>)));
      }
    } catch (e) {
      debugPrint('Could not read saved history, starting fresh: $e');
      _history.clear();
    }
  }

  Future<void> _save() =>
      _prefs.setString(_historyKey, jsonEncode([for (final e in _history) e.toJson()]));

  Future<void> acceptDisclaimer() async {
    await _prefs.setBool(_acceptedKey, true);
    notifyListeners();
  }

  HistoryEntry addCheck(String label, double probability,
      {required bool unsure, Uint8List? thumbnail, DateTime? time}) {
    final entry = HistoryEntry(
      label: label,
      probability: probability,
      unsure: unsure,
      time: time ?? DateTime.now(),
      thumbnail: thumbnail,
    );
    _history.insert(0, entry);
    if (_history.length > maxHistory) _history.removeRange(maxHistory, _history.length);
    _save();
    notifyListeners();
    return entry;
  }

  void setDoctorSaid(HistoryEntry entry, String? label) {
    entry.doctorSaid = label;
    _save();
    notifyListeners();
  }

  void remove(HistoryEntry entry) {
    _history.remove(entry);
    _save();
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    _save();
    notifyListeners();
  }
}
