import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/dog/dog_brain.dart';

/// `AT-05`: no sound arrives without the child asking for it.
///
/// The defect this closes is narrow and real: `_chooseIdleAction` added
/// `DogCue.bark` on `_rng.nextDouble() < 0.5` when the pet was cheeky, and on
/// `< 0.2` when it was chasing its tail. Neither was triggered by anything the
/// child did. A bark out of nowhere, on a timer the child cannot see, at a
/// volume they cannot predict, is the app causing the incident it exists to
/// prevent — and no existing sound switch fixed it, because those gate whether
/// sound plays rather than when it fires unrequested.
void main() {
  final source = File('lib/render/dog/dog_brain.dart').readAsStringSync();

  group('the flag exists and defaults to on', () {
    test('a fresh brain allows spontaneous sound', () {
      // On by default: an animal announcing itself is what the app has always
      // done and is not a defect in itself. Kids mode is what turns it off.
      final brain = DogBrain();
      expect(brain.spontaneousSounds, isTrue);
    });

    test('turning it off is a real assignment, not a no-op', () {
      final brain = DogBrain()..spontaneousSounds = false;
      expect(brain.spontaneousSounds, isFalse);
    });
  });

  group('both random bark sites consult it', () {
    /// The text of the `if` block that contains [anchor], found by matching
    /// braces from the anchor's nearest preceding `if`.
    ///
    /// A fixed-size window was the first attempt and it failed: the comment
    /// explaining the gate is longer than the window, so a correctly gated bark
    /// read as ungated. Matching braces is what the code actually means.
    String enclosingBlock(String anchor) {
      final at = source.indexOf(anchor);
      expect(at, isNot(-1), reason: 'anchor not found: $anchor');
      // Walk back to the `if` that opens the block.
      var start = source.lastIndexOf('if (', at);
      expect(start, isNot(-1), reason: 'no if before $anchor');
      var depth = 0;
      var opened = false;
      for (var i = start; i < source.length; i++) {
        final ch = source[i];
        if (ch == '(') depth++;
        if (ch == ')') depth--;
        if (ch == '{' && depth == 0) {
          opened = true;
          start = i;
          break;
        }
      }
      expect(opened, isTrue, reason: 'no block after the if for $anchor');
      depth = 0;
      for (var i = start; i < source.length; i++) {
        if (source[i] == '{') depth++;
        if (source[i] == '}') {
          depth--;
          if (depth == 0) return source.substring(start, i + 1);
        }
      }
      fail('unbalanced braces after $anchor');
    }

    test('the cheeky wiggle bark is gated', () {
      final block = enclosingBlock("personality == 'cheeky'");
      expect(
        block.contains('spontaneousSounds'),
        isTrue,
        reason: 'the cheeky bark fires on chance with no gate, so a child with '
            'sound sensitivity gets a noise out of nowhere',
      );
    });

    test('the tail-chase bark is gated', () {
      // Anchored on the bark itself, not on `chaseTail`: that word appears
      // earlier in a cat-only branch that has no bark in it at all.
      final block = enclosingBlock('_rng.nextDouble() < 0.2');
      expect(block.contains('spontaneousSounds'), isTrue);
      expect(block.contains('DogCue.bark'), isTrue,
          reason: 'the anchored block is not the one with the bark');
    });

    test('every random bark is inside a gated block', () {
      // Written as a scan rather than two named sites, so a third random bark
      // added later has to be gated too or this fails.
      final randomBarks = RegExp(
        r'_rng\.nextDouble\(\)[^;]{0,200}?DogCue\.bark',
        dotAll: true,
      ).allMatches(source);
      for (final match in randomBarks) {
        final window = match.group(0)!;
        expect(
          window.contains('spontaneousSounds'),
          isTrue,
          reason: 'this bark fires on chance with no gate:\n$window',
        );
      }
    });
  });

  group('what the child asks for is not affected', () {
    // These two sites are in the home screen, not the brain: the trick button
    // and the whistle handler both live there. Reading the wrong file would
    // make `indexOf` return -1 and the test fail for the wrong reason.
    final home = File('lib/features/home/home_screen.dart').readAsStringSync();

    test('the trick-button bark is not gated', () {
      // `AT-05` is about *unrequested* sound. Gating the bark that follows a
      // button press would break the feature the sound exists for, and would
      // make the switch indistinguishable from the master sound switch.
      final speak = home.indexOf('case Trick.speak:');
      expect(speak, isNot(-1));
      final window = home.substring(speak, speak + 120);
      expect(window.contains('bark()'), isTrue);
      expect(
        window.contains('spontaneousSounds'),
        isFalse,
        reason: 'the trick bark is now gated, so asking for a bark gives '
            'nothing',
      );
    });

    test('the whistle bark is not gated', () {
      // Same reasoning: a child who whistled asked for it.
      final whistle = home.indexOf('case CallKind.whistle:');
      expect(whistle, isNot(-1));
      final window = home.substring(whistle, whistle + 320);
      expect(window.contains('bark()'), isTrue);
      expect(window.contains('spontaneousSounds'), isFalse);
    });
  });

  group('the setting reaches the brain', () {
    test('the home screen applies it from the saved row', () {
      // A switch that saves a preference nobody reads is the defect this whole
      // family of work exists to fix, and it has now happened twice. The check
      // is on the source because the assignment happens in an async settings
      // load that a widget test cannot easily reach.
      final home = File('lib/features/home/home_screen.dart').readAsStringSync();
      expect(
        home.contains('_brain.spontaneousSounds = s.spontaneousSounds'),
        isTrue,
        reason: 'the switch saves and nothing reads it',
      );
    });

    test('the settings screen renders it', () {
      final settings =
          File('lib/features/settings/settings_screen.dart').readAsStringSync();
      expect(settings.contains('soundSpontaneous'), isTrue);
      expect(settings.contains('spontaneousSounds = v'), isTrue);
    });
  });
}
