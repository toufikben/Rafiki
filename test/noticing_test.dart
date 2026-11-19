import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/noticing.dart';

void main() {
  final now = DateTime(2026, 11, 18, 16, 30);

  MemoryFact event(String value, {int hoursAgo = 30}) => MemoryFact(
        kind: 'event',
        value: value,
        at: now.subtract(Duration(hours: hoursAgo)),
      );

  group('silence is the default', () {
    test('nothing to notice, nothing said', () {
      final notice = Noticing().next(now: now, away: const Duration(hours: 2));

      expect(notice, isNull);
    });

    test('a pet with an urgent need notices nothing', () {
      // A hungry pet that starts talking about your water is not attentive,
      // it is broken. The body need wins and the remark path says so.
      final notice = Noticing().next(
        now: now,
        away: const Duration(hours: 2),
        followUp: event('exam'),
        water: 1,
        steps: 9000,
        needIsUrgent: true,
      );

      expect(notice, isNull);
    });
  });

  group('the event you mentioned', () {
    test('a day-old event is worth asking about', () {
      final notice = Noticing().next(
        now: now,
        away: const Duration(hours: 2),
        followUp: event('exam', hoursAgo: 30),
      );

      expect(notice?.kind, NoticeKind.eventFollowUp);
      expect(notice?.subject, 'exam');
    });

    test('an event from an hour ago has not happened yet', () {
      final notice = Noticing().next(
        now: now,
        away: const Duration(hours: 2),
        followUp: event('exam', hoursAgo: 1),
      );

      expect(notice, isNull);
    });

    test('an event from last week is history, not a question', () {
      final notice = Noticing().next(
        now: now,
        away: const Duration(hours: 2),
        followUp: event('exam', hoursAgo: 24 * 6),
      );

      expect(notice, isNull);
    });

    test('a non-event fact is not a follow-up', () {
      final notice = Noticing().next(
        now: now,
        away: const Duration(hours: 2),
        followUp: MemoryFact(
          kind: 'likes',
          value: 'football',
          at: now.subtract(const Duration(hours: 30)),
        ),
      );

      expect(notice, isNull);
    });

    test('an empty event is not a question', () {
      final notice = Noticing().next(
        now: now,
        away: const Duration(hours: 2),
        followUp: event('   '),
      );

      expect(notice, isNull);
    });

    test('the same event is never asked about twice', () {
      final noticing = Noticing();
      final fact = event('exam');

      final first = noticing.next(
        now: now,
        away: const Duration(hours: 2),
        followUp: fact,
      );
      final second = noticing.next(
        now: now.add(const Duration(hours: 6)),
        away: const Duration(hours: 8),
        followUp: fact,
      );

      expect(first?.kind, NoticeKind.eventFollowUp);
      expect(second, isNull);
    });
  });

  group('coming back', () {
    test('two days away is worth a word', () {
      final notice = Noticing()
          .next(now: now, away: const Duration(days: 3, hours: 4));

      expect(notice?.kind, NoticeKind.welcomeBack);
      expect(notice?.count, 3);
    });

    test('a few hours away is not an absence', () {
      final notice =
          Noticing().next(now: now, away: const Duration(hours: 20));

      expect(notice, isNull);
    });

    test('the return outranks the event', () {
      // The first thing after three days is "you were gone", not "how was
      // the exam". The event can follow once the greeting has landed.
      final notice = Noticing().next(
        now: now,
        away: const Duration(days: 3),
        followUp: event('exam'),
      );

      expect(notice?.kind, NoticeKind.welcomeBack);
    });
  });

  group('yesterday was heavy', () {
    test('a low mood is noticed', () {
      final notice = Noticing()
          .next(now: now, away: const Duration(hours: 2), yesterdayMood: 1);

      expect(notice?.kind, NoticeKind.lowMood);
    });

    test('a good mood is not', () {
      final notice = Noticing()
          .next(now: now, away: const Duration(hours: 2), yesterdayMood: 3);

      expect(notice, isNull);
    });

    test('no logged mood is not a low mood', () {
      final notice =
          Noticing().next(now: now, away: const Duration(hours: 2));

      expect(notice, isNull);
    });
  });

  group('the small body facts', () {
    test('little water in the afternoon is worth a nudge', () {
      final notice = Noticing().next(
        now: DateTime(2026, 11, 18, 17),
        away: const Duration(hours: 2),
        water: 1,
      );

      expect(notice?.kind, NoticeKind.water);
      expect(notice?.count, 1);
    });

    test('the same amount of water at noon is just morning', () {
      final notice = Noticing().next(
        now: DateTime(2026, 11, 18, 11),
        away: const Duration(hours: 2),
        water: 1,
      );

      expect(notice, isNull);
    });

    test('enough water is not a nudge', () {
      final notice = Noticing().next(
        now: DateTime(2026, 11, 18, 17),
        away: const Duration(hours: 2),
        water: 7,
      );

      expect(notice, isNull);
    });

    test('a long walk in the evening is worth noticing', () {
      final notice = Noticing().next(
        now: DateTime(2026, 11, 18, 19),
        away: const Duration(hours: 2),
        steps: 9000,
      );

      expect(notice?.kind, NoticeKind.steps);
      expect(notice?.count, 9000);
    });

    test('a long walk at lunchtime is still in progress', () {
      final notice = Noticing().next(
        now: DateTime(2026, 11, 18, 12),
        away: const Duration(hours: 2),
        steps: 9000,
      );

      expect(notice, isNull);
    });
  });

  group('manners', () {
    test('nothing twice within the cooldown', () {
      final noticing = Noticing();
      noticing.next(now: now, away: const Duration(hours: 2), water: 1);

      final second = noticing.next(
        now: now.add(const Duration(hours: 2)),
        away: const Duration(hours: 4),
        water: 1,
        yesterdayMood: 0,
      );

      expect(second, isNull);
    });

    test('after the cooldown, a different fact can be noticed', () {
      final noticing = Noticing();
      noticing.next(
        now: DateTime(2026, 11, 18, 16, 30),
        away: const Duration(hours: 2),
        water: 1,
      );

      final later = noticing.next(
        now: DateTime(2026, 11, 18, 22),
        away: const Duration(hours: 7),
        steps: 9000,
      );

      expect(later?.kind, NoticeKind.steps);
    });

    test('an already-told event does not block what comes after it', () {
      // The chain used to stop at the first *candidate*, not at the first
      // *unspoken* one, so a told event silently disabled the rest of the day.
      final noticing = Noticing();
      final fact = event('exam');

      noticing.next(
        now: DateTime(2026, 11, 18, 16, 30),
        away: const Duration(hours: 2),
        followUp: fact,
      );
      final later = noticing.next(
        now: DateTime(2026, 11, 18, 22),
        away: const Duration(hours: 8),
        followUp: fact,
        steps: 9000,
      );

      expect(later?.kind, NoticeKind.steps);
    });

    test('the last time it spoke is recorded', () {
      final noticing = Noticing();
      expect(noticing.lastAt, isNull);

      noticing.next(now: now, away: const Duration(hours: 2), water: 1);

      expect(noticing.lastAt, now);
    });

    test('the same inputs give the same answer', () {
      final a = Noticing()
          .next(now: now, away: const Duration(days: 3), followUp: event('exam'));
      final b = Noticing()
          .next(now: now, away: const Duration(days: 3), followUp: event('exam'));

      expect(a?.kind, b?.kind);
      expect(a?.count, b?.count);
    });
  });
}
