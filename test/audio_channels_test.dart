import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `AT-02`: the three sound switches are independent, proven from the source.
///
/// Before this, `soundEnabled` was one flag and both paths checked it. A parent
/// turning off sound to escape a purr loop also lost the single bark they
/// wanted, and there was no way to have one without the other. `AUTISM.md`
/// names this as a sensory complaint worth fixing and says how to test it:
/// *"a test that reads `audio_service.dart` and asserts the one-shot path and
/// the body-loop path consult different flags."*
///
/// Reading the source rather than calling the service is deliberate. The
/// service talks to three `AudioPlayer` instances and a platform channel, and a
/// unit test cannot hear them; what it *can* prove is that the decision is made
/// against different fields, which is the actual defect. Whether the sound
/// comes out of the speaker is what the device pass is for.
void main() {
  final source = File('lib/services/audio_service.dart').readAsStringSync();

  /// The body of one static method, found by its signature.
  ///
  /// The opening brace is *not* the first `{` after the signature: a method
  /// with named parameters opens a brace for them first —
  /// `_playOneShot(String asset, {double volume = 0.85}) async {` — and brace
  /// matching from there returns the parameter list, which contains none of the
  /// gates the test is looking for. That made both "the paths consult different
  /// flags" tests fail against a file that was correct, which is its own lesson:
  /// a source-reading test has to parse the shape it claims to parse.
  String bodyOf(String signature) {
    final start = source.indexOf(signature);
    expect(start, isNot(-1), reason: 'the method $signature is gone');
    // The body opens after the parameter list closes, so look for the arrow or
    // brace that follows a `)` rather than any brace.
    final asyncBrace = source.indexOf(') async {', start);
    final plainBrace = source.indexOf(') {', start);
    final open = switch ((asyncBrace, plainBrace)) {
      (-1, -1) => -1,
      (-1, final int plain) => source.indexOf('{', plain),
      (final int async, -1) => source.indexOf('{', async),
      (final int async, final int plain) =>
        source.indexOf('{', async < plain ? async : plain),
    };
    expect(open, isNot(-1), reason: '$signature has no body');
    var depth = 0;
    for (var i = open; i < source.length; i++) {
      if (source[i] == '{') depth++;
      if (source[i] == '}') {
        depth--;
        if (depth == 0) return source.substring(open, i + 1);
      }
    }
    fail('unbalanced braces after $signature');
  }

  group('the flags exist and are separate', () {
    test('there is a cues flag and a body flag', () {
      expect(source.contains('_cuesEnabled'), isTrue);
      expect(source.contains('_bodyEnabled'), isTrue);
    });

    test('the master switch still silences both', () {
      // The blanket switch must not become a no-op when the channels are split:
      // a person who turns sound off expects silence, not a purr that survived
      // because it lives in a different field.
      final setter = bodyOf('static void setEnabled(bool value)');
      expect(setter.contains('_cuesEnabled = value'), isTrue);
      expect(setter.contains('_bodyEnabled = value'), isTrue);
    });

    test('the getters combine the master and the channel', () {
      expect(
          source.contains('cuesEnabled => _enabled && _cuesEnabled'), isTrue);
      expect(
          source.contains('bodyEnabled => _enabled && _bodyEnabled'), isTrue);
    });
  });

  group('the two paths consult different flags', () {
    test('the one-shot path asks about cues', () {
      final oneShot = bodyOf('static Future<void> _playOneShot(');
      expect(oneShot.contains('cuesEnabled'), isTrue,
          reason: 'the one-shot path does not consult the cues switch');
      expect(oneShot.contains('bodyEnabled'), isFalse,
          reason: 'the one-shot path is gated by the body switch — a bark '
              'would stop when the purr does, which is the defect');
    });

    test('the body-loop path asks about the body', () {
      final body = bodyOf('static Future<void> _startBodyLoop(');
      expect(body.contains('bodyEnabled'), isTrue,
          reason: 'the body loop does not consult the body switch');
      expect(body.contains('cuesEnabled'), isFalse,
          reason: 'the body loop is gated by the cues switch');
    });

    test('the body pan and volume follow the body, not the cues', () {
      for (final signature in [
        'static Future<void> setBodyPan(',
        'static Future<void> setBodyVolume(',
      ]) {
        final body = bodyOf(signature);
        expect(body.contains('bodyEnabled'), isTrue, reason: signature);
        expect(body.contains('cuesEnabled'), isFalse, reason: signature);
      }
    });
  });

  group('turning a channel off stops what it names', () {
    test('the cues switch stops the one-shots', () {
      final setter = bodyOf('static void setCuesEnabled(bool value)');
      expect(setter.contains('stopAll'), isTrue,
          reason: 'a bark already in flight keeps playing after cues are off');
    });

    test('the body switch stops only the loop', () {
      final setter = bodyOf('static void setBodyEnabled(bool value)');
      expect(setter.contains('_stopBodyLoop'), isTrue,
          reason: 'the loop keeps running after the body switch is off');
      expect(setter.contains('stopAll'), isFalse,
          reason: 'turning the drone off also cancelled a bark in flight');
    });

    test('stopping the loop leaves the cooldowns alone', () {
      // Resetting them would let the next one-shot stack immediately, which is
      // the opposite of what a person asking for less noise wants.
      final stop = bodyOf('static Future<void> _stopBodyLoop()');
      expect(stop.contains('_cooldowns.reset'), isFalse);
    });
  });

  group('no path still reads the master flag alone', () {
    test('every gate in the file is a channel, not the bare master', () {
      // The specific regression: a new sound path written as
      // `if (!_enabled)` would work with the master switch and silently ignore
      // both channels. `_enabled` is read only through the two getters.
      final gates = RegExp(r'if \(!_enabled[^)]*\)')
          .allMatches(source)
          .map((m) => m.group(0))
          .toList();
      expect(gates, isEmpty,
          reason: 'these gates ignore the split channels: $gates');
    });
  });
}
