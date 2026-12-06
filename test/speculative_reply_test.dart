import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/speculative_reply.dart';

/// `O-05`: prepare the deterministic fallback once and hold it, so a slow
/// model can be interrupted without a blank bubble and a failed model costs no
/// second computation. Time is injected — no test sleeps.
void main() {
  final start = DateTime(2026, 11, 29, 12);

  SpeculativeReply hedge({
    Duration patience = const Duration(milliseconds: 900),
  }) =>
      SpeculativeReply(patience: patience, now: () => start);

  test('prepared once, reused on failure', () {
    var produced = 0;
    final h = hedge();
    h.begin(() {
      produced++;
      return 'fallback';
    });
    expect(produced, 1);
    expect(h.takeForFailure(), 'fallback');
    expect(produced, 1);
  });

  test('nothing is shown before the patience window', () {
    final h = hedge();
    h.begin(() => 'fallback');
    expect(h.maybeShow(start), isNull);
    expect(h.wasShown, isFalse);
    expect(h.text, 'fallback');
  });

  test('after the patience window the complete answer is released', () {
    final h = hedge(patience: const Duration(seconds: 1));
    h.begin(() => 'fallback');
    expect(h.maybeShow(start), isNull);
    expect(h.maybeShow(start.add(const Duration(milliseconds: 999))), isNull);
    expect(h.maybeShow(start.add(const Duration(seconds: 1))), 'fallback');
    expect(h.wasShown, isTrue);
  });

  test('it is released only once per turn', () {
    final h = hedge();
    h.begin(() => 'fallback');
    expect(h.maybeShow(start.add(const Duration(seconds: 2))), 'fallback');
    expect(h.maybeShow(start.add(const Duration(seconds: 3))), isNull);
    expect(h.takeForFailure(), isNull);
  });

  test('a failed turn uses the hedge even before patience', () {
    final h = hedge();
    h.begin(() => 'fallback');
    expect(h.takeForFailure(), 'fallback');
    expect(h.maybeShow(start.add(const Duration(seconds: 2))), isNull);
  });

  test('clear starts a fresh turn with a new answer', () {
    final h = hedge();
    h.begin(() => 'first');
    h.clear();
    expect(h.text, isNull);
    h.begin(() => 'second');
    expect(h.maybeShow(start.add(const Duration(seconds: 1))), 'second');
  });

  test('a turn with no hedge shows nothing', () {
    final h = hedge();
    h.clear();
    expect(h.maybeShow(start.add(const Duration(seconds: 5))), isNull);
    expect(h.takeForFailure(), isNull);
  });

  // The device bug this pins: the default 900 ms window was shorter than the
  // first load of a real brain, so the canned fallback replaced answers the
  // model was still writing. A model turn must be allowed to take longer.
  test('a per-turn patience overrides the default window', () {
    final h = hedge();
    h.begin(
      () => 'fallback',
      patience: const Duration(seconds: 25),
    );
    expect(h.effectivePatience, const Duration(seconds: 25));
    expect(h.maybeShow(start.add(const Duration(seconds: 24))), isNull);
    expect(h.maybeShow(start.add(const Duration(seconds: 25))), 'fallback');
  });

  test('clear drops the override so the next turn uses the default', () {
    final h = hedge();
    h.begin(() => 'slow', patience: const Duration(seconds: 25));
    h.clear();
    expect(h.effectivePatience, const Duration(milliseconds: 900));
    h.begin(() => 'fast');
    expect(h.maybeShow(start.add(const Duration(seconds: 1))), 'fast');
  });
}
