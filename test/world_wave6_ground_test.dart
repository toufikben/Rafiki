import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/ground_trail.dart';

/// Wave 6, world half — `WD-02` fading footprints and `WD-04` the warm patch
/// left by a sleeping body.
///
/// Both are pure state, so they are tested as state: what the floor remembers,
/// how fast it forgets, and what it must never do (a floor that fills while the
/// animal stands still is not a track, it is a smudge).
void main() {
  group('WD-02 footprints', () {
    test('a print is laid only after a stride, not every frame', () {
      final trail = GroundTrail();
      var laid = 0;
      // Walk 200 units in 2-unit increments: standing still for most of it.
      for (var i = 0; i <= 100; i++) {
        if (trail.stepPaw(Offset(i * 2, 0))) laid++;
      }
      // 200 units at a 26-unit stride is about eight prints, not a hundred.
      expect(laid, greaterThan(3));
      expect(laid, lessThan(12), reason: 'a print per frame is a smear');
      expect(trail.prints.length, laid);
    });

    test('standing still lays nothing at all', () {
      final trail = GroundTrail();
      expect(trail.stepPaw(const Offset(10, 10)), isTrue);
      for (var i = 0; i < 300; i++) {
        expect(trail.stepPaw(const Offset(10, 10)), isFalse);
      }
      expect(trail.prints.length, 1);
    });

    test('a bigger animal takes a longer stride', () {
      expect(
          GroundTrail.strideFor(1.4), greaterThan(GroundTrail.strideFor(1.0)));
      expect(GroundTrail.strideFor(0.7), lessThan(GroundTrail.strideFor(1.0)));
    });

    test('prints fade and then vanish', () {
      final trail = GroundTrail(printLife: 10);
      trail.stepPaw(const Offset(0, 0));
      final print = trail.prints.single;
      expect(trail.opacityOf(print), closeTo(1.0, 0.001));
      trail.step(5);
      final half = trail.opacityOf(trail.prints.single);
      expect(half, lessThan(1.0));
      expect(half, greaterThan(0.0));
      trail.step(6);
      expect(trail.prints, isEmpty, reason: 'a print past its life must go');
    });

    test('the fade eases out rather than dissolving linearly', () {
      final trail = GroundTrail(printLife: 10);
      trail.stepPaw(const Offset(0, 0));
      trail.step(5);
      // Linear at the halfway point would be 0.5; squared is 0.25. A crisp
      // print that goes quickly is dust settling over a track.
      expect(trail.opacityOf(trail.prints.single), closeTo(0.25, 0.02));
    });

    test('the floor keeps a bounded number of prints', () {
      final trail = GroundTrail(maxPrints: 5, printLife: 1000);
      for (var i = 0; i < 40; i++) {
        trail.stepPaw(Offset(i * 30, 0));
      }
      expect(trail.prints.length, 5);
      // And they are the newest five, not the oldest.
      expect(trail.prints.last.paw.dx, closeTo(39 * 30, 0.01));
    });

    test('a print remembers which way the animal was going', () {
      final trail = GroundTrail();
      trail.stepPaw(const Offset(0, 0), facing: -1);
      trail.stepPaw(const Offset(40, 0), facing: 1);
      expect(trail.prints.first.facing, -1);
      expect(trail.prints.last.facing, 1);
    });

    test('clear empties the floor', () {
      final trail = GroundTrail();
      trail.stepPaw(const Offset(0, 0));
      trail.settleToSleep(const Offset(50, 50));
      trail.clear();
      expect(trail.prints, isEmpty);
      expect(trail.sleepSpot, isNull);
    });
  });

  group('WD-04 the warm patch', () {
    test('sleeping leaves a patch where the body lay', () {
      final trail = GroundTrail();
      trail.settleToSleep(const Offset(120, 80));
      final spot = trail.sleepSpot;
      expect(spot, isNotNull);
      expect(spot!.at, const Offset(120, 80));
    });

    test('the patch is longer than it is wide', () {
      // A round patch reads as a puddle. A sleeping animal is longer than it
      // is tall.
      final trail = GroundTrail();
      trail.settleToSleep(const Offset(0, 0), size: 46);
      final r = trail.sleepSpot!.rect;
      expect(r.width, greaterThan(r.height));
    });

    test('a bigger animal leaves a bigger patch', () {
      final small = GroundTrail()..settleToSleep(Offset.zero, size: 32);
      final big = GroundTrail()..settleToSleep(Offset.zero, size: 74);
      expect(
          big.sleepSpot!.rect.width, greaterThan(small.sleepSpot!.rect.width));
    });

    test('the patch outlives a footprint by far', () {
      // Prints are seconds; a warm patch is minutes. If they were the same the
      // patch would be a footprint and the detail would be lost.
      final trail = GroundTrail(printLife: 11);
      trail.stepPaw(const Offset(0, 0));
      trail.settleToSleep(const Offset(0, 0));
      trail.step(30);
      expect(trail.prints, isEmpty, reason: 'prints go in seconds');
      expect(trail.sleepSpot, isNotNull, reason: 'the patch is still warm');
    });

    test('the patch cools and eventually goes', () {
      final trail = GroundTrail();
      trail.settleToSleep(Offset.zero);
      final life = trail.sleepSpot!.life;
      expect(trail.warmthOf(trail.sleepSpot!), closeTo(1.0, 0.001));
      trail.step(life / 2);
      final half = trail.warmthOf(trail.sleepSpot!);
      expect(half, lessThan(1.0));
      expect(half, greaterThan(0.0));
      trail.step(life);
      expect(trail.sleepSpot, isNull,
          reason: 'a patch that never cools is a stain');
    });

    test('there is only ever one patch', () {
      // An animal has one sleeping place at a time. Two patches say it slept
      // in two places, which is a different claim.
      final trail = GroundTrail();
      trail.settleToSleep(const Offset(10, 10));
      trail.settleToSleep(const Offset(200, 10));
      expect(trail.sleepSpot!.at, const Offset(200, 10));
    });

    test('waking does not erase the patch', () {
      // The whole point of WD-04: you can tell the pet was here after it left.
      final trail = GroundTrail();
      trail.settleToSleep(const Offset(30, 30));
      trail.wokeUp();
      expect(trail.sleepSpot, isNotNull);
    });

    test('lying down does not leave a footprint', () {
      // Settling is not a step. If it laid one, every nap would start with a
      // print under the cushion.
      final trail = GroundTrail();
      trail.stepPaw(const Offset(0, 0));
      final before = trail.prints.length;
      trail.settleToSleep(const Offset(100, 0));
      expect(trail.prints.length, before);
      // And standing up again must not print at the old position.
      expect(trail.stepPaw(const Offset(10, 0)), isTrue);
    });

    test('the patch drifts rather than sitting perfectly still', () {
      final trail = GroundTrail();
      trail.settleToSleep(Offset.zero);
      final a = trail.sleepSpot!.driftAt(0);
      final b = trail.sleepSpot!.driftAt(4);
      expect(a, isNot(closeTo(b, 0.001)));
    });
  });

  group('time is fed, never read', () {
    test('a negative or zero step does nothing', () {
      final trail = GroundTrail();
      trail.stepPaw(const Offset(0, 0));
      trail.settleToSleep(Offset.zero);
      trail.step(0);
      trail.step(-5);
      expect(trail.prints.length, 1);
      expect(trail.sleepSpot, isNotNull);
      expect(trail.prints.single.age, 0);
    });
  });

  group('the floor actually draws', () {
    // Wave 5's bug: a painter that threw on its first real paint while every
    // value-level test passed. So paint it here, for real, into a recorder.
    Picture paintTrail(GroundTrail trail) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      GroundTrailPainter.paintOn(canvas, trail);
      return recorder.endRecording();
    }

    test('an empty floor paints nothing and does not throw', () {
      final pic = paintTrail(GroundTrail());
      expect(pic, isNotNull);
    });

    test('a trail of prints and a patch paints without throwing', () {
      final trail = GroundTrail();
      for (var i = 0; i < 8; i++) {
        trail.stepPaw(Offset(i * 30.0, 400), facing: i.isEven ? 1 : -1);
      }
      trail.settleToSleep(const Offset(160, 420), size: 70);
      expect(() => paintTrail(trail), returnsNormally);
    });

    test('a fully faded floor paints nothing but still does not throw', () {
      final trail = GroundTrail(printLife: 2);
      trail.stepPaw(const Offset(10, 10));
      trail.settleToSleep(const Offset(10, 10));
      trail.step(600);
      expect(trail.prints, isEmpty);
      expect(trail.sleepSpot, isNull);
      expect(() => paintTrail(trail), returnsNormally);
    });

    test('a zero-size patch is skipped rather than painted as a dot', () {
      // A degenerate oval throws nothing, but it would flash a dot on the floor.
      final trail = GroundTrail();
      trail.settleToSleep(Offset.zero, size: 0);
      expect(trail.sleepSpot!.rect.width, lessThan(2));
      expect(() => paintTrail(trail), returnsNormally);
    });
  });

  group('the floor is actually wired to the pet', () {
    // Wave 4 shipped four APIs nothing called and Wave 5 shipped one that threw
    // when painted, both invisible to value-level tests. So: the screen must
    // actually drive this model, and the floor must actually draw it.
    final source = File(
      'lib/features/home/home_screen.dart',
    ).readAsStringSync();

    test('the screen advances the trail every frame', () {
      expect(source, contains('_stepFloor(dt, pet)'));
      expect(source, contains('_trail.step(dt)'));
    });

    test('the feet position comes from the layout the pet is drawn from', () {
      // The prints must be laid where the animal is drawn, from the same
      // layout object, or they drift off it.
      expect(source, contains('FlatPetLayout('));
      expect(source, contains('layout.feet'));
    });

    test('lying down leaves a patch and waking keeps it', () {
      expect(source, contains('_trail.settleToSleep('));
      expect(source, contains('_trail.wokeUp()'));
    });

    test('the floor paints the prints and the patch', () {
      expect(source, contains('_paintTrail(canvas)'));
      expect(source, contains('GroundTrailPainter.paintOn(canvas, trail)'));
      expect(source, contains('trail: _trail'));
    });

    test('the floor is handed the trail and a repaint clock', () {
      expect(source, contains('trail: _trail'));
      expect(source, contains('repaint: _trailTick'));
      expect(source, contains('super.repaint'));
    });

    test('a still floor does not cost a frame', () {
      // The tick only fires while something is still visible.
      expect(
        source,
        contains('_trail.prints.isNotEmpty || _trail.sleepSpot != null'),
      );
    });
  });
}
