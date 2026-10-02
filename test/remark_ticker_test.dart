import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/render/pet_2d/pet_speech_bubble.dart';
import 'package:rafiq/services/remark_ticker.dart';

/// The pet speaks when it decides to, in the screen and in the floating stamp
/// alike: now and then, never over its own words, and often with nothing to say.
void main() {
  test('a tick says the line the pet thought of', () {
    final speech = SpeechBubble();
    final ticker = RemarkTicker(
      speech: speech,
      nextLine: (roll) => 'جائع',
    );

    expect(ticker.tick(), isTrue);
    expect(speech.value, 'جائع');
    speech.dispose();
  });

  test('the pet is allowed to have nothing to say', () {
    final speech = SpeechBubble();
    final ticker = RemarkTicker(speech: speech, nextLine: (roll) => null);

    expect(ticker.tick(), isFalse);
    expect(speech.value, isNull);
    speech.dispose();
  });

  test('the pet does not interrupt its own words', () {
    final speech = SpeechBubble();
    speech.say('أهلاً', seconds: 30);
    var asked = 0;
    final ticker = RemarkTicker(
      speech: speech,
      nextLine: (roll) {
        asked++;
        return 'معك';
      },
    );

    expect(ticker.tick(), isFalse);
    expect(asked, 0);
    expect(speech.value, 'أهلاً');
    speech.dispose();
  });

  test('the pet is asked in the mood of the moment', () {
    final rolls = <double>[];
    final speech = SpeechBubble();
    final ticker = RemarkTicker(
      speech: speech,
      nextLine: (roll) {
        rolls.add(roll);
        return null;
      },
    );

    for (var i = 0; i < 20; i++) {
      ticker.tick();
    }
    expect(rolls, hasLength(20));
    expect(rolls.every((roll) => roll >= 0 && roll < 1), isTrue);

    speech.dispose();
  });

  testWidgets('the schedule keeps the companion company', (tester) async {
    final speech = SpeechBubble();
    var asked = 0;
    final ticker = RemarkTicker(
      speech: speech,
      interval: const Duration(seconds: 20),
      nextLine: (roll) {
        asked++;
        return 'مرحبا';
      },
    )..start();

    await tester.pump(const Duration(seconds: 20));
    expect(asked, 1);
    expect(speech.value, 'مرحبا');

    // The line dismisses itself, so the stamp is not left with a stale bubble.
    await tester.pump(const Duration(seconds: 8));
    expect(speech.value, isNull);

    ticker.stop();
    speech.dispose();
  });

  testWidgets('stopping really stops it', (tester) async {
    final speech = SpeechBubble();
    var asked = 0;
    final ticker = RemarkTicker(
      speech: speech,
      interval: const Duration(seconds: 20),
      nextLine: (roll) {
        asked++;
        return 'مرحبا';
      },
    )..start();

    ticker.stop();
    await tester.pump(const Duration(minutes: 2));
    expect(asked, 0);
    speech.dispose();
  });
}
