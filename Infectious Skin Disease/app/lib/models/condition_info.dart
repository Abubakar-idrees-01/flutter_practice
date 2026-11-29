import 'dart:convert';

/// What the app tells people about one class (from `assets/model/condition_info.json`,
/// written in `ml/content/condition_info.json`).
class ConditionInfo {
  const ConditionInfo({
    required this.name,
    required this.display,
    required this.short,
    required this.local,
    required this.cause,
    required this.summary,
    required this.signs,
    required this.spread,
    required this.whatToDo,
    required this.urgent,
  });

  /// Model label, e.g. "Monkeypox".
  final String name;

  /// What people read, e.g. "Mpox (monkeypox)".
  final String display;

  /// For tight spaces (score bars, history), e.g. "Mpox".
  final String short;

  /// Name used in Pakistan, with Urdu script.
  final String local;
  final String cause;
  final String summary;
  final List<String> signs;
  final String spread;
  final List<String> whatToDo;
  final List<String> urgent;

  bool get isRash => name != 'Normal';

  factory ConditionInfo.fromJson(Map<String, dynamic> j) {
    List<String> list(String k) => [for (final v in (j[k] as List? ?? const [])) v as String];
    return ConditionInfo(
      name: j['name'] as String,
      display: (j['display'] as String?) ?? j['name'] as String,
      short: (j['short'] as String?) ?? (j['display'] as String?) ?? j['name'] as String,
      local: j['local'] as String? ?? '',
      cause: j['cause'] as String? ?? '',
      summary: j['summary'] as String,
      signs: list('signs'),
      spread: j['spread'] as String? ?? '',
      whatToDo: list('what_to_do'),
      urgent: list('urgent'),
    );
  }

  /// Keyed by model label.
  static Map<String, ConditionInfo> parseAll(String json) => {
        for (final e in jsonDecode(json) as List)
          (e as Map<String, dynamic>)['name'] as String: ConditionInfo.fromJson(e),
      };
}
