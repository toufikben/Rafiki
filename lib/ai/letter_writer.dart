import 'chat_memory.dart';
import 'letter_store.dart';

/// Writes the pet's 30-day letter from facts the person actually told it.
///
/// ## Why no model
///
/// The letter is meant to be something the pet kept. If a model writes it, the
/// pet is really reporting what a language model imagined the month felt like,
/// and "exam on Tuesday" can become "you were so brave". For a child who
/// reads literally, that is not comfort - it is a false account of their life.
///
/// So the writer only uses [MemoryFact] values, quoted, and sentences whose
/// grammar is fixed. It says what it knows, and says plainly when it knows
/// nothing. It never interprets a mood, never gives advice and never scores a
/// month.
class LetterWriter {
  LetterWriter._();

  /// How long a letter stays sealed.
  static const Duration sealFor = Duration(days: 30);

  /// The id for a letter covering the 30 days ending at [now]. One id per
  /// window means a rebuild can never write the same month twice.
  static String idFor(DateTime now) =>
      'L-${now.year.toString().padLeft(4, '0')}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';

  /// Writes the letter for the 30 days ending at [now], or null when there is
  /// nothing in that window worth putting in a letter.
  static PetLetter? write(
    List<MemoryFact> facts, {
    required DateTime now,
    bool english = true,
  }) {
    final from = now.subtract(const Duration(days: 30));
    final window = facts
        .where((f) => !f.at.isBefore(from) && !f.at.isAfter(now))
        .toList()
      ..sort((a, b) => a.at.compareTo(b.at));
    if (window.isEmpty) return null;

    final byKind = <String, List<String>>{};
    for (final f in window) {
      final values = byKind.putIfAbsent(f.kind, () => <String>[]);
      if (!values.contains(f.value)) values.add(f.value);
    }

    final name = byKind['name']?.last;
    final likes = byKind['likes'] ?? const <String>[];
    final dislikes = byKind['dislikes'] ?? const <String>[];
    final events = byKind['event'] ?? const <String>[];
    final birthday = byKind['birthday']?.last;

    final lines = <String>[];
    if (english) {
      if (name != null) {
        lines.add('This month you told me your name is $name.');
      }
      if (likes.isNotEmpty) {
        lines.add('You told me you like ${_join(likes, english: true)}.');
      }
      if (dislikes.isNotEmpty) {
        lines.add(
            'You told me you do not like ${_join(dislikes, english: true)}.');
      }
      if (events.isNotEmpty) {
        lines.add('You told me about ${_join(events, english: true)}.');
      }
      if (birthday != null) {
        lines.add('You told me your birthday is $birthday.');
      }
      lines.add('That is what I know. I kept it for you.');
    } else {
      if (name != null) {
        lines.add('هذا الشهر قلت لي إن اسمك $name.');
      }
      if (likes.isNotEmpty) {
        lines.add('قلت لي إنك تحب ${_join(likes, english: false)}.');
      }
      if (dislikes.isNotEmpty) {
        lines.add('قلت لي إنك لا تحب ${_join(dislikes, english: false)}.');
      }
      if (events.isNotEmpty) {
        lines.add('قلت لي عن ${_join(events, english: false)}.');
      }
      if (birthday != null) {
        lines.add('قلت لي إن عيد ميلادك $birthday.');
      }
      lines.add('هذا ما أعرفه. حفظته لك.');
    }

    return PetLetter(
      id: idFor(now),
      writtenAt: DateTime(now.year, now.month, now.day),
      opensAt: DateTime(now.year, now.month, now.day).add(sealFor),
      body: lines.join('\n\n'),
    );
  }

  /// Writes this month's letter into [store] when one is due.
  ///
  /// Called at chat start, which is the one place the app already loads memory.
  /// It never overwrites an earlier letter: each 30-day window has one id, and
  /// [LetterStore.add] refuses a duplicate. A failure is swallowed on purpose -
  /// a letter is a keepsake, not something that may block the conversation.
  static Future<void> writeIfDue(
    LetterStore store,
    List<MemoryFact> facts, {
    required DateTime now,
    bool english = true,
  }) async {
    // One letter per 30 days, not one per calendar day: the id is pinned to
    // the day so a rebuild cannot duplicate a window, but the gap is what
    // actually decides whether a new letter is due. Without this check a child
    // who opens chat twice a month would get two sealed letters.
    final last = store.letters.fold<PetLetter?>(
      null,
      (latest, l) =>
          latest == null || l.writtenAt.isAfter(latest.writtenAt) ? l : latest,
    );
    if (last != null && now.difference(last.writtenAt) < sealFor) return;
    final letter = write(facts, now: now, english: english);
    if (letter == null) return;
    if (store.letters.any((l) => l.id == letter.id)) return;
    try {
      await store.add(letter);
    } catch (_) {}
  }

  /// "football and chess" / "كرة القدم والشطرنج". Values are never changed.
  static String _join(List<String> values, {required bool english}) {
    if (values.length == 1) return values.first;
    final allButLast = values.sublist(0, values.length - 1).join(', ');
    final separator = english ? ' and ' : ' و';
    return '$allButLast$separator${values.last}';
  }
}
