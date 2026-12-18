import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/pet_action.dart';

void main() {
  final now = DateTime(2026, 11, 10, 14, 30);

  group('add_reminder', () {
    test('anchors the time to now, not the epoch', () {
      final action = PetAction.parse(
        'add_reminder',
        {'minutes_from_now': 10, 'what': 'stretch'},
        now: now,
      );
      expect(action, isA<AddReminder>());
      expect((action! as AddReminder).at, DateTime(2026, 11, 10, 14, 40));
      expect((action as AddReminder).what, 'stretch');
    });

    test('accepts a numeric string for the minutes', () {
      final action = PetAction.parse(
        'add_reminder',
        {'minutes_from_now': '25', 'what': 'call mum'},
        now: now,
      );
      expect((action! as AddReminder).at, DateTime(2026, 11, 10, 14, 55));
    });

    test('rounds a double to whole minutes', () {
      final action = PetAction.parse(
        'add_reminder',
        {'minutes_from_now': 9.6, 'what': 'tea'},
        now: now,
      );
      expect((action! as AddReminder).at, DateTime(2026, 11, 10, 14, 40));
    });

    test('rejects a reminder in the past', () {
      expect(
        PetAction.parse(
          'add_reminder',
          {'minutes_from_now': 0, 'what': 'now'},
          now: now,
        ),
        isNull,
      );
      expect(
        PetAction.parse(
          'add_reminder',
          {'minutes_from_now': -5, 'what': 'yesterday'},
          now: now,
        ),
        isNull,
      );
    });

    test('rejects an absurd horizon', () {
      expect(
        PetAction.parse(
          'add_reminder',
          {'minutes_from_now': 60 * 24 * 400, 'what': 'next year'},
          now: now,
        ),
        isNull,
      );
    });

    test('rejects a missing or empty subject', () {
      expect(
        PetAction.parse('add_reminder', {'minutes_from_now': 5}, now: now),
        isNull,
      );
      expect(
        PetAction.parse(
          'add_reminder',
          {'minutes_from_now': 5, 'what': '   '},
          now: now,
        ),
        isNull,
      );
    });

    test('rejects a non-numeric time', () {
      expect(
        PetAction.parse(
          'add_reminder',
          {'minutes_from_now': 'later', 'what': 'x'},
          now: now,
        ),
        isNull,
      );
    });
  });

  group('add_task', () {
    test('keeps the person\'s own words', () {
      final action = PetAction.parse(
        'add_task',
        {'what': 'buy bread'},
        now: now,
      );
      expect((action! as AddTask).what, 'buy bread');
    });

    test('rejects an empty task', () {
      expect(PetAction.parse('add_task', {'what': ''}, now: now), isNull);
    });

    test('rejects an overlong task', () {
      expect(
        PetAction.parse('add_task', {'what': 'x' * 300}, now: now),
        isNull,
      );
    });
  });

  group('log_mood', () {
    test('accepts the documented range', () {
      for (var level = 0; level <= 4; level++) {
        final action = PetAction.parse('log_mood', {'level': level}, now: now);
        expect((action! as LogMood).level, level);
      }
    });

    test('rejects out-of-range levels', () {
      expect(PetAction.parse('log_mood', {'level': 5}, now: now), isNull);
      expect(PetAction.parse('log_mood', {'level': -1}, now: now), isNull);
    });
  });

  group('start_breathing', () {
    test('accepts 1 to 10 minutes', () {
      expect(
        (PetAction.parse('start_breathing', {'minutes': 5}, now: now)!
                as StartBreathing)
            .minutes,
        5,
      );
    });

    test('rejects 0 and 11', () {
      expect(
        PetAction.parse('start_breathing', {'minutes': 0}, now: now),
        isNull,
      );
      expect(
        PetAction.parse('start_breathing', {'minutes': 11}, now: now),
        isNull,
      );
    });
  });

  group('remember_fact', () {
    test('accepts a known kind', () {
      final action = PetAction.parse(
        'remember_fact',
        {'kind': 'likes', 'value': 'football'},
        now: now,
      );
      expect((action! as RememberFact).value, 'football');
    });

    test('rejects an invented kind', () {
      expect(
        PetAction.parse(
          'remember_fact',
          {'kind': 'favourite_colour', 'value': 'blue'},
          now: now,
        ),
        isNull,
      );
    });
  });

  group('change_behavior', () {
    test('accepts a behaviour the engine knows', () {
      final action = PetAction.parse(
        'change_behavior',
        {'behavior': 'playing'},
        now: now,
      );
      expect((action! as ChangeBehavior).behavior, 'playing');
    });

    test('rejects a behaviour the engine does not know', () {
      expect(
        PetAction.parse(
          'change_behavior',
          {'behavior': 'backflip'},
          now: now,
        ),
        isNull,
      );
    });
  });

  group('unknown and malformed input', () {
    test('an invented action name parses to null', () {
      expect(
          PetAction.parse('order_pizza', {'size': 'large'}, now: now), isNull);
    });

    test('an empty action name parses to null', () {
      expect(PetAction.parse('', {}, now: now), isNull);
    });

    test('missing arguments parse to null', () {
      expect(PetAction.parse('add_task', {}, now: now), isNull);
      expect(PetAction.parse('log_mood', {}, now: now), isNull);
    });
  });

  group('schemas stay in step with the parser', () {
    test('every schema name is one the parser handles', () {
      for (final name in PetAction.schemas.keys) {
        // A schema with no parser branch would be advertised and then
        // silently dropped, which is the worst of both.
        expect(
          PetAction.parse(name, _validArgsFor(name), now: now),
          isNotNull,
          reason: 'schema "$name" has no working parser branch',
        );
      }
    });

    test('every behaviour the parser accepts is in the schema description', () {
      for (final behavior in PetAction.knownBehaviors) {
        expect(PetAction.instruction, contains(behavior));
      }
      // The instruction is only half of what the model reads: the JSON schema
      // for the tool carries its own "One of:" list, and that list had dropped
      // `eating`, so the model could choose it only by luck.
      final schema = (PetAction.schemas['change_behavior']!['properties']
          as Map)['behavior']['description'] as String;
      for (final behavior in PetAction.knownBehaviors) {
        expect(schema, contains(behavior),
            reason: 'schema description is missing "$behavior"');
      }
    });

    test('the instruction names every action', () {
      for (final name in PetAction.schemas.keys) {
        expect(PetAction.instruction, contains(name));
      }
    });

    test('search_files needs a word, and its schema does not promise otherwise',
        () {
      // The schema description used to say "Empty to list", but the parser
      // rejects an empty query: a model following the description got
      // unknown_action. Either both agree that a word is required or the
      // description is wrong; it now says so.
      expect(
        PetAction.parse('search_files', {'query': ''}, now: now),
        isNull,
      );
      expect(
        PetAction.parse('search_files', {'query': '   '}, now: now),
        isNull,
      );
      expect(
        PetAction.parse('search_files', {'query': 'water bill'}, now: now),
        isNotNull,
      );
      final description = (PetAction.schemas['search_files']!['properties']
          as Map)['query']['description'] as String;
      expect(description.toLowerCase(), isNot(contains('empty to list')));
    });
  });

  group('describe', () {
    test('is localised both ways', () {
      expect(const AddTask('buy bread').describe(english: true),
          contains('buy bread'));
      expect(const AddTask('buy bread').describe(english: false),
          contains('buy bread'));
    });
  });
}

Map<String, dynamic> _validArgsFor(String name) => switch (name) {
      'add_reminder' => {'minutes_from_now': 5, 'what': 'x'},
      'add_task' => {'what': 'x'},
      'log_mood' => {'level': 2},
      'start_breathing' => {'minutes': 3},
      'remember_fact' => {'kind': 'likes', 'value': 'x'},
      'change_behavior' => {'behavior': 'idle'},
      'search_files' => {'query': 'water bill'},
      _ => <String, dynamic>{},
    };
