import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../wellbeing/habits_store.dart';

/// The shared habits store, loaded once for the app's lifetime.
final habitsProvider = Provider<HabitsStore>((ref) {
  final store = HabitsStore();
  store.load();
  ref.onDispose(store.dispose);
  return store;
});
