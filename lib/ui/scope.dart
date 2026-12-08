import 'package:flutter/widgets.dart';

import '../data/store.dart';

/// Hands the store down the widget tree and rebuilds the screens above it
/// when it changes. One [InheritedNotifier]: the app has one piece of shared
/// state, which does not justify a state-management package.
class StoreScope extends InheritedNotifier<GraderStore> {
  const StoreScope({
    required GraderStore super.notifier,
    required super.child,
    super.key,
  });

  static GraderStore of(BuildContext context) {
    final store = context
        .dependOnInheritedWidgetOfExactType<StoreScope>()
        ?.notifier;
    assert(store != null, 'No StoreScope above this widget');
    return store!;
  }

  /// For callbacks that only need to act, not rebuild.
  static GraderStore read(BuildContext context) {
    final scope = context.getInheritedWidgetOfExactType<StoreScope>();
    assert(scope?.notifier != null, 'No StoreScope above this widget');
    return scope!.notifier!;
  }
}
