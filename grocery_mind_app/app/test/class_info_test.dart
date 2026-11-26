import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

void main() {
  test('every label the model knows has an info card', () {
    final labels = realLabels();
    final info = realInfo();
    expect(labels.length, 65);
    expect(info.keys.toSet(), labels.toSet());
    for (final i in info.values) {
      expect(i.about, isNotEmpty, reason: i.name);
      expect(i.tip, isNotEmpty, reason: i.name);
      expect(['Fruit', 'Vegetables', 'Dairy & Drinks', 'Pantry'], contains(i.category));
    }
  });
}
