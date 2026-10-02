import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/models/behavior_type.dart';
import 'package:rafiq/render/pet_2d/flat_dog_motion.dart';
import 'package:rafiq/render/pet_2d/flat_dog_stage.dart';
import 'package:rafiq/render/pet_2d/pet_touch_response.dart';

/// A stage that ticks on a notifier rather than a real clock, so a test can
/// advance exactly the frames it means to.
class _Tick extends ChangeNotifier {
  void tick() => notifyListeners();
}

void main() {
  late DogMotion motion;
  late PetTouchResponse touch;
  late _Tick tick;
  late ValueNotifier<Rect> hitRegion;
  late ValueNotifier<Offset> world;

  setUp(() {
    motion = DogMotion(seed: 1);
    touch = PetTouchResponse(motion: motion);
    tick = _Tick();
    hitRegion = ValueNotifier<Rect>(Rect.zero);
    world = ValueNotifier<Offset>(const Offset(0.5, 0.9));
    for (var frame = 0; frame < 10; frame++) {
      motion.step(1 / 60, behavior: BehaviorType.idle);
    }
  });

  Widget stage() {
    return MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 360,
          height: 640,
          child: FlatDogStage(
            motion: motion,
            touch: touch,
            animation: tick,
            behavior: () => BehaviorType.idle,
            velocityX: () => 0,
            world: () => world.value,
            hitRegion: hitRegion,
          ),
        ),
      ),
    );
  }

  Future<void> pumpStage(WidgetTester tester) async {
    await tester.pumpWidget(stage());
    tick.tick();
    await tester.pump();
    expect(hitRegion.value, isNot(Rect.zero),
        reason: 'the stage must publish where the dog is');
  }

  testWidgets('a frame places the dog and publishes its hit box',
      (tester) async {
    await pumpStage(tester);

    expect(hitRegion.value.width, greaterThan(0));
    expect(hitRegion.value.height, greaterThan(0));
    expect(hitRegion.value.right, lessThanOrEqualTo(360));
  });

  testWidgets('the dog is painted inside its own repaint scope',
      (tester) async {
    await pumpStage(tester);

    expect(
      find.descendant(
        of: find.byType(FlatDogStage),
        matching: find.byType(RepaintBoundary),
      ),
      findsOneWidget,
      reason:
          'without a boundary the sixty-frame repaint of the dog drags every '
          'translucent card stacked over it through the same blend pass',
    );
  });

  testWidgets('a tap on the dog is answered', (tester) async {
    await pumpStage(tester);

    await tester.tapAt(hitRegion.value.center);
    await tester.pump();
    tick.tick();
    await tester.pump();

    expect(touch.particles, isNotEmpty, reason: 'a pat should leave sparks');
  });

  testWidgets('a tap away from the dog is ignored by the pet', (tester) async {
    await pumpStage(tester);

    await tester.tapAt(const Offset(6, 6));
    await tester.pump();
    tick.tick();
    await tester.pump();

    expect(touch.particles, isEmpty);
    expect(motion.pose.reaction, closeTo(0, 0.05),
        reason: 'a touch that never reached the dog must not move it');
  });

  testWidgets('the rest of the screen still works while the dog is drawn',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 640,
            child: Stack(
              children: [
                Positioned.fill(
                  child: FlatDogStage(
                    motion: motion,
                    touch: touch,
                    animation: tick,
                    behavior: () => BehaviorType.idle,
                    velocityX: () => 0,
                    world: () => world.value,
                    hitRegion: hitRegion,
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  // A stand-in for any real control: opaque, so it claims the
                  // tap the moment the pet lets it through.
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => taps++,
                    child: const SizedBox(width: 40, height: 40),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    tick.tick();
    await tester.pump();

    await tester.tapAt(const Offset(20, 20));
    await tester.pump();

    expect(taps, 1, reason: 'a control away from the pet must stay tappable');
    expect(touch.particles, isEmpty);
  });

  testWidgets('the dog roams to wherever the world says', (tester) async {
    await pumpStage(tester);
    final before = hitRegion.value.center.dx;

    world.value = const Offset(0.95, 0.9);
    tick.tick();
    await tester.pump();

    expect(hitRegion.value.center.dx, greaterThan(before + 20));
  });

  testWidgets('a dog travelling left is drawn facing left', (tester) async {
    var velocity = 80.0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 640,
            child: FlatDogStage(
              motion: motion,
              touch: touch,
              animation: tick,
              behavior: () => BehaviorType.walking,
              velocityX: () => velocity,
              world: () => world.value,
              hitRegion: hitRegion,
            ),
          ),
        ),
      ),
    );

    for (var frame = 0; frame < 10; frame++) {
      tick.tick();
      await tester.pump();
    }
    expect(motion.pose.facing, 1);

    velocity = -80;
    for (var frame = 0; frame < 10; frame++) {
      tick.tick();
      await tester.pump();
    }
    expect(motion.pose.facing, -1);
  });

  testWidgets('the stage reports where the hand is, so the dog can follow it',
      (tester) async {
    final seen = <Offset>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 640,
            child: FlatDogStage(
              motion: motion,
              touch: touch,
              animation: tick,
              behavior: () => BehaviorType.idle,
              velocityX: () => 0,
              world: () => world.value,
              hitRegion: hitRegion,
              onCursor: seen.add,
            ),
          ),
        ),
      ),
    );
    tick.tick();
    await tester.pump();

    await tester.tapAt(hitRegion.value.center);
    await tester.pump();

    expect(seen, isNotEmpty);
    expect(
      seen.last,
      hitRegion.value.center,
      reason: 'the reported position is where the finger actually was',
    );
  });
}
