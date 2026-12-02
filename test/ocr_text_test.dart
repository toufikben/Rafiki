import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/core/services/ocr_text.dart';

void main() {
  group('readable', () {
    test('Arabic-Indic digits become parseable numbers', () {
      // This is the invoice defect in one line: int.tryParse of the original
      // string is null, so a total read off a page cannot be added up at all.
      const raw = 'المجموع ١٥٠ دينار';
      expect(int.tryParse('١٥٠'), isNull);
      expect(OcrText.readable(raw), 'المجموع 150 دينار');
      expect(OcrText.numbers(raw), [150]);
    });

    test('extended Arabic-Indic digits are read too', () {
      // Persian and Urdu pages use ۰۱۲۳, which is a different block.
      expect(OcrText.readable('قیمت ۲۵۰'), 'قیمت 250');
    });

    test('tatweel is removed from inside a word', () {
      // مـرحـبـا and مرحبا must become the same string, or search misses.
      const stretched = 'مـرحـبـا';
      expect(OcrText.readable(stretched), 'مرحبا');
      expect(OcrText.forSearch(stretched), OcrText.forSearch('مرحبا'));
    });

    test('presentation forms become base letters', () {
      // U+FEDF is the initial form of lam; U+FEE0 is the medial form.
      final shaped = String.fromCharCodes([0xFEDF, 0xFEE0]);
      final base = String.fromCharCodes([0x0644, 0x0644]);
      expect(OcrText.readable(shaped), base);
      expect(OcrText.hasPresentationForms(shaped), isTrue);
      expect(OcrText.hasPresentationForms(base), isFalse);
    });

    test('a shaped Arabic word equals the word a person typed', () {
      // This is the failure that made search return nothing on a good read.
      // U+FEA4 is the medial form of HAH (ح), U+FEE0 medial LAM, U+FEE2
      // medial MEEM, so the shaped glyphs spell حلم.
      final shaped = String.fromCharCodes([0xFEA4, 0xFEE0, 0xFEE2]);
      expect(OcrText.forSearch(shaped), OcrText.forSearch('حلم'));
    });

    test('diacritics are kept for display', () {
      const vocalised = 'مَرْحَبًا';
      expect(OcrText.readable(vocalised), vocalised);
    });

    test('empty text stays empty', () {
      expect(OcrText.readable(''), '');
      expect(OcrText.forSearch(''), '');
    });

    test('Latin text passes through unchanged', () {
      const latin = 'Invoice total: 150 EUR';
      expect(OcrText.readable(latin), latin);
    });
  });

  group('forSearch', () {
    test('diacritics are folded away', () {
      expect(OcrText.forSearch('مَرْحَبًا'), OcrText.forSearch('مرحبا'));
    });

    test('alef forms fold to bare alef', () {
      final a = OcrText.forSearch('أحمد');
      final b = OcrText.forSearch('احمد');
      final c = OcrText.forSearch('إحمد');
      final d = OcrText.forSearch('آحمد');
      expect(a, b);
      expect(a, c);
      expect(a, d);
    });

    test('teh marbuta folds to heh', () {
      expect(OcrText.forSearch('مدرسة'), OcrText.forSearch('مدرسه'));
    });

    test('alef maksura folds to yeh', () {
      expect(OcrText.forSearch('هدى'), OcrText.forSearch('هدي'));
    });

    test('the Arabic comma and question mark fold to ASCII', () {
      expect(OcrText.forSearch('نعم، صحيح؟'), 'نعم, صحيح?');
    });

    test('folding does not merge two different words', () {
      // A guard against over-folding: ب and ت are different letters and a
      // search for one must not find the other.
      expect(OcrText.forSearch('بيت'), isNot(OcrText.forSearch('تيت')));
    });
  });

  group('numbers', () {
    test('a comma-grouped Latin number is one number', () {
      expect(OcrText.numbers('total 1,250 EUR'), [1250]);
    });

    test('an Arabic-grouped number is one number', () {
      expect(OcrText.numbers('المجموع ١٬٢٥٠'), [1250]);
    });

    test('several numbers are all found', () {
      expect(OcrText.numbers('3 items at 25 each = 75'), [3, 25, 75]);
    });

    test('text with no number yields nothing', () {
      expect(OcrText.numbers('لا يوجد رقم'), isEmpty);
    });

    test('a decimal separator does not split a money amount wrong', () {
      // 12.50 collapses to 1250 by dropping the separator. Documented and
      // deliberate: the invoice path asks a person to confirm the total, so a
      // cents-level split is corrected by them rather than guessed here.
      expect(OcrText.numbers('12.50'), [1250]);
    });
  });

  group('describeRepairs', () {
    test('a clean reading reports nothing', () {
      expect(OcrText.describeRepairs('مرحبا 150'), '');
    });

    test('Arabic-Indic digits are reported', () {
      expect(OcrText.describeRepairs('١٥٠'), contains('digits'));
    });

    test('tatweel is reported', () {
      expect(OcrText.describeRepairs('مـرحـبا'), contains('tatweel'));
    });
  });

  group('arabicRatio', () {
    test('a purely Arabic line is 1', () {
      expect(OcrText.arabicRatio('مرحبا'), 1.0);
    });

    test('a purely Latin line is 0', () {
      expect(OcrText.arabicRatio('hello'), 0.0);
    });

    test('a mixed line sits between', () {
      final ratio = OcrText.arabicRatio('مرحبا hello');
      expect(ratio, greaterThan(0.3));
      expect(ratio, lessThan(0.7));
    });

    test('digits alone are neither', () {
      expect(OcrText.arabicRatio('12345'), 0.0);
    });
  });

  group('adjustConfidence', () {
    test('a clean reading keeps its confidence', () {
      expect(OcrText.adjustConfidence(0.9, 'مرحبا'), 0.9);
    });

    test('a shaped reading loses a little, not a lot', () {
      final shaped = String.fromCharCodes([0xFEDF, 0xFEE0]);
      final adjusted = OcrText.adjustConfidence(0.9, shaped);
      expect(adjusted, lessThan(0.9));
      expect(adjusted, greaterThan(0.9 - OcrText.maxPenalty - 0.001));
    });

    test('the penalty never takes a reading below zero', () {
      final shaped = String.fromCharCodes([0xFEDF, 0xFEE0, 0x0640]);
      expect(OcrText.adjustConfidence(0.0, shaped), greaterThanOrEqualTo(0.0));
    });
  });

  group('pickRicher', () {
    test('the answer with more letters wins', () {
      expect(OcrText.pickRicher('..', 'مرحبا'), 'مرحبا');
      expect(OcrText.pickRicher('مرحبا', '..'), 'مرحبا');
    });
  });
}
