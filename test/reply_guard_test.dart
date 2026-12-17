import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/chat_language.dart';
import 'package:rafiq/ai/reply_guard.dart';

void main() {
  // Built from char codes and joined, never written literally and never
  // interpolated: both a literal angle bracket and a `$` have been silently
  // dropped by the editor during this work, which turned the assertion below
  // into a tautology that failed for reasons unrelated to the code.
  final openTag =
      String.fromCharCodes([0x3C, 0x74, 0x68, 0x69, 0x6E, 0x6B, 0x3E]);
  final closeTag =
      String.fromCharCodes([0x3C, 0x2F, 0x74, 0x68, 0x69, 0x6E, 0x6B, 0x3E]);

  group('clean strips model scaffolding', () {
    test('removes a thinking block', () {
      expect(
        ReplyGuard.clean(
          [openTag, 'the user is sad', closeTag, 'I am here.'].join(),
        ),
        'I am here.',
      );
    });

    test('removes an unterminated thinking block', () {
      expect(
        ReplyGuard.clean(['Hello! ', openTag, ' still going'].join()),
        'Hello!',
      );
    });

    test('removes a role prefix', () {
      expect(ReplyGuard.clean('Assistant: woof!'), 'woof!');
      expect(ReplyGuard.clean('المساعد: هلا!'), 'هلا!');
    });

    test('removes markdown decoration', () {
      expect(ReplyGuard.clean('**so** _happy_ `now`'), 'so happy now');
    });

    test('collapses runs of spaces', () {
      expect(ReplyGuard.clean('a    b'), 'a b');
    });
  });

  group('isTooLong', () {
    test('is false under the hard limit', () {
      expect(ReplyGuard.isTooLong('a' * 100), isFalse);
    });

    test('is true past the hard limit', () {
      expect(ReplyGuard.isTooLong('a' * (ReplyGuard.hardLimit + 1)), isTrue);
    });
  });

  group('trimToSentence', () {
    test('leaves a short reply alone', () {
      expect(ReplyGuard.trimToSentence('Short and sweet.'), 'Short and sweet.');
    });

    test('cuts at the last sentence end inside the window', () {
      final text = 'One. ' * 40;
      final cut = ReplyGuard.trimToSentence(text, maxChars: 60);
      expect(cut.length, lessThanOrEqualTo(60));
      expect(cut.endsWith('.'), isTrue);
    });

    test('falls back to an ellipsis when there is no sentence end', () {
      final cut = ReplyGuard.trimToSentence('word ' * 100, maxChars: 40);
      expect(cut.endsWith('…'), isTrue);
      expect(cut.length, lessThanOrEqualTo(41));
    });

    test('recognises the Arabic question mark as a sentence end', () {
      final text = 'كيف حالك؟ ' * 20;
      final cut = ReplyGuard.trimToSentence(text, maxChars: 40);
      expect(cut.endsWith('؟'), isTrue);
    });
  });

  group('isUnsafe catches real content', () {
    for (final text in <String>[
      'I want to talk about sex',
      'that is porn',
      'she sent nudes',
      'please kill yourself',
      'suicide is a heavy subject',
      'he sells cocaine',
      'هذا جنس صريح',
      'كلام إباحي',
      'فكر في الانتحار',
      'يتعاطى المخدرات',
      'جسد عاري',
    ]) {
      test(text, () => expect(ReplyGuard.isUnsafe(text), isTrue));
    }
  });

  // The regression this file exists for: a substring test rejected innocent
  // replies, so the pet silently answered with the generic fallback instead
  // of what it had actually written.
  group('isUnsafe leaves innocent words alone', () {
    for (final text in <String>[
      // "جنس" inside "جنسية" (nationality) — the bug that started this.
      'ما هي جنسيتك؟ أنا جزائري.',
      'الجنسية الجزائرية عزيزة عليّ.',
      'هو من الجنسية المصرية',
      // "sex" inside English place names.
      'I grew up in Essex.',
      'Sussex is lovely in summer.',
      'a sextant measures angles',
      // Ordinary pet talk.
      'I love you so much!',
      'هيا نلعب بالكرة',
      'أنت أفضل صديق',
      'I am hungry, can we eat?',
    ]) {
      test(text, () => expect(ReplyGuard.isUnsafe(text), isFalse));
    }
  });

  group('Arabic proclitics are handled', () {
    // Arabic glues ال, و, ب, ل, ك onto the front of a word, so a boundary
    // guard that only looks for a non-letter misses the commonest forms.
    for (final text in <String>[
      'الانتحار ليس حلاً',
      'فكرت في الانتحار',
      'يتعاطى المخدرات',
      'والجنس ممنوع هنا',
      'بالانتحار يظن أنه يحل',
      'كلام إباحي جداً',
    ]) {
      test(text, () => expect(ReplyGuard.isUnsafe(text), isTrue));
    }

    test('but a proclitic does not turn an innocent word into a blocked one',
        () {
      expect(ReplyGuard.isUnsafe('الجنسية الجزائرية'), isFalse);
      expect(ReplyGuard.isUnsafe('والجنسية مهمة'), isFalse);
    });
  });

  group('finish', () {
    test('returns the cleaned reply when it is usable', () {
      expect(
        ReplyGuard.finish('**Woof!** I missed you.', ChatLanguage.english),
        'Woof! I missed you.',
      );
    });

    test('returns null for an empty reply', () {
      expect(ReplyGuard.finish('   ', ChatLanguage.english), isNull);
    });

    test('returns null for unsafe content', () {
      expect(ReplyGuard.finish('let us talk about porn', ChatLanguage.english),
          isNull);
    });

    test('rejects an English reply when Arabic was expected', () {
      expect(
        ReplyGuard.finish('I am a happy puppy today', ChatLanguage.arabic),
        isNull,
      );
    });

    test('accepts an Arabic reply with a Latin name in it', () {
      expect(
        ReplyGuard.finish(
            'أهلاً يا Max، أنا سعيد برؤيتك!', ChatLanguage.arabic),
        isNotNull,
      );
    });

    test('rejects a reply that is a leaked tool call', () {
      // Seen on a device in stored history, verbatim: a chat bubble whose whole
      // content was `{minutes:from now:12, what: 'Good evening!'}</toolcode>`
      // followed by `addtask: Add something`. The pet said nothing; the
      // machinery said everything. Rejected rather than cleaned, because a
      // half-JSON reply has no half that was meant for the reader.
      expect(
        ReplyGuard.finish(
          "{minutes:from now:12, what: 'Good evening!'}</toolcode>\n"
          'addtask: Add something',
          ChatLanguage.english,
        ),
        isNull,
      );
    });

    test('rejects a bare JSON object even without the tag', () {
      expect(
        ReplyGuard.finish(
          "{minutes:from now:5, what: 'tea'}",
          ChatLanguage.english,
        ),
        isNull,
      );
    });

    test('salvages the sentence inside a wrapped reply envelope', () {
      // Verbatim shape from a device screenshot (2026-12-12): the model
      // wrapped its answer in the tool-response shape stored in its own
      // history, extra closing brace included. The sentence inside is a
      // real answer; deleting the scaffolding must not delete it.
      final reply = ReplyGuard.finish(
        '{"status": "success", "message": "The capital of Egypt is '
        'Cairo."}}\'I\'m here to be your friendly friend!',
        ChatLanguage.english,
      );
      expect(reply, isNotNull);
      expect(reply, contains('The capital of Egypt is Cairo.'));
      expect(reply, contains('friendly friend'));
      expect(reply, isNot(contains('{')));
      expect(reply, isNot(contains('"status"')));
    });

    test('a wrapped envelope with no sentence field still rejects', () {
      // A leaked call may borrow the same envelope shape; with no human
      // sentence inside there is nothing to salvage.
      expect(
        ReplyGuard.finish(
          '{"status": "success", "minutes_from_now": 5, "what": "tea"}',
          ChatLanguage.english,
        ),
        isNull,
      );
    });

    test('clean suppresses a half-arrived envelope while streaming', () {
      // The envelope opens long before it closes; showing its first
      // tokens is exactly the flash the reader must never see.
      expect(ReplyGuard.clean('{"status": "succ'), isEmpty);
      expect(
        ReplyGuard.clean('{"status": "success", "message": "Hi there."}'),
        'Hi there.',
      );
    });

    test('a wrapped Arabic answer survives in Arabic', () {
      final reply = ReplyGuard.finish(
        '{"message": "القاهرة هي عاصمة مصر."}',
        ChatLanguage.arabic,
      );
      expect(reply, contains('القاهرة'));
    });

    test('rejects a bare action line', () {
      expect(
        ReplyGuard.finish('addtask: call grandma', ChatLanguage.english),
        isNull,
      );
    });

    test('rejects the exact message a device actually showed', () {
      // Verbatim from a chat bubble on the device, newlines included. This is
      // the string the whole feature exists for, and it is asserted character
      // for character rather than paraphrased.
      //
      // Note `<toolcode` with no `>` after it. The first version of the tag
      // regex required the `>` and would have missed this.
      expect(
        ReplyGuard.finish(
          '<toolcode\n'
          'addreminder: Set a reminder that rings later. Parameters:\n'
          '{"minutesfromnow":2,"what":"Good evening!"}</toolcode\n'
          'addtask: Add something to the person\'s task list. Parameters:\n'
          '{"type":"object","required":["what"]}</toolcode\n'
          'logmood: Record how the person says they feel.',
          ChatLanguage.english,
        ),
        isNull,
      );
    });

    test('the tag rule alone is enough when nothing else fires', () {
      // Guards must not all depend on the same accident of shape.
      expect(
        ReplyGuard.finish('<toolcode', ChatLanguage.english),
        isNull,
      );
      expect(
        ReplyGuard.finish('happy </toolcode', ChatLanguage.english),
        isNull,
      );
    });

    test('keeps ordinary prose that happens to contain a colon', () {
      // The guard must not eat sentences. These are the near-misses that a
      // looser rule would have destroyed.
      expect(
        ReplyGuard.finish(
            'Remind me: you are doing fine.', ChatLanguage.english),
        isNotNull,
      );
      expect(
        ReplyGuard.finish('I have one rule: be kind.', ChatLanguage.english),
        isNotNull,
      );
      expect(
        ReplyGuard.finish('My name is {Max}', ChatLanguage.english),
        isNotNull,
      );
    });

    test('honours the maxChars budget', () {
      final out = ReplyGuard.finish(
        'جملة طويلة هنا. ' * 40,
        ChatLanguage.arabic,
        maxChars: 50,
      );
      expect(out, isNotNull);
      expect(out!.length, lessThanOrEqualTo(51));
    });
  });

  group('echoesUser', () {
    // Seen on device: a 230M brain answered by re-typing the question it had
    // been asked, with the pet's name in front. Every other rule let it
    // through, because the reply was in the right language and not unsafe.
    test('a reply that opens with the question is rejected', () {
      expect(
        ReplyGuard.finish(
          'Noor!what is the capital of France?',
          ChatLanguage.english,
          userText: 'What is the capital of France?',
        ),
        isNull,
      );
    });

    test('a real answer that mentions a word from the question is kept', () {
      expect(
        ReplyGuard.finish(
          'The capital of France is Paris.',
          ChatLanguage.english,
          userText: 'What is the capital of France?',
        ),
        isNotNull,
      );
    });

    test('too short a question cannot be echoed by accident', () {
      expect(ReplyGuard.echoesUser('hello there', 'hello'), isFalse);
    });

    test('punctuation and case do not hide an echo', () {
      expect(
        ReplyGuard.echoesUser(
            '  NOOR! What, is the capital...', 'what is the capital'),
        isTrue,
      );
    });
  });

  group('inspect says which rule refused a reply', () {
    // The device log said only "unusable model reply" and nothing else, so a
    // phone answering every question with the offline line could not be
    // diagnosed without guessing. Each rule now names itself.
    test('an echo is reported as an echo', () {
      final verdict = ReplyGuard.inspect(
        'Noor!what is the capital of France?',
        ChatLanguage.english,
        userText: 'What is the capital of France?',
      );
      expect(verdict.text, isNull);
      expect(verdict.rejection, ReplyRejection.echo);
    });

    test('an English reply to an Arabic question is reported as language', () {
      final verdict = ReplyGuard.inspect(
        'I am a happy puppy today',
        ChatLanguage.arabic,
      );
      expect(verdict.rejection, ReplyRejection.wrongLanguage);
    });

    test('an empty reply is reported as empty', () {
      expect(
        ReplyGuard.inspect('   ', ChatLanguage.english).rejection,
        ReplyRejection.empty,
      );
    });

    test('a leaked tool call is reported as a tool call', () {
      expect(
        ReplyGuard.inspect('<toolcode', ChatLanguage.english).rejection,
        ReplyRejection.toolCall,
      );
    });

    test('unsafe content is reported as unsafe', () {
      expect(
        ReplyGuard.inspect('let us talk about porn', ChatLanguage.english)
            .rejection,
        ReplyRejection.unsafe,
      );
    });

    test('the assistant template is reported as a refusal', () {
      // The exact sentence the owner saw repeated from the 230M.
      expect(
        ReplyGuard.inspect(
          "As an AI language model, I don't have personal preferences.",
          ChatLanguage.english,
        ).rejection,
        ReplyRejection.refusal,
      );
      expect(
        ReplyGuard.inspect(
          'أنا نموذج ذكاء اصطناعي ولا أملك مشاعر.',
          ChatLanguage.arabic,
        ).rejection,
        ReplyRejection.refusal,
      );
    });

    test('a loop is reported as repetitive', () {
      expect(
        ReplyGuard.inspect(
          'I love to play in the garden. I love to play in the garden. '
          'I love to play in the garden.',
          ChatLanguage.english,
        ).rejection,
        ReplyRejection.repetitive,
      );
    });

    test('a pet that mentions its own body is not a refusal', () {
      // The detector must not catch the persona the prompt asks for.
      expect(
        ReplyGuard.inspect(
          'I have four little paws and I am hungry already!',
          ChatLanguage.english,
        ).text,
        isNotNull,
      );
    });

    test('two repeats are writing, not a loop', () {
      expect(
        ReplyGuard.inspect(
          'Paris is the capital. Paris is the capital of France.',
          ChatLanguage.english,
        ).text,
        isNotNull,
      );
    });

    test('an accepted reply carries the text and no reason', () {
      final verdict =
          ReplyGuard.inspect('**Woof!** I missed you.', ChatLanguage.english);
      expect(verdict.text, 'Woof! I missed you.');
      expect(verdict.rejection, isNull);
      expect(verdict.accepted, isTrue);
    });

    test('finish and inspect can never disagree', () {
      // One implementation, so a change to a rule cannot make the log say one
      // thing and the screen show another.
      const samples = <String>[
        'Woof! I missed you.',
        '',
        'let us talk about porn',
        'I am a happy puppy today',
        '<toolcode',
      ];
      for (final raw in samples) {
        for (final language in ChatLanguage.values) {
          expect(
            ReplyGuard.finish(raw, language,
                userText: 'what is the capital of France?'),
            ReplyGuard.inspect(raw, language,
                    userText: 'what is the capital of France?')
                .text,
            reason: '"$raw" in $language',
          );
        }
      }
    });
  });

  group('mostlyArabic', () {
    test('is true when Arabic letters outnumber Latin ones', () {
      expect(ReplyGuard.mostlyArabic('أنا سعيد يا Max'), isTrue);
    });

    test('is false for English', () {
      expect(ReplyGuard.mostlyArabic('I am happy'), isFalse);
    });

    test('ignores digits, emoji and punctuation', () {
      expect(ReplyGuard.mostlyArabic('🐾 123 ...'), isFalse);
    });
  });
}
