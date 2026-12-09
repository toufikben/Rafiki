// The breathing rhythm is pure arithmetic, and it drives what the pet's whole
// body does on a screen whose only job is to slow a person's breathing down.
// If the phase boundaries drift, the animation tells the person to hold when
// they should be inhaling — a small bug in code and a real one to somebody
// following it.
//
// The three patterns are the clinical shapes people actually use: 4-6 calming,
// 4-4-4-4 box, and 4-7-8 for sleep. Their exact numbers are the feature, so
// they are pinned here rather than left as magic numbers in the build.

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/wellbeing/breathing_screen.dart';

void main() {
  group('the patterns are the shapes people were taught', () {
    test('calm is 4 in, 6 out, no holds', () {
      expect(BreathPattern.calm.inhale, 4);
      expect(BreathPattern.calm.holdIn, 0);
      expect(BreathPattern.calm.exhale, 6);
      expect(BreathPattern.calm.holdOut, 0);
      expect(BreathPattern.calm.cycle, 10);
    });

    test('box is four equal sides', () {
      expect(BreathPattern.box.cycle, 16);
      for (final side in [
        BreathPattern.box.inhale,
        BreathPattern.box.holdIn,
        BreathPattern.box.exhale,
        BreathPattern.box.holdOut,
      ]) {
        expect(side, 4);
      }
    });

    test('4-7-8 keeps its long exhale, which is the point of it', () {
      expect(BreathPattern.sleep.inhale, 4);
      expect(BreathPattern.sleep.holdIn, 7);
      expect(BreathPattern.sleep.exhale, 8);
      expect(BreathPattern.sleep.cycle, 19);
      expect(
          BreathPattern.sleep.exhale, greaterThan(BreathPattern.sleep.inhale),
          reason: 'a longer exhale than inhale is what lowers the heart rate');
    });

    test('every pattern is offered, and has a distinct id', () {
      expect(BreathPattern.all.length, 3);
      final ids = BreathPattern.all.map((p) => p.id).toList();
      expect(ids.toSet().length, ids.length);
    });

    test('no pattern has a phase of zero length that is not a skip', () {
      // A zero-length hold is a skip (calm and 4-7-8 rely on it); a zero-length
      // inhale or exhale would divide by zero in `at()`.
      for (final p in BreathPattern.all) {
        expect(p.inhale, greaterThan(0), reason: '${p.id} inhale');
        expect(p.exhale, greaterThan(0), reason: '${p.id} exhale');
        expect(p.holdIn, greaterThanOrEqualTo(0), reason: '${p.id} holdIn');
        expect(p.holdOut, greaterThanOrEqualTo(0), reason: '${p.id} holdOut');
      }
    });
  });

  group('the phase boundaries are where the clock says they are', () {
    // Box breathing has a hold on each side, so it exercises all four phases.
    final box = BreathPattern.box;

    test('each phase begins and ends at its own second', () {
      expect(box.at(0).phase, BreathPhase.inhale);
      expect(box.at(3.9).phase, BreathPhase.inhale);
      expect(box.at(4).phase, BreathPhase.holdIn);
      expect(box.at(7.9).phase, BreathPhase.holdIn);
      expect(box.at(8).phase, BreathPhase.exhale);
      expect(box.at(11.9).phase, BreathPhase.exhale);
      expect(box.at(12).phase, BreathPhase.holdOut);
      expect(box.at(15.9).phase, BreathPhase.holdOut);
    });

    test('the next cycle starts exactly where the first did', () {
      // Exactly one cycle later, the phase must repeat. An off-by-one in the
      // modulus shows up here and nowhere else, because most of a cycle being
      // right is not the same as the cycle being right.
      for (final t in [0.0, 1.5, 3.9, 4.0, 7.9, 8.0, 15.9]) {
        expect(box.at(t).phase, box.at(t + box.cycle).phase,
            reason: 'phase differs one cycle after t=$t');
        expect(
            box.at(t).progress, closeTo(box.at(t + box.cycle).progress, 1e-9),
            reason: 'progress differs one cycle after t=$t');
      }
    });

    test('two cycles later is still the same phase', () {
      expect(box.at(2).phase, box.at(2 + 2 * box.cycle).phase);
    });

    test('fill rises through the inhale and falls through the exhale', () {
      // The drawing is a chest: it must fill while the person breathes in and
      // empty while they breathe out. A reversed curve would be actively
      // misleading, and the shape is not obvious from the numbers.
      expect(box.at(0).fill, closeTo(0, 1e-9),
          reason: 'lungs empty at the start');
      expect(box.at(1).fill, greaterThan(box.at(0.5).fill));
      expect(box.at(3).fill, greaterThan(box.at(1).fill));
      expect(box.at(4).fill, closeTo(1, 1e-9),
          reason: 'full at the top of the in-breath');
      expect(box.at(8).fill, closeTo(1, 1e-9),
          reason: 'still full at the end of the hold');
      expect(box.at(10).fill, lessThan(box.at(8.5).fill));
      expect(box.at(12).fill, closeTo(0, 1e-9), reason: 'empty at the bottom');
      expect(box.at(14).fill, closeTo(0, 1e-9),
          reason: 'still empty through the out-hold');
    });

    test('progress runs 0 to just under 1 inside each phase', () {
      for (final (start, end, phase) in [
        (0.0, 4.0, BreathPhase.inhale),
        (4.0, 8.0, BreathPhase.holdIn),
        (8.0, 12.0, BreathPhase.exhale),
        (12.0, 16.0, BreathPhase.holdOut),
      ]) {
        final atStart = box.at(start);
        expect(atStart.phase, phase);
        expect(atStart.progress, closeTo(0, 1e-9),
            reason: '$phase starts at 0');
        final mid = box.at((start + end) / 2);
        expect(mid.progress, closeTo(0.5, 1e-9),
            reason: '$phase halfway is 0.5');
        final justBefore = box.at(end - 1e-6);
        expect(justBefore.progress, lessThan(1.0));
        expect(justBefore.progress, greaterThan(0.99));
      }
    });

    test('a skipped phase is passed through, not stalled on', () {
      // 4-6 has no holds. At t=4 (the end of the inhale) it must already be
      // exhaling, with no zero-length phase in between.
      expect(BreathPattern.calm.at(4).phase, BreathPhase.exhale);
      expect(BreathPattern.calm.at(9.99).phase, BreathPhase.exhale);
      expect(BreathPattern.calm.at(10).phase, BreathPhase.inhale,
          reason: 'the next in-breath starts at the cycle boundary');
    });

    test('the 4-7-8 hold really is seven seconds long', () {
      final p = BreathPattern.sleep;
      expect(p.at(4).phase, BreathPhase.holdIn);
      expect(p.at(10.9).phase, BreathPhase.holdIn,
          reason: 'the hold ends at 11, not at 8');
      expect(p.at(11).phase, BreathPhase.exhale);
      expect(p.at(11).fill, closeTo(1, 1e-9));
    });

    test('t is taken modulo the cycle, so a long session cannot overflow it',
        () {
      // A breathing session runs for many cycles. `at()` must behave the same
      // at ten minutes as at an equivalent second, not accumulate error.
      // 600 s is 37.5 box cycles, so it lands mid-exhale, not at the start.
      const long = 600.0;
      final samePhase = long % box.cycle;
      expect(box.at(long).phase, box.at(samePhase).phase);
      expect(box.at(long).fill, closeTo(box.at(samePhase).fill, 1e-9));
      expect(box.at(long).phase, BreathPhase.exhale,
          reason: '600 s into a 16 s cycle is the exhale; if this becomes the '
              'inhale, at() has stopped wrapping correctly');
    });
  });
}
