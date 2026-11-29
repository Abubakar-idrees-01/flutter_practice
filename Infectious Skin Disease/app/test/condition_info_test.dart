import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  test('every model label has an info card with advice', () {
    final info = realInfo();
    for (final l in realLabels()) {
      expect(info[l], isNotNull, reason: 'no info for $l');
      expect(info[l]!.whatToDo, isNotEmpty, reason: '$l has no "what to do"');
      expect(info[l]!.urgent, isNotEmpty, reason: '$l has no urgent signs');
    }
  });

  test('the three diseases have signs and a local name', () {
    for (final i in realInfo().values.where((i) => i.isRash)) {
      expect(i.signs, isNotEmpty);
      expect(i.local, isNotEmpty);
      expect(i.spread, isNotEmpty);
    }
  });

  test('every disease tells people to see a doctor or health service', () {
    for (final i in realInfo().values) {
      expect(i.whatToDo.any((t) => t.toLowerCase().contains('doctor') || t.contains('health service')),
          isTrue, reason: i.name);
    }
  });
}
