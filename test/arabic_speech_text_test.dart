import 'package:flutter_test/flutter_test.dart';

import 'package:rafiq/ai/arabic_speech_text.dart';

void main() {
  group('ArabicSpeechText', () {
    test('drops tatweel and invisible joiners', () {
      expect(ArabicSpeechText.normalise('مـرحـبـا\u200Cبك'), 'مرحبابك');
      expect(ArabicSpeechText.normalise('\uFEFFسلام'), 'سلام');
    });

    test('converts Arabic-Indic and Persian digits to ASCII', () {
      expect(ArabicSpeechText.normalise('عام ٢٠٢٦'), 'عام 2026');
      expect(ArabicSpeechText.normalise('عدد ۱۲۳'), 'عدد 123');
    });

    test('keeps harakat, which improve the phonemizer rather than hurt it', () {
      const vocalised = 'وَاصِلْ';
      expect(ArabicSpeechText.normalise(vocalised), vocalised);
    });

    test('does not fold alef variants, which change the word', () {
      const text = 'أ إ آ ا';
      expect(ArabicSpeechText.normalise(text), text);
    });

    test('removes the space Arabic puts before its own punctuation', () {
      expect(ArabicSpeechText.normalise('كيف حالك ؟'), 'كيف حالك؟');
      expect(ArabicSpeechText.normalise('نعم ، جيد'), 'نعم، جيد');
    });

    test('leaves Latin text untouched', () {
      const latin = 'Hello  world, 2026!';
      expect(ArabicSpeechText.normalise(latin), latin);
    });

    test('is idempotent', () {
      const raw = 'مَـرْحَبًا ٢٠٢٦ ، كيف ؟';
      final once = ArabicSpeechText.normalise(raw);
      expect(ArabicSpeechText.normalise(once), once);
    });

    test('returns an empty string unchanged', () {
      expect(ArabicSpeechText.normalise(''), '');
    });
  });
}
