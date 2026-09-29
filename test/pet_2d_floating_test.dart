import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/render/pet_2d/flat_dog_stage.dart';
import 'package:rafiq/render/pet_2d/flat_pet_layout.dart';
import 'package:rafiq/render/pet_2d/floating_pet_view.dart';
import 'package:rafiq/render/pet_painter.dart';
import 'package:rafiq/services/floating_service.dart';

/// The floating window is a rectangle the phone paints on top of whatever the
/// user is doing, and every point inside it is a point the user cannot tap.
/// So the window has to be a stamp rather than a stage, and the pet inside it
/// has to leave the corners alone.
void main() {
  PetState pet(String species) => PetState()
    ..name = 'Rafi'
    ..species = species
    ..birthDate = DateTime(2026, 1, 1)
    ..lastInteraction = DateTime(2026, 1, 1)
    ..lastFed = DateTime(2026, 1, 1)
    ..lastPlayed = DateTime(2026, 1, 1)
    ..lastUpdated = DateTime(2026, 1, 1)
    ..mood = 'neutral';

  Widget harness(Widget child, {required List<String> log}) {
    final side = FloatingService.windowSide;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (_) => log.add('window'),
        child: SizedBox(width: side, height: side, child: child),
      ),
    );
  }

  testWidgets('a floating dog is drawn on the flat stage', (tester) async {
    await tester.pumpWidget(
      harness(FloatingPetView(pet: pet('dog')), log: <String>[]),
    );
    await tester.pump();

    expect(find.byType(FlatDogStage), findsOneWidget);
  });

  testWidgets('other species keep their existing floating renderer',
      (tester) async {
    await tester.pumpWidget(
      harness(FloatingPetView(pet: pet('cat')), log: <String>[]),
    );
    await tester.pump();

    expect(find.byType(FlatDogStage), findsNothing);
    final painters = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((paint) => paint.painter)
        .whereType<PetPainter>()
        .toList();
    expect(painters, hasLength(1));
  });

  test('the floating window is a stamp, not a stage', () {
    expect(FloatingService.windowSide, lessThanOrEqualTo(150),
        reason: 'a window the user cannot tap through has to be tiny');
  });

  test('the pet fits its window and leaves room above its head', () {
    final side = FloatingService.windowSide;
    final window = Size(side, side);
    // The extremes of the roam are where the pet could be clipped.
    for (final worldX in [
      0.5 - FloatingPetView.wanderSpan,
      0.5 + FloatingPetView.wanderSpan,
    ]) {
      final layout = FlatPetLayout(
        viewport: window,
        world: Offset(worldX, 0.5),
        scale: FloatingPetView.petScale,
      );
      expect(layout.bodyWidth, lessThanOrEqualTo(70),
          reason: 'a companion that fills the window is a widget in the way');
      expect(layout.bodyRect.left, greaterThanOrEqualTo(0));
      expect(layout.bodyRect.right, lessThanOrEqualTo(side));
      expect(layout.bodyRect.bottom, lessThanOrEqualTo(side));
      expect(layout.bodyRect.top, greaterThan(0),
          reason: 'the space above the head is where the speech bubble goes');
    }
  });

  testWidgets('a tap on the window, away from the pet, is not swallowed',
      (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      harness(FloatingPetView(pet: pet('dog')), log: log),
    );
    await tester.pump();

    // The space above the pet's head is never the pet's.
    await tester.tapAt(const Offset(2, 2));
    expect(
      log,
      ['window'],
      reason: 'that corner belongs to whatever is behind',
    );

    log.clear();
    final box = tester.renderObject<RenderBox>(find.byType(FlatDogStage));
    final stage = tester.widget<FlatDogStage>(find.byType(FlatDogStage));
    await tester.tapAt(box.localToGlobal(stage.hitRegion.value.center));
    expect(log, isEmpty, reason: 'a tap on the pet itself is the pet business');
  });

  testWidgets('the floating pet moves on its own across the window',
      (tester) async {
    await tester.pumpWidget(
      harness(FloatingPetView(pet: pet('dog')), log: <String>[]),
    );
    await tester.pump();

    // The stage publishes the pet's hit box every frame, so watching it is the
    // cheapest way to see the pet move without a golden file.
    final notifier =
        tester.widget<FlatDogStage>(find.byType(FlatDogStage)).hitRegion;
    final start = notifier.value;
    for (var i = 0; i < 90; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    final later = notifier.value;

    expect(
      (later.center.dx - start.center.dx).abs(),
      greaterThan(2),
      reason: 'a pet that stays in one pixel in a tiny window is a sticker',
    );
  });
}
