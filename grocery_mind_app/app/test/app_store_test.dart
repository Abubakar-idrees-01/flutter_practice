import 'package:flutter_test/flutter_test.dart';
import 'package:grocery_mind/state/app_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('history is newest first, capped, and survives a restart', () async {
    final store = await AppStore.open();
    for (var i = 0; i < AppStore.maxHistory + 5; i++) {
      store.addScan('Item $i', 0.8, time: DateTime(2026, 1, 1, 0, i));
    }
    expect(store.history.length, AppStore.maxHistory);
    expect(store.history.first.label, 'Item ${AppStore.maxHistory + 4}');

    final again = await AppStore.open();
    expect(again.history.length, AppStore.maxHistory);
    expect(again.history.first.label, store.history.first.label);
  });

  test('a correction is saved, and picking the same label undoes it', () async {
    final store = await AppStore.open();
    final e = store.addScan('Pear', 0.55);
    store.correct(e, 'Apple');
    expect(store.history.first.finalLabel, 'Apple');
    expect((await AppStore.open()).history.first.correctedTo, 'Apple');
    store.correct(e, 'Pear');
    expect(store.history.first.correctedTo, isNull);
  });

  test('shopping list ignores duplicates and blank items', () async {
    final store = await AppStore.open();
    expect(store.addToList('Milk'), isTrue);
    expect(store.addToList(' milk '), isFalse);
    expect(store.addToList('   '), isFalse);
    expect(store.openItems, 1);
    store.toggle(store.shoppingList.first);
    expect(store.openItems, 0);
    // A ticked item can be added again; the old ticked copy is replaced.
    expect(store.addToList('Milk'), isTrue);
    expect(store.shoppingList.length, 1);
    store.clearDone();
    expect(store.shoppingList.length, 1);
  });

  test('broken saved data does not crash the app', () async {
    SharedPreferences.setMockInitialValues({'history_v1': 'not json', 'shopping_list_v1': '[1,2'});
    final store = await AppStore.open();
    expect(store.history, isEmpty);
    expect(store.shoppingList, isEmpty);
  });
}
