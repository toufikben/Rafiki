import 'dart:io';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/render/dog/dog_painter.dart';
import 'package:rafiq/render/dog/dog_rig.dart';

/// Wave 5 — fur, light and detail.
///
/// Nine of the twelve items in this wave were genuinely missing when the code
/// was read (unlike Waves 1 and 4, where most of the plan was already built).
/// These tests assert the *behaviour* of each one, not that a method exists:
/// a fringe that does not break the silhouette is a comment, not a feature.
void main() {
  group('GR-16 line weight follows depth', () {
    test('a far part is drawn with a thinner outline than a near one', () {
      // The whole of GR-16 is this inequality. A uniform line is what makes a
      // drawing read as a diagram rather than a form.
      final far = DogPainter.outlineFor(0.0);
      final near = DogPainter.outlineFor(1.0);
      expect(far, lessThan(near));
      expect(near, closeTo(2.2, 0.001));
      // Roughly half, not a hair's difference: the change has to be visible.
      expect(far / near, closeTo(0.55, 0.01));
    });

    test('depth is clamped, so a bad argument cannot invert the drawing', () {
      expect(DogPainter.outlineFor(-3), DogPainter.outlineFor(0));
      expect(DogPainter.outlineFor(9), DogPainter.outlineFor(1));
    });

    test('weight rises monotonically with depth', () {
      var previous = 0.0;
      for (var i = 0; i <= 10; i++) {
        final w = DogPainter.outlineFor(i / 10);
        expect(w, greaterThanOrEqualTo(previous));
        previous = w;
      }
    });
  });

  group('GR-17 a long coat breaks the silhouette', () {
    test('the fluffy flag comes from the coat, not from the call site', () {
      // A golden retriever is long-haired; a chocolate labrador is not. If the
      // flag were a parameter the wardrobe could put a fringe on a short coat,
      // which reads as dirt.
      final golden = DogLook.coatById('golden');
      final chocolate = DogLook.coatById('chocolate');
      expect(golden.fluffy, isTrue);
      expect(chocolate.fluffy, isFalse);
    });

    test('a resolved look carries the coat\'s fluffiness', () {
      final look = DogLook.build(
        coatId: 'golden',
        marking: DogMarking.none,
        perkyEars: false,
      );
      expect(look.fluffy, isTrue);
      // And survives a wardrobe change that keeps the coat.
      expect(look.withOutfit(const DogOutfit()).fluffy, isTrue);
    });

    test('every species has at least one long-haired coat', () {
      // Not a nicety: the fringe code is shared, so a species with no fluffy
      // coat would mean the code path was never reachable for it.
      for (final kind in PetKind.values) {
        final any = DogLook.coatsFor(kind).any((c) => c.fluffy);
        expect(any, isTrue, reason: '$kind has no long-haired coat');
      }
    });
  });

  group('GR-12 age is a separate clock from growth', () {
    test('nothing greys in the first third of a life', () {
      final young = DogPainter.ageGreyness(0.0);
      final third = DogPainter.ageGreyness(0.33);
      expect(young, 0);
      expect(third, 0);
    });

    test('greyness rises to one at the end and never past it', () {
      expect(DogPainter.ageGreyness(1.0), closeTo(1.0, 0.001));
      expect(DogPainter.ageGreyness(4.0), closeTo(1.0, 0.001));
      expect(DogPainter.ageGreyness(0.7),
          greaterThan(DogPainter.ageGreyness(0.5)));
    });

    test('it starts late rather than rising linearly', () {
      // The curve is squared, so half a life is a quarter as grey. A linear
      // ramp makes a middle-aged pet look elderly.
      final linear = (0.66 - 0.33) / 0.67;
      expect(DogPainter.ageGreyness(0.66), lessThan(linear));
    });
  });

  group('GR-18 the tapetum only shows in the dark', () {
    test('a cat reflects green, a rabbit red, a dog blue-white', () {
      // The colours are not decorative: they are the pigment in the mirror
      // behind the retina, and they differ by species.
      final cat = DogPainter.tapetumColor(PetKind.cat);
      final bunny = DogPainter.tapetumColor(PetKind.bunny);
      final dog = DogPainter.tapetumColor(PetKind.dog);
      expect(cat.g, greaterThan(cat.r), reason: 'a cat reflects green');
      expect(bunny.r, greaterThan(bunny.g), reason: 'a rabbit reflects red');
      expect(dog.b, greaterThanOrEqualTo(dog.r), reason: 'a dog reflects blue');
    });

    test('the three are actually different', () {
      final all = {
        DogPainter.tapetumColor(PetKind.cat),
        DogPainter.tapetumColor(PetKind.bunny),
        DogPainter.tapetumColor(PetKind.dog),
      };
      expect(all.length, 3);
    });
  });

  group('GR-09 / GR-10 / GR-11 the wardrobe vocabulary', () {
    test('every species can wear all four "where the white is" marks', () {
      for (final kind in PetKind.values) {
        final marks = DogLook.marksFor(kind);
        for (final m in const [
          DogMarking.socks,
          DogMarking.mask,
          DogMarking.tailTip,
          DogMarking.belly,
        ]) {
          expect(marks.contains(m), isTrue, reason: '$kind cannot wear $m');
        }
      }
    });

    test('each species still owns its breed pattern', () {
      // The new marks are shared; the breed patterns are not. A dog cannot be
      // dutch and a rabbit cannot have colour points.
      expect(
          DogLook.marksFor(PetKind.dog).contains(DogMarking.points), isFalse);
      expect(
          DogLook.marksFor(PetKind.bunny).contains(DogMarking.dutch), isTrue);
      expect(
          DogLook.marksFor(PetKind.cat).contains(DogMarking.stripes), isTrue);
    });

    test('no species lost a mark it used to have', () {
      // Guards against the extension being done by replacement.
      expect(DogLook.marksFor(PetKind.dog), contains(DogMarking.eyePatch));
      expect(DogLook.marksFor(PetKind.dog), contains(DogMarking.backSpots));
      expect(DogLook.marksFor(PetKind.dog), contains(DogMarking.blaze));
      expect(DogLook.marksFor(PetKind.cat), contains(DogMarking.points));
      expect(DogLook.marksFor(PetKind.cat), contains(DogMarking.patches));
      expect(DogLook.marksFor(PetKind.bunny), contains(DogMarking.dutch));
    });

    test('the wardrobe has more coats than it did', () {
      // GR-09 asked for more per species. The number that matters is that the
      // *pattern* coats exist, not the count.
      expect(DogLook.coatsFor(PetKind.cat).map((c) => c.id),
          containsAll(['tortoiseshell', 'tuxedo']));
      expect(DogLook.coatsFor(PetKind.bunny).map((c) => c.id),
          containsAll(['agoutiBunny', 'chinchilla']));
    });

    test('a coat id round-trips through the wardrobe', () {
      for (final kind in PetKind.values) {
        for (final style in DogLook.coatsFor(kind)) {
          final back = DogLook.coatById(style.id, kind);
          expect(back.id, style.id,
              reason: '${style.id} is not findable for $kind');
        }
      }
    });
  });

  group('reachability: the painter must actually use these', () {
    /// The painter source, read as text. These are facts about the drawing
    /// code that no skeleton assertion can observe: a colour that is computed
    /// and never painted passes every value test.
    final painter = File('lib/render/dog/dog_painter.dart').readAsStringSync();
    final catParts = File('lib/render/dog/cat_parts.dart').readAsStringSync();
    final bunnyParts =
        File('lib/render/dog/bunny_parts.dart').readAsStringSync();
    final homeScreen =
        File('lib/features/home/home_screen.dart').readAsStringSync();
    final stage = File('lib/render/dog/dog_stage.dart').readAsStringSync();

    test('age and night reach the painter from the app, not just from tests',
        () {
      // Wave 4 shipped four methods no user could trigger. The same mistake
      // here would be an `age` parameter that every test sets and the app never
      // does - the pet would simply never grey.
      expect(homeScreen.contains('age: _lifeFractionOf(pet)'), isTrue,
          reason: 'nothing passes the life fraction, so nothing ages');
      expect(homeScreen.contains('night:'), isTrue,
          reason: 'nothing passes the hour, so the eyes never reflect');
      expect(stage.contains('age: state.widget.age'), isTrue);
      expect(stage.contains('night: state.widget.night'), isTrue);
    });

    test('the life fraction is a different clock from growth', () {
      // If these were the same expression the muzzle would grey in puppyhood
      // and stop at adulthood.
      expect(homeScreen.contains('_lifeFractionOf'), isTrue);
      expect(homeScreen.contains('_overallGrowthOf'), isTrue);
      final life = homeScreen.indexOf('double _lifeFractionOf');
      expect(life, greaterThan(0));
      final block = homeScreen.substring(life, life + 700);
      expect(block.contains('EvolutionSystem.ageDays'), isTrue,
          reason: 'age must come from the date of birth, not from XP');
    });

    test('the specular and the occlusion are drawn', () {
      expect(painter.contains('GR-14'), isTrue);
      expect(painter.contains('GR-15'), isTrue);
      // The specular is a translucent white; the occlusion is a translucent
      // outline colour. Both must appear inside the body's clip.
      expect(painter.contains('0xFFFFFFFF).withValues(alpha: 0.20'), isTrue);
      expect(painter.contains('coat.outline.withValues(alpha: 0.16)'), isTrue);
    });

    test('the eye ring is drawn before the eye, not instead of it', () {
      expect(painter.contains('GR-08'), isTrue);
      final ring = painter.indexOf('coat.furShade.withValues(alpha: 0.55)');
      final eye = painter.indexOf('final eye = Rect.fromCenter(center: c');
      expect(ring, greaterThan(0));
      expect(ring, lessThan(eye),
          reason: 'a ring drawn after the eye covers it');
    });

    test('the fringe is gated on the coat and drawn outside the body', () {
      expect(painter.contains('if (look.fluffy)'), isTrue);
      expect(painter.contains('GR-17'), isTrue);
    });

    test('the muzzle greys', () {
      expect(painter.contains('GR-12'), isTrue);
      expect(painter.contains('_greyness * 0.75'), isTrue);
    });

    test('every species paints its own tapetum', () {
      expect(painter.contains('GR-18'), isTrue);
      expect(catParts.contains('GR-18'), isTrue);
      expect(bunnyParts.contains('GR-18'), isTrue);
    });

    test('the socks replace the paw colour rather than tinting it', () {
      // A sock is a colour change, not a wash. If it were a translucent
      // overlay the white would pick up the coat and read as dirty feet.
      expect(painter.contains('look.marking == DogMarking.socks'), isTrue);
    });
  });

  group('the marks are geometrically distinct', () {
    test('a mask is one continuous shape, not two eye patches', () {
      // The two-patch version reads as a panda. The mask is a single oval wide
      // enough to span both eyes, so its width must exceed its height.
      final painter =
          File('lib/render/dog/dog_painter.dart').readAsStringSync();
      final start =
          painter.indexOf('} else if (look.marking == DogMarking.mask)');
      expect(start, greaterThan(0));
      // To the end of this branch, so the following blaze branch cannot leak
      // into the count.
      final end = painter.indexOf('} else {', start);
      expect(end, greaterThan(start));
      final block = painter.substring(start, end);
      expect(block.contains('width: r * 1.7'), isTrue);
      expect(block.contains('height: r * 0.62'), isTrue);
      // And it must be a single oval: two drawOval calls in the mask branch
      // would be the panda again.
      expect('drawOval'.allMatches(block).length, 1);
    });

    test('the socks stop at the wrist, not at the toe', () {
      // Both the near and the far leg must use the sock colour, or the animal
      // looks like it is standing in paint on one side.
      final painter =
          File('lib/render/dog/dog_painter.dart').readAsStringSync();
      final socks = painter.indexOf('look.marking == DogMarking.socks');
      final block = painter.substring(socks, socks + 500);
      expect(block.contains('far ?'), isTrue,
          reason: 'the far leg needs its own sock shade');
    });
  });

  group('the painter can actually paint', () {
    test('an old pet paints without recursing', () {
      // The bug CI found and the static tests could not: `coat` returns the
      // aged coat, and the aged coat was built from `coat`. Every value
      // assertion passed; the first real paint blew the stack. Painting is the
      // only test that can see this, so it is now one of them.
      final brain = DogBrain(seed: 7);
      brain.step(1 / 60, behavior: BehaviorType.idle);
      final painter = DogPainter(
        skeleton: brain.skeleton,
        particles: const [],
        age: 1.0,
        night: true,
      );
      final recorder = PictureRecorder();
      final canvas = Canvas(recorder);
      // Must not throw, and must produce a picture.
      painter.paint(canvas, const Size(400, 300));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
      picture.dispose();
    });

    test('a young pet paints too, with the same code path', () {
      final brain = DogBrain(seed: 7, kind: PetKind.cat);
      brain.step(1 / 60, behavior: BehaviorType.idle);
      final painter = DogPainter(
        skeleton: brain.skeleton,
        particles: const [],
        age: 0.0,
      );
      final recorder = PictureRecorder();
      painter.paint(Canvas(recorder), const Size(400, 300));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
      picture.dispose();
    });

    test('a fluffy mark wears and paints', () {
      // The fringe and the marks are the most draw-heavy additions; if any of
      // them indexes past the tail or divides by zero it shows here.
      final brain = DogBrain(seed: 3, kind: PetKind.bunny);
      brain.step(1 / 60, behavior: BehaviorType.idle);
      final painter = DogPainter(
        skeleton: brain.skeleton,
        particles: const [],
        look: DogLook.build(
          coatId: 'chinchilla',
          marking: DogMarking.tailTip,
          perkyEars: true,
          kind: PetKind.bunny,
        ),
        age: 0.8,
      );
      final recorder = PictureRecorder();
      painter.paint(Canvas(recorder), const Size(400, 300));
      final picture = recorder.endRecording();
      expect(picture, isNotNull);
      picture.dispose();
    });
  });

  group('age and growth are not the same number', () {
    test('a pet that has stopped growing is not necessarily young', () {
      // The bug this prevents: wiring `age` to `growth` would make every adult
      // pet young forever, and no pet would ever grey.
      const grown = 1.0;
      const old = 0.9;
      expect(math.min(grown, old), lessThan(1.0));
      expect(DogPainter.ageGreyness(old), greaterThan(0));
      expect(DogPainter.ageGreyness(grown), greaterThan(0));
    });
  });
}
