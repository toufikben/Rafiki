import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/pet_speech_bubble.dart';

/// The pet speaks to the user where the user is already looking: at the animal,
/// not at the bottom of the screen. A bubble therefore has to stay above the
/// pet, stay inside the viewport, and get out of the way again by itself.
void main() {
  Future<void> place(
    WidgetTester tester, {
    required Rect target,
    required Size viewport,
    required Size bubble,
  }) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.rtl,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox.fromSize(
            size: viewport,
            child: PetBubbleAnchor(
              target: target,
              viewport: viewport,
              child: SizedBox.fromSize(key: const Key('bubble'), size: bubble),
            ),
          ),
        ),
      ),
    );
  }

  group('placement', () {
    testWidgets('the bubble hovers above the pet and points down at it',
        (tester) async {
      const target = Rect.fromLTWH(120, 300, 90, 70);
      await place(
        tester,
        target: target,
        viewport: const Size(360, 640),
        bubble: const Size(140, 44),
      );

      final bubble = tester.getRect(find.byKey(const Key('bubble')));
      expect(bubble.bottom, lessThanOrEqualTo(target.top));
      // RTL must not shift the bubble away from the animal it describes.
      expect(bubble.center.dx, closeTo(target.center.dx, 0.6));
    });

    testWidgets('the bubble stays inside the viewport at the edges',
        (tester) async {
      const viewport = Size(360, 640);
      for (final target in [
        const Rect.fromLTWH(0, 300, 60, 70),
        const Rect.fromLTWH(300, 300, 60, 70),
      ]) {
        await place(
          tester,
          target: target,
          viewport: viewport,
          bubble: const Size(140, 44),
        );
        final bubble = tester.getRect(find.byKey(const Key('bubble')));
        expect(bubble.left, greaterThanOrEqualTo(0));
        expect(bubble.right, lessThanOrEqualTo(viewport.width));
        expect(bubble.top, greaterThanOrEqualTo(0));
      }
    });

    testWidgets('a pet near the top of the viewport still gets its bubble',
        (tester) async {
      await place(
        tester,
        target: const Rect.fromLTWH(150, 30, 60, 70),
        viewport: const Size(360, 640),
        bubble: const Size(120, 40),
      );
      final bubble = tester.getRect(find.byKey(const Key('bubble')));
      expect(bubble.top, greaterThanOrEqualTo(0));
    });
  });

  group('the line itself', () {
    testWidgets('a spoken line is held, then gone on its own', (tester) async {
      final speech = SpeechBubble();
      speech.say('جائع', seconds: 3);
      expect(speech.value, 'جائع');

      await tester.pump(const Duration(seconds: 2));
      expect(speech.value, 'جائع');

      await tester.pump(const Duration(seconds: 2));
      expect(speech.value, isNull);
      speech.dispose();
    });

    testWidgets('a newer line replaces the older one', (tester) async {
      final speech = SpeechBubble();
      speech.say('أهلاً', seconds: 30);
      speech.say('معك', seconds: 3);
      expect(speech.value, 'معك');

      speech.clear();
      expect(speech.value, isNull);
      speech.dispose();
    });
  });

  group('a line that mixes scripts', () {
    // The pet's name is typed in Latin letters even by the Arabic reader, so
    // almost every Arabic line the companion says is a mixed-direction string.
    // The device showed the name sitting at the left end of an Arabic sentence,
    // which is where a Latin name belongs only if the sentence itself is being
    // read left to right.
    Future<({Rect nameBox, double width})> layOut(
      WidgetTester tester, {
      required String line,
      required TextDirection direction,
    }) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: direction,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 300,
              child: PetSpeechBubble(text: line),
            ),
          ),
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(
          of: find.byType(PetSpeechBubble),
          matching: find.byType(RichText),
        ),
      );
      final end = line.indexOf(' ');
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: 0, extentOffset: end),
      );
      return (nameBox: boxes.first.toRect(), width: paragraph.size.width);
    }

    testWidgets('a Latin name leads an Arabic line from the right',
        (tester) async {
      final result = await layOut(
        tester,
        line: 'pss يقفز في مكانه: لنلعب معاً!',
        direction: TextDirection.rtl,
      );

      expect(
        result.nameBox.center.dx,
        greaterThan(result.width / 2),
        reason: 'the first word of an RTL line belongs on its right edge',
      );
    });

    testWidgets('the same name leads an English line from the left',
        (tester) async {
      final result = await layOut(
        tester,
        line: 'pss is jumping up and down',
        direction: TextDirection.ltr,
      );

      expect(result.nameBox.center.dx, lessThan(result.width / 2));
    });
  });

  group('the layer that hosts the line', () {
    Widget host(SpeechBubble speech) => Directionality(
          textDirection: TextDirection.rtl,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(
              size: const Size(360, 640),
              child: SpeechBubbleLayer(
                speech: speech,
                target: const Rect.fromLTWH(120, 300, 90, 70),
                viewport: const Size(360, 640),
              ),
            ),
          ),
        );

    testWidgets('nothing is drawn while the pet has nothing to say',
        (tester) async {
      final speech = SpeechBubble();
      await tester.pumpWidget(host(speech));
      expect(find.byType(PetSpeechBubble), findsNothing);
      speech.dispose();
    });

    testWidgets('the line the pet thought of reaches the user', (tester) async {
      final speech = SpeechBubble();
      speech.say('مرحبا', seconds: 4);
      await tester.pumpWidget(host(speech));
      expect(find.byType(PetSpeechBubble), findsOneWidget);
      expect(find.text('مرحبا'), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      expect(find.byType(PetSpeechBubble), findsNothing);
      speech.dispose();
    });
  });
}
