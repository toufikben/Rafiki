import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/pet_hit_region.dart';

/// A widget that only claims touches inside [PetHitRegion.region], with a
/// viewport-wide gesture detector inside it. Tests ask: does a tap outside
/// the region reach what is behind, and does a tap inside reach the detector?
Widget _harness({
  required Rect region,
  required List<String> log,
}) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => log.add('screen'),
            onPanStart: (_) => log.add('screen'),
            child: const SizedBox.expand(),
          ),
        ),
        Positioned.fill(
          child: PetHitRegion(
            region: ValueNotifier<Rect>(region),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => log.add('pet'),
              onPanStart: (_) => log.add('pet'),
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ],
    ),
  );
}

void main() {
  testWidgets('a tap outside the pet region reaches the screen',
      (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _harness(region: const Rect.fromLTWH(100, 100, 80, 80), log: log),
    );

    await tester.tapAt(const Offset(20, 20));
    await tester.pump();

    expect(log, ['screen']);
  });

  testWidgets('a tap on the pet region reaches the pet detector',
      (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _harness(region: const Rect.fromLTWH(100, 100, 80, 80), log: log),
    );

    await tester.tapAt(const Offset(140, 140));
    await tester.pump();

    expect(log, ['pet']);
  });

  testWidgets('a pan that starts outside the pet region is not stolen',
      (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      _harness(region: const Rect.fromLTWH(100, 100, 80, 80), log: log),
    );

    final gesture = await tester.startGesture(const Offset(20, 20));
    await gesture.moveBy(const Offset(200, 200));
    await gesture.up();
    await tester.pump();

    expect(log, contains('screen'));
    expect(log, isNot(contains('pet')));
  });

  testWidgets('when the region moves, the old place stops answering',
      (tester) async {
    final log = <String>[];
    final region = ValueNotifier<Rect>(const Rect.fromLTWH(100, 100, 80, 80));
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => log.add('screen'),
                child: const SizedBox.expand(),
              ),
            ),
            Positioned.fill(
              child: PetHitRegion(
                region: region,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => log.add('pet'),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          ],
        ),
      ),
    );

    region.value = const Rect.fromLTWH(300, 300, 80, 80);
    await tester.pump();

    await tester.tapAt(const Offset(140, 140));
    await tester.pump();
    expect(log, ['screen']);

    await tester.tapAt(const Offset(340, 340));
    await tester.pump();
    expect(log, ['screen', 'pet']);
  });
}
