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

/// Renders the animal alone, on transparency, for the store images.
///
/// Only the drawing is produced here. The moment text is involved this is the
/// wrong tool: the test binding has no real font and every glyph comes out as a
/// hollow box, which is how the first attempt at the feature graphic came back
/// covered in tofu. Words are composited afterwards from a font that actually
/// exists on the machine.
///
/// Screenshots are still captured on a device. A rendered "screenshot" would be
/// a picture of something the app does not look like.
///
/// Run with:
/// `flutter test --tags preview test/store_asset_render_test.dart`
void main() {
  Future<void> write(
    WidgetTester tester,
    String name,
    Widget child, {
    required Size size,
    double pixelRatio = 3,
  }) async {
    // The binding's default surface is 800x600 and silently clips a
    // `RepaintBoundary` to it, which produced 800x600 files for a 1024x500
    // graphic. The view has to be resized before the widget is pumped.
    tester.view.physicalSize = size * pixelRatio;
    tester.view.devicePixelRatio = pixelRatio;
    addTearDown(tester.view.reset);

    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: RepaintBoundary(key: key, child: child),
        ),
      ),
    );
    await tester.pump();
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image =
        await tester.runAsync(() => boundary.toImage(pixelRatio: pixelRatio));
    final bytes = await tester
        .runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    final dir = Directory('build/store_assets')..createSync(recursive: true);
    File('${dir.path}/$name.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
  }

  /// One settled animal, drawn at [size], with a soft floor shadow.
  Widget pet({
    required double size,
    PetKind kind = PetKind.dog,
    BehaviorType behavior = BehaviorType.idle,
    String? coatId,
    double seconds = 1.2,
  }) {
    final coats = DogLook.coatsFor(kind);
    final look = DogLook.build(
      coatId: coatId ?? coats.first.id,
      marking: coats.first.marking ?? DogMarking.none,
      perkyEars: true,
      kind: kind,
    );
    final brain = DogBrain(seed: 3, kind: kind);
    final steps = (seconds * 60).round();
    for (var i = 0; i < steps; i++) {
      brain.step(1 / 60, behavior: behavior, speed: 0);
    }
    return SizedBox(
      width: size,
      height: size * 0.8,
      child: CustomPaint(
        painter: DogPainter(
          skeleton: brain.skeleton,
          particles: brain.particles.items,
          look: look,
        ),
      ),
    );
  }

  // The animal on transparency, for the feature graphic.
  //
  // 430 logical pixels at pixel ratio 3 gives 1290 physical, which leaves room
  // to place it without resampling it on the 1024x500 canvas.
  testWidgets('pet art on transparency', (tester) async {
    await write(
      tester,
      'pet_transparent',
      pet(size: 430, seconds: 1.6),
      size: const Size(430, 344),
    );
  });

  // The same animal squarer, for the icon, which Play masks into a circle.
  testWidgets('pet art square', (tester) async {
    await write(
      tester,
      'pet_square',
      pet(size: 360, seconds: 0.8),
      size: const Size(360, 288),
    );
  });
}
