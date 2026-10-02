import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/pet_state.dart';
import 'package:rafiq/render/pet_2d/flat_dog_stage.dart';
import 'package:rafiq/render/pet_2d/flat_pet_layout.dart';
import 'package:rafiq/render/pet_2d/pet_speech_bubble.dart';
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
    return Directionality(
      textDirection: TextDirection.ltr,
      // The test window hands its 800x600 constraints down tightly, so only
      // something that loosens them can really be a stamp: without the Align
      // these tests would have measured a full-screen pet.
      child: Align(
        alignment: Alignment.topLeft,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (_) => log.add('window'),
          child: SizedBox(
            width: FloatingService.windowWidth,
            height: FloatingService.windowHeight,
            child: child,
          ),
        ),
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
    // A phone screen the user is trying to work behind: the stamp has to stay a
    // small share of it, however big the pet inside it gets.
    const phone = Size(720, 1604);
    final share = (FloatingService.windowWidth * FloatingService.windowHeight) /
        (phone.width * phone.height);

    expect(share, lessThan(0.1),
        reason: 'a window the user cannot tap through has to be a stamp');
  });

  test('the stamp is big enough to read the pet in', () {
    expect(
      FloatingService.windowWidth,
      greaterThanOrEqualTo(200),
      reason: 'at 140 points the companion was a speck the user could not see',
    );
  });

  test('the stamp leaves room for the line the pet says', () {
    // A joke is four short lines of the bubble's own text style. Anything less
    // and the words would have to be painted on top of the animal.
    const roomForAJoke = 96.0;
    const window = Size(
      FloatingService.windowWidth,
      FloatingService.windowHeight,
    );
    // The extremes of the roam are where the pet could be clipped.
    for (final worldX in [
      0.5 - FloatingPetView.wanderSpan,
      0.5 + FloatingPetView.wanderSpan,
    ]) {
      final layout = FlatPetLayout(
        viewport: window,
        world: Offset(worldX, FloatingPetView.frontDepth),
        scale: FloatingPetView.petScale,
      );
      expect(layout.bodyWidth, lessThanOrEqualTo(window.width * 0.75),
          reason: 'a companion that fills the window is a widget in the way');
      expect(
        layout.bodyWidth,
        greaterThanOrEqualTo(window.width * FloatingPetView.petScale * 0.95),
        reason: 'the stamp shows the pet at the front of its scene, not far away',
      );
      final half = layout.bodyWidth / 2;
      expect(layout.feet.dx - half, greaterThanOrEqualTo(0));
      expect(layout.feet.dx + half, lessThanOrEqualTo(window.width));
      expect(layout.feet.dy, lessThanOrEqualTo(window.height));
      expect(layout.feet.dy - layout.bodyHeight, greaterThanOrEqualTo(roomForAJoke),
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

  testWidgets('the floating pet says its line above its own head',
      (tester) async {
    final speech = SpeechBubble();
    await tester.pumpWidget(
      harness(
        FloatingPetView(pet: pet('dog'), speech: speech),
        log: <String>[],
      ),
    );
    await tester.pump();
    expect(find.byType(PetSpeechBubble), findsNothing);

    speech.say('مرحبا', seconds: 30);
    await tester.pump();
    expect(find.text('مرحبا'), findsOneWidget);

    speech.clear();
    await tester.pump();
    expect(find.byType(PetSpeechBubble), findsNothing);
    speech.dispose();
  });

  testWidgets('a speaking pet still leaves the window alone', (tester) async {
    final speech = SpeechBubble();
    speech.say('أهلاً أهلاً أهلاً أهلاً أهلاً أهلاً', seconds: 30);
    await tester.pumpWidget(
      harness(
        FloatingPetView(pet: pet('dog'), speech: speech),
        log: <String>[],
      ),
    );
    await tester.pump();

    // The words stay in the stamp: a bubble painted outside the window is a
    // bubble the phone simply cannot show.
    const window = Size(
      FloatingService.windowWidth,
      FloatingService.windowHeight,
    );
    final bubble = tester.getRect(find.byType(PetSpeechBubble));
    expect(bubble.left, greaterThanOrEqualTo(0));
    expect(bubble.top, greaterThanOrEqualTo(0));
    expect(bubble.right, lessThanOrEqualTo(window.width));
    expect(bubble.bottom, lessThanOrEqualTo(window.height));

    // And they never cover the animal they come from.
    final stage = tester.widget<FlatDogStage>(find.byType(FlatDogStage));
    expect(
      bubble.bottom,
      lessThanOrEqualTo(stage.hitRegion.value.top + 1),
      reason: 'the tail has to point down at the pet, not onto it',
    );

    speech.dispose();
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
