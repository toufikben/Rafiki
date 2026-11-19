import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ai/dream_service.dart';
import '../assistant/planner_store.dart';
import '../diary/diary_store.dart';
import '../engine/trick_book.dart';
import '../wellbeing/habits_store.dart';
import 'pet_provider.dart';

/// The shared habits store, loaded once for the app's lifetime.
final habitsProvider = Provider<HabitsStore>((ref) {
  final store = HabitsStore();
  store.load();
  ref.onDispose(store.dispose);
  return store;
});

/// The pet's diary and the daily counters behind it.
final diaryProvider = Provider<DiaryStore>((ref) {
  final store = DiaryStore();
  store.load();
  ref.onDispose(store.dispose);
  return store;
});

/// The pet's dreams, written from yesterday's real events.
///
/// Lives in its own provider rather than inside the diary because the dream
/// needs the chat engine and the diary must not import the AI layer: the diary
/// stores dreams, the dream service decides what one is.
final dreamServiceProvider = Provider<DreamService>((ref) {
  return DreamService(
    diary: ref.watch(diaryProvider),
    chat: ref.watch(petProvider.notifier).ai.localChat,
  );
});

/// What the dog has learned by voice.
final trickProvider = Provider<TrickBook>((ref) {
  final book = TrickBook();
  book.load();
  ref.onDispose(book.dispose);
  return book;
});

/// Today's tasks and the reminders the user asked the pet for.
final plannerProvider = Provider<PlannerStore>((ref) {
  final store = PlannerStore();
  store.load();
  ref.onDispose(store.dispose);
  return store;
});
