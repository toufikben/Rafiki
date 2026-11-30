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
    expect(source, contains('Timer(_hedge.patience'));
    expect(source, contains('_hedge.maybeShow('));
    expect(source, contains('cancelChat()'));
  });

  test('the timer is cancelled when the turn ends and on dispose', () {
    expect(source, contains('await done.future;\n    _hedgeTimer?.cancel();'));
    expect(source, contains('void dispose() {\n    _hedgeTimer?.cancel();'));
  });

  test('kids mode never shows a hedge', () {
    expect(source, contains('if (ref.read(kidsModeProvider).enabled) return;'));
  });
}
