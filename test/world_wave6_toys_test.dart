import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/features/home/toys.dart';

/// `WD-07`: the ground toys.
///
/// The point of this item is not "there is a ball". It is that a cat, a dog and
/// a rabbit play for three different reasons, so each gets a toy that offers the
/// thing it actually finds interesting — and the toy answers a touch in the way
/// that thing would.
void main() {
  group('each species gets the toy it plays with', () {
    test('a dog gets a ball, a cat a string, a rabbit a box', () {
      expect(ToyBox.toyFor('dog'), ToyKind.ball);
      expect(ToyBox.toyFor('cat'), ToyKind.string);
      expect(ToyBox.toyFor('bunny'), ToyKind.box);
    });

    test('an unknown species falls back to the ball, not to nothing', () {
      // A saved pet from an older build must still have something to play with.
      expect(ToyBox.toyFor('ferret'), ToyKind.ball);
    });

    test('the room holds one toy, not a toy shop', () {
      for (final species in ['dog', 'cat', 'bunny']) {
        expect(ToyBox(kind: species).toys.length, 1);
      }
    });

    test('the box is the biggest thing on the floor', () {
      // A box a rabbit cannot fit inside is not a box.
      final box = ToyBox(kind: 'bunny').main!;
      final ball = ToyBox(kind: 'dog').main!;
      expect(box.radius, greaterThan(ball.radius));
    });
  });

  group('a ball behaves like a ball', () {
    test('a touch sends it away from the animal', () {
      final toys = ToyBox(kind: 'dog');
      final ball = toys.main!;
      toys.touch(ball.at - const Offset(40, 0));
      expect(ball.velocity.dx, greaterThan(0));
      expect(ball.isMoving, isTrue);
    });

    test('it rolls and slows down', () {
      final toys = ToyBox(kind: 'dog');
      final ball = toys.main!;
      toys.touch(ball.at - const Offset(40, 0), force: 1);
      final fast = ball.velocity.distance;
      for (var i = 0; i < 60; i++) {
        toys.step(1 / 60);
      }
      expect(ball.velocity.distance, lessThan(fast));
    });

    test('it eventually stops', () {
      final toys = ToyBox(kind: 'dog');
      toys.main!.velocity = const Offset(200, 0);
      for (var i = 0; i < 600; i++) {
        toys.step(1 / 60);
      }
      expect(toys.main!.isMoving, isFalse);
    });

    test('it bounces off the wall instead of leaving the room', () {
      final toys = ToyBox(kind: 'dog');
      final ball = toys.main!;
      ball.at = const Offset(ToyBox.worldWidth - 10, 200);
      ball.velocity = const Offset(400, 0);
      for (var i = 0; i < 120; i++) {
        toys.step(1 / 60);
      }
      expect(ball.at.dx, lessThanOrEqualTo(ToyBox.worldWidth));
      expect(ball.at.dx, greaterThan(0));
    });

    test('a ball never leaves the floor however hard it is hit', () {
      final toys = ToyBox(kind: 'dog');
      final ball = toys.main!;
      ball.velocity = const Offset(5000, 5000);
      for (var i = 0; i < 600; i++) {
        toys.step(1 / 60);
        expect(ball.at.dx, inInclusiveRange(0, ToyBox.worldWidth));
        expect(ball.at.dy, inInclusiveRange(0, ToyBox.worldHeight));
      }
    });
  });

  group('a string behaves like a string', () {
    test('it flicks rather than flying', () {
      final toys = ToyBox(kind: 'cat');
      final string = toys.main!;
      toys.touch(string.at - const Offset(40, 0));
      expect(string.isMoving, isTrue);
      // A string pulled by a paw moves at a fraction of a thrown ball.
      expect(string.velocity.distance, lessThan(80));
    });

    test('it settles almost at once', () {
      final toys = ToyBox(kind: 'cat');
      final string = toys.main!;
      toys.touch(string.at - const Offset(40, 0));
      for (var i = 0; i < 90; i++) {
        toys.step(1 / 60);
      }
      expect(string.isMoving, isFalse);
    });
  });

  group('a box behaves like a box', () {
    test('it does not move when touched', () {
      // The rabbit went into the box; the box did not go anywhere.
      final toys = ToyBox(kind: 'bunny');
      final box = toys.main!;
      final where = box.at;
      toys.touch(box.at - const Offset(20, 0));
      for (var i = 0; i < 120; i++) {
        toys.step(1 / 60);
      }
      expect(box.at, where);
      expect(box.isMoving, isFalse);
    });
  });

  group('interest', () {
    test('the animal is more interested when it is close', () {
      final toys = ToyBox(kind: 'dog');
      final near = toys.interestOf(toys.main!.at);
      final far = toys.interestOf(toys.main!.at + const Offset(300, 0));
      expect(near, greaterThan(far));
    });

    test('a toy just touched is the most interesting', () {
      // An animal that has just batted something wants to bat it again. This is
      // the opposite of a decay, and getting it backwards is what makes pet
      // games feel dead.
      final toys = ToyBox(kind: 'dog');
      final fresh = toys.interestOf(toys.main!.at);
      for (var i = 0; i < 120 * 60; i++) {
        toys.step(1 / 60);
      }
      final stale = toys.interestOf(toys.main!.at);
      expect(fresh, greaterThan(stale));
    });

    test('an abandoned toy is still a toy', () {
      final toys = ToyBox(kind: 'dog');
      for (var i = 0; i < 3600 * 60; i++) {
        toys.step(1 / 60);
      }
      // Not zero: a ball left alone all afternoon is still worth a look.
      expect(toys.interestOf(toys.main!.at), greaterThan(0));
    });

    test('reaching the box needs the animal to be at the box', () {
      final toys = ToyBox(kind: 'bunny');
      final box = toys.main!;
      expect(toys.isWithinReach(box.at), isTrue);
      // A ball is meant to be chased from a distance; a box is not.
      expect(toys.isWithinReach(box.at + const Offset(80, 0)), isFalse);
    });

    test('a ball can be reached from further away than a box', () {
      final ball = ToyBox(kind: 'dog');
      final box = ToyBox(kind: 'bunny');
      final probe = ball.main!.at + const Offset(35, 0);
      expect(ball.isWithinReach(probe), isTrue);
      expect(box.isWithinReach(box.main!.at + const Offset(35, 0)), isFalse);
    });
  });

  group('time is fed, never read', () {
    test('a zero or negative step does nothing', () {
      final toys = ToyBox(kind: 'dog');
      final ball = toys.main!;
      toys.touch(ball.at - const Offset(40, 0));
      final before = ball.at;
      toys.step(0);
      toys.step(-3);
      expect(ball.at, before);
    });
  });

  group('reset', () {
    test('puts the toy back where it started', () {
      final toys = ToyBox(kind: 'dog');
      toys.main!.at = const Offset(10, 10);
      toys.reset();
      expect(toys.main!.at, isNot(const Offset(10, 10)));
      expect(toys.toys.length, 1);
    });
  });

  group('WD-08 the room grows with the animal', () {
    test('a puppy\'s ball is smaller than a grown dog\'s', () {
      final puppy = ToyBox(kind: 'dog')..growTo(0);
      final adult = ToyBox(kind: 'dog')..growTo(1);
      expect(puppy.main!.radius, lessThan(adult.main!.radius));
    });

    test('a ball does not triple: a puppy and a dog share a ball', () {
      // A ball that scales linearly with the animal would look like a beach
      // ball by adulthood. It grows gently, because it is the same game.
      final puppy = ToyBox(kind: 'dog')..growTo(0);
      final adult = ToyBox(kind: 'dog')..growTo(1);
      expect(adult.main!.radius / puppy.main!.radius, lessThan(1.4));
      expect(adult.main!.radius / puppy.main!.radius, greaterThan(1.05));
    });

    test('a rabbit\'s box grows more than a dog\'s ball', () {
      // A rabbit outgrows its first box; a dog never outgrows a ball.
      double ratio(String species) {
        final young = ToyBox(kind: species)..growTo(0);
        final grown = ToyBox(kind: species)..growTo(1);
        return grown.main!.radius / young.main!.radius;
      }

      expect(ratio('bunny'), greaterThan(ratio('dog')));
    });

    test('growing is idempotent, so it can run every frame', () {
      final toys = ToyBox(kind: 'dog')..growTo(0.5);
      final once = toys.main!.radius;
      toys
        ..growTo(0.5)
        ..growTo(0.5)
        ..growTo(0.5);
      expect(toys.main!.radius, once);
    });

    test('growing does not move the toy or stop it', () {
      // Resizing a rolling ball must not teleport it back to the middle.
      final toys = ToyBox(kind: 'dog');
      toys.touch(toys.main!.at - const Offset(40, 0));
      final where = toys.main!.at;
      final speed = toys.main!.velocity;
      toys.growTo(0.9);
      expect(toys.main!.at, where);
      expect(toys.main!.velocity, speed);
    });

    test('growth is clamped, so a bad value cannot make the toy vanish', () {
      final toys = ToyBox(kind: 'bunny');
      toys.growTo(-5);
      final tiny = toys.main!.radius;
      toys.growTo(99);
      final huge = toys.main!.radius;
      expect(tiny, greaterThan(0));
      expect(huge, lessThan(40));
      expect(huge, greaterThan(tiny));
    });

    test('the screen feeds the pet\'s growth into the toy every frame', () {
      final home =
          File('lib/features/home/home_screen.dart').readAsStringSync();
      expect(home, contains('toys.growTo(_overallGrowthOf(pet))'));
    });
  });

  group('the toy is drawn', () {
    // Wave 5's lesson: a painter that is never painted is a painter nobody has
    // proved works. Each toy has different geometry, so each is painted.
    Picture paint(String species) {
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      ToyPainter.paintOn(canvas, ToyBox(kind: species), const Size(400, 700));
      return recorder.endRecording();
    }

    test('every species paints without throwing', () {
      expect(() => paint('dog'), returnsNormally);
      expect(() => paint('cat'), returnsNormally);
      expect(() => paint('bunny'), returnsNormally);
    });

    test('a moving ball still paints', () {
      final toys = ToyBox(kind: 'dog');
      toys.touch(toys.main!.at - const Offset(40, 0));
      final recorder = PictureRecorder();
      expect(
        () => ToyPainter.paintOn(Canvas(recorder), toys, const Size(400, 700)),
        returnsNormally,
      );
    });

    test('a degenerate viewport is skipped rather than throwing', () {
      for (final size in const [Size.zero, Size(1, 1), Size(0, 500)]) {
        final recorder = PictureRecorder();
        expect(
          () => ToyPainter.paintOn(Canvas(recorder), ToyBox(kind: 'dog'), size),
          returnsNormally,
        );
      }
    });

    test('a toy further back is drawn smaller', () {
      // Perspective: a ball at the back of the room cannot be the same size as
      // one at the front, or the floor has no depth. `dy` grows away from the
      // camera: 0 is the front of the floor, worldHeight is the back wall.
      const near = Offset(175, 0);
      const far = Offset(175, ToyBox.worldHeight);
      expect(ToyPainter.scaleAt(far), lessThan(ToyPainter.scaleAt(near)));
    });

    test('a toy further back is drawn higher up the screen', () {
      const near = Offset(175, 0);
      const far = Offset(175, ToyBox.worldHeight);
      const size = Size(400, 700);
      expect(
        ToyPainter.toViewport(far, size).dy,
        lessThan(ToyPainter.toViewport(near, size).dy),
      );
    });
  });

  group('the toy is actually wired to the app', () {
    final home = File('lib/features/home/home_screen.dart').readAsStringSync();

    test('the screen builds a toy box for the pet species', () {
      expect(home, contains('ToyBox(kind: pet.species)'));
    });

    test('the toy is stepped every frame', () {
      expect(home, contains('toys.step(dt)'));
    });

    test('the toy is painted on the floor', () {
      expect(home, contains('ToyPainter.paintOn(canvas, box, size)'));
      // A getter, not a captured value: the toy box is created on the first
      // simulation frame, after the first build.
      expect(home, contains('_ToyPainter(() => _toys'));
    });

    test('reaching the toy makes the animal play with it', () {
      expect(home, contains("_brain.react('play')"));
      expect(home, contains('toys.touch(here'));
    });

    test('one approach is one bat, not sixty a second', () {
      // The pet stands inside the reach for many frames; without the latch the
      // ball would be hit every frame and driven through the wall.
      expect(home, contains('_toyTouched'));
      expect(home, contains('} else if (!_toyTouched &&'));
    });

    test('the toy tick is disposed with the screen', () {
      expect(home, contains('_toyTick.dispose()'));
    });
  });
}
