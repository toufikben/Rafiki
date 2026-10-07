import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../assistant/planner_store.dart';
import '../wellbeing/habits_store.dart';

/// The shared habits store, loaded once for the app's lifetime.
final habitsProvider = Provider<HabitsStore>((ref) {
  final store = HabitsStore();
  store.load();
  ref.onDispose(store.dispose);
  return store;
});

/// Today's tasks and the reminders the user asked the pet for.
final plannerProvider = Provider<PlannerStore>((ref) {
  final store = PlannerStore();
  store.load();
  ref.onDispose(store.dispose);
  return store;
});
