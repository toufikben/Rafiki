import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_context.dart';
import 'package:rafiq/ai/chat_recall.dart';
import 'package:rafiq/ai/chat_memory.dart';
import 'package:rafiq/ai/riddle_game.dart';

void main() {
  group('riddles', () {
    test('a right answer anywhere in the guess wins, with or without "al"', () {
      final game = RiddleGame(random: Random(1));
      game.start(arabic: true);
      final answer = game.current!.answers.first;
      expect(game.guess('أظن أنه $answer').solved, isTrue);
      expect(game.score, 1);
      expect(game.active, isFalse);
    });

    test('a wrong guess earns a hint, the second reveals', () {
      final game = RiddleGame(random: Random(2));
      game.start(arabic: false);
      final first = game.guess('banana');
      expect(first.finished, isFalse);
      expect(first.reply, contains('Hint'));
      final second = game.guess('apple');
      expect(second.finished, isTrue);
      expect(second.reply, contains('The answer is'));
    });

    test('giving up reveals at once', () {
      final game = RiddleGame(random: Random(3));
      game.start(arabic: true);
      expect(game.guess('أستسلم').finished, isTrue);
    });

    test('no riddle repeats until the bank is used up', () {
      final game = RiddleGame(random: Random(4));
      final seen = <String>{};
      for (var i = 0; i < riddlesEnglish.length; i++) {
        seen.add(game.start(arabic: false));
        game.stop();
      }
      expect(seen.length, riddlesEnglish.length);
    });

    test('requests are recognised', () {
      expect(RiddleGame.asksForRiddle('give me a riddle'), isTrue);
      expect(RiddleGame.asksForRiddle('أعطني لغزاً'), isTrue);
      expect(RiddleGame.asksForRiddle('hello'), isFalse);
    });
  });

  group('mood', () {
    test('reads feelings in both languages', () {
      expect(ChatContext.moodOf('I am so sad today'), UserMood.sad);
      expect(ChatContext.moodOf('أنا حزين'), UserMood.sad);
      expect(ChatContext.moodOf('I passed my exam!'), UserMood.happy);
      expect(ChatContext.moodOf('نجحت في الامتحان'), UserMood.happy);
      expect(ChatContext.moodOf('I passed but I am exhausted'), UserMood.tired);
      expect(ChatContext.moodOf('متوتر من الامتحان'), UserMood.anxious);
      expect(ChatContext.moodOf('what time is it'), UserMood.neutral);
    });

    test('a hint is given only when there is a feeling', () {
      expect(ChatContext.moodHint(UserMood.neutral, english: true), isNull);
      expect(
          ChatContext.moodHint(UserMood.sad, english: false), contains('حزين'));
    });
  });

  group('day context', () {
    test('describes the day in the reply language', () {
      final c = ChatContext(
        now: DateTime(2026, 10, 7, 9),
        waterToday: 2,
        stepsToday: 3400,
        openTasks: const ['buy bread', 'call grandma'],
        nextReminder: 'medicine',
        nextReminderAt: DateTime(2026, 10, 7, 20, 30),
        moodToday: 3,
      );
      final en = c.describe(english: true);
      expect(en, contains('morning'));
      expect(en, contains('2 of 8'));
      expect(en, contains('3400'));
      expect(en, contains('buy bread'));
      expect(en, contains('20:30'));
      expect(c.describe(english: false), contains('الصباح'));
    });
  });

  group('memory recall and greeting', () {
    late Directory dir;
    setUp(() async => dir = await Directory.systemTemp.createTemp('chatmem'));
    tearDown(() async => dir.delete(recursive: true));

    ChatMemory memory() =>
        ChatMemory(fileProvider: () async => File('${dir.path}/m.json'));

    test('finds an older related line, not the recent ones', () async {
      final m = memory();
      await m.add(ChatMessage(
          fromUser: true, text: 'my football team won the cup final'));
      for (var i = 0; i < 10; i++) {
        await m
            .add(ChatMessage(fromUser: i.isEven, text: 'small talk number $i'));
      }
      final found = ChatRecall.related(m, 'did my football team play again?');
      expect(found.single.text, contains('football'));
    });

    test('greets after a quiet stretch and follows up on events', () async {
      final m = memory();
      final long = DateTime.now().subtract(const Duration(days: 1));
      await m
          .add(ChatMessage(fromUser: true, text: 'my name is Sara', at: long));
      m.remember(MemoryFact(kind: 'event', value: 'the exam', at: long));
      final hi = ChatGreeter.greeting(
        memory: m,
        arabic: false,
        now: DateTime.now(),
      );
      expect(hi, contains('Sara'));
      expect(hi, contains('How did the exam go?'));

      await m.add(ChatMessage(fromUser: true, text: 'hi'));
      expect(
        ChatGreeter.greeting(memory: m, arabic: false, now: DateTime.now()),
        isNull,
        reason: 'no greeting in the middle of a conversation',
      );
    });
  });
}
