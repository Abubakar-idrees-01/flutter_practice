import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:skinsight/state/app_store.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('history is saved and read back, newest first', () async {
    final a = await AppStore.open();
    a.addCheck('Measles', 0.8, unsure: false, thumbnail: Uint8List.fromList([1, 2, 3]));
    final e = a.addCheck('Monkeypox', 0.5, unsure: true);
    a.setDoctorSaid(e, 'Chickenpox');
    await Future<void>.delayed(Duration.zero);

    final b = await AppStore.open();
    expect(b.history.map((h) => h.label).toList(), ['Monkeypox', 'Measles']);
    expect(b.history.first.unsure, isTrue);
    expect(b.history.first.doctorSaid, 'Chickenpox');
    expect(b.history.last.thumbnail, [1, 2, 3]);
  });

  test('history is capped', () async {
    final s = await AppStore.open();
    for (var i = 0; i < AppStore.maxHistory + 5; i++) {
      s.addCheck('Normal', 0.9, unsure: false);
    }
    expect(s.history.length, AppStore.maxHistory);
  });

  test('disclaimer is remembered', () async {
    final s = await AppStore.open();
    expect(s.disclaimerAccepted, isFalse);
    await s.acceptDisclaimer();
    expect((await AppStore.open()).disclaimerAccepted, isTrue);
  });

  test('broken saved data starts fresh instead of crashing', () async {
    SharedPreferences.setMockInitialValues({'history_v1': 'not json'});
    expect((await AppStore.open()).history, isEmpty);
  });
}
