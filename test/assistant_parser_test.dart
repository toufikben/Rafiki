import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/assistant/planner_store.dart';
import 'package:rafiq/assistant/reminder_parser.dart';

void main() {
  final now = DateTime(2026, 10, 7, 10, 0);

  ReminderCommand reminder(String text) {
    final c = AssistantParser.parse(text, now);
    expect(c, isA<ReminderCommand>(), reason: text);
    return c! as ReminderCommand;
  }

  group('English reminders', () {
    test('in N minutes', () {
      final r = reminder('Remind me in 10 minutes to stretch');
      expect(r.at, now.add(const Duration(minutes: 10)));
      expect(r.what, 'stretch');
    });

    test('task first, time last', () {
      final r = reminder('remind me to call mom in 2 hours');
      expect(r.at, now.add(const Duration(hours: 2)));
      expect(r.what, 'call mom');
    });

    test('at a clock time with pm', () {
      final r = reminder('remind me at 6:30 pm to take my medicine');
      expect(r.at, DateTime(2026, 10, 7, 18, 30));
      expect(r.what, 'take my medicine');
    });

    test('tomorrow defaults to the morning', () {
      final r = reminder('remind me tomorrow to buy bread');
      expect(r.at, DateTime(2026, 10, 8, 9));
      expect(r.what, 'buy bread');
    });

    test('half an hour', () {
      expect(reminder('remind me in half an hour to drink water').at,
          now.add(const Duration(minutes: 30)));
    });
  });

  group('Arabic reminders', () {
    test('بعد دقائق', () {
      final r = reminder('ذكرني بعد 10 دقائق بالتمدد');
      expect(r.at, now.add(const Duration(minutes: 10)));
      expect(r.what, 'التمدد');
    });

    test('number words and dual', () {
      expect(reminder('ذكرني بعد خمس دقائق أن أشرب الماء').at,
          now.add(const Duration(minutes: 5)));
      expect(reminder('فكرني بعد ساعتين بالدراسة').at,
          now.add(const Duration(hours: 2)));
      expect(reminder('ذكرني بعد نص ساعة بالطبخ').at,
          now.add(const Duration(minutes: 30)));
    });

    test('Eastern Arabic digits', () {
      expect(reminder('ذكرني بعد ١٥ دقيقة بالصلاة').at,
          now.add(const Duration(minutes: 15)));
    });

    test('clock time in the evening', () {
      final r = reminder('ذكرني الساعة 8 مساء بالدواء');
      expect(r.at, DateTime(2026, 10, 7, 20));
      expect(r.what, 'الدواء');
    });

    test('half past', () {
      expect(reminder('ذكرني على الساعة 5 ونص باش نتصل بأمي').at,
          DateTime(2026, 10, 7, 17, 30));
    });

    test('tomorrow', () {
      final r = reminder('ذكرني غدا الساعة 7 صباحا بالرياضة');
      expect(r.at, DateTime(2026, 10, 8, 7));
      expect(r.what, 'الرياضة');
    });
  });

  test('tasks in both languages', () {
    expect(
        (AssistantParser.parse('add task buy bread', now)! as TaskCommand).what,
        'buy bread');
    expect(
        (AssistantParser.parse('add call grandma to my list', now)!
                as TaskCommand)
            .what,
        'call grandma');
    expect(
        (AssistantParser.parse('أضف مهمة ترتيب الغرفة', now)! as TaskCommand)
            .what,
        'ترتيب الغرفة');
  });

  test('ordinary chat is not a command', () {
    expect(AssistantParser.parse('how are you?', now), isNull);
    expect(AssistantParser.parse('كيف حالك', now), isNull);
    expect(AssistantParser.parse('remind me', now), isNull);
    expect(AssistantParser.parse('ذكرني', now), isNull);
  });

  group('planner store', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('planner'));
    tearDown(() async => dir.delete(recursive: true));

    test('tasks and reminders survive a restart', () async {
      var clock = now;
      PlannerStore store() => PlannerStore(
            fileProvider: () async => File('${dir.path}/p.json'),
            clock: () => clock,
          );
      final a = store();
      final t = await a.addTask('water the plants');
      await a.addReminder(now.add(const Duration(hours: 1)), 'stretch');
      expect(await a.completeTask(t.id), isTrue);
      expect(await a.completeTask(t.id), isFalse, reason: 'only once');

      final b = store();
      await b.load();
      expect(b.tasks.single.done, isTrue);
      expect(b.upcoming.single.text, 'stretch');
      expect(b.completedTotal, 1);
      expect(b.upcoming.single.notificationId, greaterThanOrEqualTo(1000));

      // A day later the finished task and the old reminder are gone.
      clock = now.add(const Duration(days: 2));
      final c = store();
      await c.load();
      expect(c.tasks, isEmpty);
      expect(c.upcoming, isEmpty);
    });
  });
}
