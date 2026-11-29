import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/app_settings.dart';
import 'package:rafiq/render/dog/dog_brain.dart';

/// `PLAN_SCREENSHOTS_AR.md` §2.4: the `Work`/`Companion` mode.
///
/// The plan rejected four functional animals and proposed these two modes
/// instead — correctly, since four roles over three species is a twelve-cell
/// behaviour matrix and a second product. Then nobody built it. The rule it
/// has to satisfy is narrow: work mode stops the animal *starting* things, and
/// changes nothing about how it answers.
void main() {
  final source = File('lib/render/dog/dog_brain.dart').readAsStringSync();

  group('the flag', () {
    test('a fresh brain initiates', () {
      // Companion is the app's whole history and must remain the default: an
      // upgrade that silently muted everyone's pet would be a worse bug than
      // the one this feature fixes.
      expect(DogBrain().initiates, isTrue);
    });

    test('turning it off is a real assignment', () {
      final brain = DogBrain()..initiates = false;
      expect(brain.initiates, isFalse);
    });
  });

  group('the stored preference', () {
    test('a fresh settings row is companion mode', () {
      expect(AppSettings().companionMode, 'companion');
      expect(AppSettings().animalInitiates, isTrue);
    });

    test('work mode is stored as the string the brain reads', () {
      final settings = AppSettings()..companionMode = 'work';
      expect(settings.animalInitiates, isFalse);
    });

    test('an unrecognised value reads as companion, not as work', () {
      // The column is free text and a corrupt row must not silently mute the
      // animal. Anything that is not exactly `work` keeps the pet itself.
      final settings = AppSettings()..companionMode = 'WORK';
      expect(settings.animalInitiates, isTrue);
    });
  });

  group('asking to play is gated', () {
    test('the asksToPlay condition consults initiates', () {
      // Source-level because the branch is a four-condition roll inside a
      // 2700-line tick; reaching it from a test would mean simulating minutes
      // of boredom and hoping the random draw cooperates. What is asserted is
      // exactly the thing that can regress: the gate is in the condition.
      final at = source.indexOf('_profile.asksToPlay &&');
      expect(at, isNot(-1), reason: 'the asksToPlay branch is gone');

      // The condition runs to the opening brace of the body.
      var depth = 0;
      var end = -1;
      for (var i = at; i < source.length; i++) {
        final ch = source[i];
        if (ch == '(') depth++;
        if (ch == ')') depth--;
        if (ch == '{' && depth == 0) {
          end = i;
          break;
        }
      }
      expect(end, isNot(-1), reason: 'no body found for the branch');

      final condition = source.substring(at, end);
      expect(condition, contains('initiates'),
          reason: 'work mode must stop the animal asking to play');
    });
  });

  group('the chance barks are gated', () {
    /// The idle tick, which is the only place a bark can arrive without the
    /// person having done anything.
    ///
    /// There are six `_cues.add(DogCue.bark)` sites in this file and only two
    /// of them are chance: the other four are `bark()` on command,
    /// `runToGreet`, `alarmBark` and `react('play')` — all of which are the
    /// person asking. Asserting over all six would fail on correct code.
    ///
    /// The draw is inline in `step`, not a method of its own — the older note
    /// that called it `_chooseIdleAction` was naming a method that does not
    /// exist. The span used here runs from the idle gate to the end of the
    /// bark block, which is all the two chance sites live inside.
    String idleActionBlock() {
      // The draw used to start with a literal `final idle = _behavior ==
      // BehaviorType.idle`. The brain now schedules it with `_nextIdleAction`;
      // this early return is the same gate, and the two chance barks still live
      // after it, which is what the assertion checks.
      final start = source.indexOf('if (_nextIdleAction > 0) return;');
      expect(start, isNot(-1), reason: 'the idle gate is gone');
      final end = source.indexOf('perform(choice);', start);
      expect(end, isNot(-1), reason: 'the idle draw has no end');
      return source.substring(start, end);
    }

    test('both chance barks require spontaneousSounds and initiates', () {
      final block = idleActionBlock();
      final occurrences = <int>[];
      var from = 0;
      while (true) {
        final at = block.indexOf('_cues.add(DogCue.bark)', from);
        if (at < 0) break;
        occurrences.add(at);
        from = at + 1;
      }
      expect(occurrences, hasLength(2),
          reason: 'the two chance bark sites moved');

      for (final at in occurrences) {
        // Walk back to the enclosing `if (` and take its condition.
        final ifStart = block.lastIndexOf('if (', at);
        expect(ifStart, isNot(-1));

        var depth = 0;
        var end = -1;
        for (var i = ifStart; i < block.length; i++) {
          final ch = block[i];
          if (ch == '(') depth++;
          if (ch == ')') depth--;
          if (ch == '{' && depth == 0) {
            end = i;
            break;
          }
        }
        expect(end, isNot(-1));

        final condition = block.substring(ifStart, end);
        expect(condition, contains('spontaneousSounds'),
            reason: 'AT-05 gate lost at offset $at');
        expect(condition, contains('initiates'),
            reason: 'work mode gate missing at offset $at');
      }
    });

    test('a requested bark is not gated', () {
      // The counterpart that keeps the two rules apart: `bark()` is called by
      // the trick button, and a work-mode pet must still bark when asked or
      // the trick is broken.
      final at = source.indexOf('void bark({int times = 2})');
      expect(at, isNot(-1));
      final body = source.substring(at, source.indexOf('\n  }', at));
      expect(body, contains('_cues.add(DogCue.bark)'));
      expect(body, isNot(contains('initiates')));
    });
  });

  group('what work mode must not change', () {
    test('the idle gap is stretched, not the animal stopped', () {
      // A pet that never moves at all reads as a picture, and the reason to
      // keep it on screen while working is that it is alive. The factor is
      // asserted rather than the behaviour because the interval is random.
      //
      // Anchored on `plan.pace` because `_nextIdleAction =` appears twice in
      // the file and the first one is the constructor's seed.
      final at = source.indexOf('plan.pace');
      expect(at, isNot(-1), reason: 'the idle interval assignment moved');
      final lineStart = source.lastIndexOf('_nextIdleAction', at);
      final lineEnd = source.indexOf(';', at);
      final line = source.substring(lineStart, lineEnd);
      expect(line, contains('initiates'),
          reason: 'work mode must slow the idle timer');
      expect(line, contains('3.0'),
          reason: 'throttled by a factor, not silenced');
    });

    test('stillness is a separate setting and is untouched here', () {
      // The two are easy to conflate and must not be: work mode is "do not
      // distract me", stillness is "do not move". A user who wants the first
      // should not get the second.
      final brain = DogBrain()..initiates = false;
      expect(brain.stillBody, isFalse,
          reason: 'work mode alone does not freeze the body');
      expect(brain.motionScale, 1.0);
    });
  });
}
