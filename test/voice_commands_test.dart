import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/joke_book.dart';
import 'package:rafiq/engine/trick_book.dart';
import 'package:rafiq/engine/voice_commands.dart';

void main() {
  group('the name is heard by sound, in any script', () {
    test('Rafiq is رفيق', () {
      expect(VoiceCommands.mentions('رفيق اقفز', 'Rafiq'), isTrue);
      expect(VoiceCommands.mentions('يا رفيق تعال', 'Rafiq'), isTrue);
      expect(VoiceCommands.mentions('Rafeek jump', 'رفيق'), isTrue);
      expect(VoiceCommands.mentions('Luna sit', 'لونا'), isTrue);
    });

    test('a name misheard by one sound still counts', () {
      expect(VoiceCommands.mentions('Refik sit', 'Rafiq'), isTrue);
      expect(VoiceCommands.mentions('رفيج اجلس', 'Rafiq'), isTrue);
      expect(VoiceCommands.mentions('Rafiqo jump', 'Rafiq'), isTrue);
      // Short names must match exactly: "Max" is not "mix it".
      expect(VoiceCommands.mentions('max sit', 'Max'), isTrue);
      expect(VoiceCommands.mentions('my sit', 'Max'), isFalse);
    });

    test('other words are not the name', () {
      expect(VoiceCommands.mentions('صديقي اقفز', 'Rafiq'), isFalse);
      expect(VoiceCommands.mentions('jump now', 'Rafiq'), isFalse);
    });
  });

  group('commands', () {
    test('tricks, love, dance, joke', () {
      final jump = VoiceCommands.understand('رفيق اقفز', 'Rafiq');
      expect(jump.calledByName, isTrue);
      expect(jump.command?.intent, VoiceIntent.trick);
      expect(jump.command?.trick, Trick.jump);
      expect(VoiceCommands.understand('رفيق تدحرج', 'Rafiq').command?.trick,
          Trick.rollOver);
      expect(VoiceCommands.understand('رفيق أحبك', 'Rafiq').command?.intent,
          VoiceIntent.love);
      expect(VoiceCommands.understand('Rafiq dance', 'Rafiq').command?.intent,
          VoiceIntent.dance);
      expect(VoiceCommands.understand('رفيق قل نكتة', 'Rafiq').command?.intent,
          VoiceIntent.joke);
      expect(VoiceCommands.understand('رفيق', 'Rafiq').command, isNull);
    });

    test('everyday care, word by word', () {
      VoiceIntent? intent(String s) =>
          VoiceCommands.understand(s, 'Rafiq').command?.intent;
      expect(intent('رفيق كل'), VoiceIntent.eat);
      expect(intent('رفيق اشرب الماء'), VoiceIntent.drink);
      expect(intent('رفيق وقت الحمام'), VoiceIntent.bath);
      expect(intent('رفيق استيقظ'), VoiceIntent.wake);
      expect(intent('رفيق توقف'), VoiceIntent.stop);
      expect(intent('Rafiq stay'), VoiceIntent.stop);
      // "قف" must not fire inside "اقفز".
      expect(VoiceCommands.understand('رفيق اقفز', 'Rafiq').command?.trick,
          Trick.jump);
    });

    test('English as an Arabic recogniser writes it', () {
      expect(VoiceCommands.understand('رفيق جامب', 'Rafiq').command?.trick,
          Trick.jump);
      expect(VoiceCommands.understand('رفيق سيت داون', 'Rafiq').command?.trick,
          Trick.sit);
      expect(VoiceCommands.understand('رفيق رول اوفر', 'Rafiq').command?.trick,
          Trick.rollOver);
      expect(
          VoiceCommands.understand('إقفز', 'Rafiq').command?.trick, Trick.jump);
      // Heard on a real phone: English and slips, as the recogniser wrote them.
      expect(VoiceCommands.understand('رفيق جبر', 'Rafiq').command?.trick,
          Trick.jump);
      expect(VoiceCommands.understand('رفيق سته', 'Rafiq').command?.trick,
          Trick.sit);
      expect(VoiceCommands.understand('رفيق تجدحرج', 'Rafiq').command?.trick,
          Trick.rollOver);
      expect(VoiceCommands.understand('رفيق ست', 'Rafiq').command?.trick,
          Trick.sit);
      expect(VoiceCommands.understand('رفيق ترينك', 'Rafiq').command?.intent,
          VoiceIntent.drink);
      expect(VoiceCommands.understand('رفيق كلين', 'Rafiq').command?.intent,
          VoiceIntent.bath);
    });
  });

  group('joke styles', () {
    test('sarcastic jokes come from their own bank', () async {
      final dir = await Directory.systemTemp.createTemp('jokelevel');
      final b = JokeBook(fileProvider: () async => File('${dir.path}/j.json'));
      await b.load();
      final s = b.nextFromBank(arabic: false, level: 'sarcastic');
      expect(sarcasticEnglish, contains(s));
      final k = b.nextFromBank(arabic: true, level: 'kids');
      expect(jokesArabic, contains(k));
      expect(
          b.aiInstruction(petName: 'Rafi', arabic: false, level: 'sarcastic'),
          contains('fourth wall'));
      expect(b.aiInstruction(petName: 'Rafi', arabic: false, level: 'kids'),
          contains('child-friendly'));
      await dir.delete(recursive: true);
    });
  });
}
