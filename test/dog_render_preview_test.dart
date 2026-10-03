@Tags(['preview'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/dog/dog_brain.dart';
import 'package:rafiq/render/dog/dog_painter.dart';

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
  }) async {
    final brain = DogBrain(seed: 3);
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
}
