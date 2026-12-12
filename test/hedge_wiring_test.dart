import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `O-05` wiring guard. The hedge primitive had tests of its own while nothing
/// called it; these assertions fail if the call site is removed or if the
/// timer is left to fire after the turn ends.
void main() {
  final source = File('lib/features/chat/chat_screen.dart').readAsStringSync();

  test('the hedge is prepared before the model is asked', () {
    final begin = source.indexOf('_hedge.begin(');
    final stream = source.indexOf('_reply = ai');
    expect(begin, greaterThan(0));
    expect(stream, greaterThan(begin));
    expect(source, contains('ChatFallbackPolicy.respond('));
  });

  test('the hedge is shown only after the patience window', () {
    // Read from the object, not a literal duration: a real brain needs a
    // window long enough to cover its first model load, so the call site now
    // arms the timer from `effectivePatience` (the per-turn value `begin` was
    // given). The invariant that matters is unchanged — the timer is armed
    // from the hedge's own patience, never a hard-coded instant.
    expect(source, contains('Timer(_hedge.effectivePatience'));
    expect(source, contains('_hedge.maybeShow('));
    expect(source, contains('cancelChat()'));
  });

  test('a real brain waits longer than the no-model default', () {
    // The device bug this pins: a 900 ms window cancelled generations the
    // model was still writing, so every answer looked canned.
    expect(source, contains('patience: ai.localModelAvailable || _brainReady'));
    expect(source, contains('ai.localChat.firstTokenPatience'));
    // The window itself is sized by the active brain's tier in the service
    // (light 25 s / smart 90 s / genius 150 s): a flat 25 s cancelled 1.2B
    // turns whose session open alone took ~15 s on device (2026-12-12).
    final service = File('lib/ai/local_chat_service.dart').readAsStringSync();
    expect(service, contains('Duration get firstTokenPatience'));
    expect(service, contains('const Duration(seconds: 90)'));
    expect(service, contains('const Duration(seconds: 150)'));
  });

  test('the timer is cancelled when the turn ends and on dispose', () {
    expect(source, contains('await done.future;\n    _hedgeTimer?.cancel();'));
    expect(source, contains('void dispose() {\n    _hedgeTimer?.cancel();'));
  });

  test('kids mode never shows a hedge', () {
    expect(source, contains('if (ref.read(kidsModeProvider).enabled) return;'));
  });
}
