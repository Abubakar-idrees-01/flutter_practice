import 'package:flutter/widgets.dart';

import 'services/classifier.dart';
import 'state/app_store.dart';

/// Gives every screen the store (history + list) and the classifier.
class AppScope extends InheritedWidget {
  const AppScope({
    super.key,
    required this.store,
    required this.classifier,
    required super.child,
  });

  final AppStore store;

  /// Loads in the background when the app starts.
  final Future<Classifier> classifier;

  static AppScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppScope old) => store != old.store || classifier != old.classifier;
}
