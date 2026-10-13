@Tags(['preview'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_look.dart';
import 'package:rafiq/render/dog/dog_painter.dart';
import 'package:rafiq/render/dog/dog_rig.dart';

/// Renders the dog in each posture to `build/dog_preview/*.png` so the
/// drawing can be reviewed by eye. Run with:
/// `flutter test --tags preview test/dog_render_preview_test.dart`
void main() {
  Future<void> render(
    WidgetTester tester,
    String name,
    void Function(DogBrain brain) setup, {
    BehaviorType behavior = BehaviorType.idle,
    double speed = 0,
    double seconds = 2.0,
    DogLook look = DogLook.classic,
  }) async {
    final brain = DogBrain(seed: 3, kind: look.kind);
    setup(brain);
    final steps = (seconds * 60).round();
    for (var i = 0; i < steps; i++) {
      brain.step(1 / 60, behavior: behavior, speed: speed);
    }
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(
            key: key,
            child: Container(
              width: 300,
              height: 240,
              color: const Color(0xFF2B2A45),
              child: CustomPaint(
                painter: DogPainter(
                  skeleton: brain.skeleton,
                  particles: brain.particles.items,
                  look: look,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await tester.runAsync(() => boundary.toImage(pixelRatio: 2));
    final bytes =
        await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    final dir = Directory('build/dog_preview')..createSync(recursive: true);
    File('${dir.path}/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    expect(brain.skeleton.isFinite, isTrue);
  }

  testWidgets('render postures', (tester) async {
    await render(tester, '01_stand', (_) {}, seconds: 0.5);
    await render(tester, '02_walk', (_) {},
        behavior: BehaviorType.walking, speed: 55, seconds: 1.37);
    await render(tester, '03_trot', (_) {},
        behavior: BehaviorType.walking, speed: 110, seconds: 1.21);
    await render(tester, '04_gallop', (_) {},
        behavior: BehaviorType.running, speed: 200, seconds: 1.13);
    await render(tester, '05_sleep', (_) {},
        behavior: BehaviorType.sleeping, seconds: 3);
    await render(tester, '06_beg', (_) {},
        behavior: BehaviorType.begging, seconds: 2);
    await render(tester, '07_crouch', (_) {},
        behavior: BehaviorType.hiding, seconds: 2);
    await render(tester, '08_eat', (b) => b.react('feed'), seconds: 1.0);
    await render(tester, '09_look', (b) => b.lookAt(const Offset(80, -160), hold: 9),
        seconds: 1.5);
    await render(tester, '10_bliss', (b) {
      b.react('pet');
    }, seconds: 0.6);
    await render(tester, '11_play_bow', (b) => b.react('play'), seconds: 0.7);
    await render(tester, '12_dangle', (b) => b.pickUp(), seconds: 1.0);
    await render(tester, '13_scratch', (b) => b.perform(DogAction.scratch),
        seconds: 1.2);
    await render(tester, '14_drink', (b) => b.react('drink'), seconds: 1.0);
  });

  testWidgets('render cats and bunnies', (tester) async {
    void looking(DogBrain b) => b.lookAt(const Offset(80, -160), hold: 9);
    var i = 60;
    for (final kind in const [PetKind.cat, PetKind.bunny]) {
      final coats = DogLook.coatsFor(kind);
      for (var c = 0; c < coats.length; c++) {
        final look = DogLook.build(
          coatId: coats[c].id,
          marking: coats[c].marking ?? DogMarking.none,
          perkyEars: c.isEven,
          kind: kind,
        );
        await render(tester, '${i++}_${kind.name}_${coats[c].id}', looking,
            seconds: 1.2, look: look);
      }
      final look = DogLook.fromSeed(1, kind: kind);
      await render(tester, '${i++}_${kind.name}_walk', (_) {},
          behavior: BehaviorType.walking, speed: 55, seconds: 1.37, look: look);
      await render(tester, '${i++}_${kind.name}_run', (_) {},
          behavior: BehaviorType.running, speed: 160, seconds: 1.1, look: look);
      await render(tester, '${i++}_${kind.name}_sit', (b) => b.settle(DogPosture.sit),
          seconds: 2, look: look);
      await render(tester, '${i++}_${kind.name}_lie', (b) => b.settle(DogPosture.lie),
          seconds: 2, look: look);
      await render(tester, '${i++}_${kind.name}_sleep', (_) {},
          behavior: BehaviorType.sleeping, seconds: 3, look: look);
      await render(tester, '${i++}_${kind.name}_beg', (_) {},
          behavior: BehaviorType.begging, seconds: 2, look: look);
      await render(tester, '${i++}_${kind.name}_crouch', (_) {},
          behavior: BehaviorType.hiding, seconds: 2, look: look);
      await render(tester, '${i++}_${kind.name}_eat', (b) => b.react('feed'),
          seconds: 1.0, look: look);
      await render(tester, '${i++}_${kind.name}_hat', looking,
          seconds: 1.2,
          look: look.withOutfit(const DogOutfit(hat: DogHat.party, glasses: DogGlasses.round)));
    }
  });

  testWidgets('render looks and outfits', (tester) async {
    void looking(DogBrain b) => b.lookAt(const Offset(80, -160), hold: 9);
    var i = 20;
    for (final coat in DogLook.coats) {
      for (final mark in DogMarking.values) {
        if ((i + mark.index) % 2 == 1) continue;
        await render(
          tester,
          '${i++}_${coat.id}_${mark.name}',
          looking,
          seconds: 1.2,
          look: DogLook.build(
            coatId: coat.id,
            marking: mark,
            perkyEars: mark.index.isOdd,
          ),
        );
      }
    }
    const outfits = [
      DogOutfit(hat: DogHat.party, neck: DogNeckwear.bandana, collar: 1),
      DogOutfit(hat: DogHat.crown, glasses: DogGlasses.sunglasses, collar: 5),
      DogOutfit(hat: DogHat.beanie, neck: DogNeckwear.scarf, collar: 2),
      DogOutfit(hat: DogHat.cap, glasses: DogGlasses.round, neck: DogNeckwear.bowtie),
      DogOutfit(hat: DogHat.flower, collar: 4),
    ];
    for (final o in outfits) {
      await render(tester, '${i++}_outfit_${o.hat.name}', looking,
          seconds: 1.2, look: DogLook.classic.withOutfit(o));
      await render(tester, '${i++}_outfit_${o.hat.name}_side', (_) {},
          behavior: BehaviorType.walking, speed: 55, seconds: 1.37,
          look: DogLook.fromSeed(1234 + i, outfit: o));
    }
    // The jump, frame by frame: crouch, rise, peak, fall, land.
    for (final kind in PetKind.values) {
      for (final t in const [0.12, 0.3, 0.45, 0.6, 0.72]) {
        await render(tester, '${i++}_jump_${kind.name}_${(t * 100).round()}', (b) => b.perform(DogAction.jump),
            seconds: t, look: DogLook.fromSeed(77, kind: kind));
      }
    }
    // Roll-over and spin, frame by frame.
    for (final kind in PetKind.values) {
      for (final t in const [0.6, 0.85, 1.25, 1.85]) {
        await render(tester, '${i++}_roll_${kind.name}_${(t * 100).round()}', (b) {
          b.settle(DogPosture.lie, seconds: 6);
          b.perform(DogAction.rollOver);
        }, seconds: t, look: DogLook.fromSeed(77, kind: kind));
      }
      for (final t in const [0.5, 0.9, 1.3]) {
        await render(tester, '${i++}_spin_${kind.name}_${(t * 100).round()}', (b) => b.perform(DogAction.chaseTail),
            seconds: t, look: DogLook.fromSeed(77, kind: kind));
      }
    }
    // Every bed under every kind of pet, asleep.
    for (final bed in DogBed.values.skip(1)) {
      for (final kind in PetKind.values) {
        await render(tester, '${i++}_bed_${bed.name}_${kind.name}', (_) {},
            behavior: BehaviorType.sleeping,
            seconds: 2.5,
            look: DogLook.fromSeed(77, kind: kind).withOutfit(DogOutfit(bed: bed)));
      }
    }
  });
}
