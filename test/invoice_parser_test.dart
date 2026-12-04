import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/invoice_parser.dart';
import 'package:rafiq/ai/invoice_reading.dart';

/// The parser is allowed to be approximately right because a person confirms
/// every number on the next screen. What it is not allowed to do is claim a sum
/// it did not compute, so most of these tests pin the *honesty* of the reading
/// rather than its cleverness.
void main() {
  const parser = InvoiceParser();

  group('amounts', () {
    test('a two-decimal price is read as minor units', () {
      final reading = parser.read('Coffee 12.50');
      expect(reading.lines.single.amountMinor, 1250);
    });

    test('a thousands separator is dropped', () {
      final reading = parser.read('Fridge 1,250.00');
      expect(reading.lines.single.amountMinor, 125000);
    });

    test('Arabic-Indic digits are read as digits', () {
      // A scanned Arabic receipt very often comes back in these digits.
      final reading = parser.read('قهوة ١٢.٥٠');
      expect(reading.lines.single.amountMinor, 1250);
    });

    test('a bare integer is not treated as money', () {
      // A quantity, an item code, a phone number, a date. Guessing which
      // integers are prices produces a confidently wrong total.
      final reading = parser.read('Receipt 2024\nQty 3\nMilk 5.00');
      expect(reading.lines, hasLength(1));
      expect(reading.lines.single.amountMinor, 500);
    });

    test('the last amount on a line is the price, not the quantity', () {
      final reading = parser.read('Milk 2 x 5.00 10.00');
      expect(reading.lines.single.amountMinor, 1000);
    });

    test('a minus sign makes the amount negative', () {
      final reading = parser.read('Discount -5.00');
      expect(reading.lines.single.amountMinor, -500);
    });
  });

  group('classification', () {
    test('the English structural words are recognised', () {
      final reading = parser.read('''
Bread 3.00
Subtotal 3.00
VAT 0.45
Total 3.45
''');
      expect(reading.items.single.label, 'Bread');
      expect(reading.taxSumMinor, 45);
      expect(reading.declaredTotalMinor, 345);
    });

    test('Arabic structural words are recognised', () {
      final reading = parser.read('''
خبز 3.00
المجموع الفرعي 3.00
ضريبة القيمة المضافة 0.45
المجموع الكلي 3.45
''');
      expect(reading.taxSumMinor, 45);
      expect(reading.declaredTotalMinor, 345);
      expect(reading.totalsMatch, isTrue);
    });

    test('a grand total is not mistaken for a subtotal', () {
      // "grand total" contains "total"; Arabic writes both with the same word.
      final reading = parser.read('''
Item 10.00
Grand total 10.00
''');
      expect(reading.declaredTotalMinor, 1000);
    });

    test('a discount is subtracted, not added', () {
      // The receipt prints it negative; adding the signed value would double
      // count it against the subtotal.
      final reading = parser.read('''
Item 10.00
Discount -2.00
Total 8.00
''');
      expect(reading.discountSumMinor, 200);
      expect(reading.expectedTotalMinor, 800);
      expect(reading.totalsMatch, isTrue);
    });

    test('a discount printed without a sign is still a discount', () {
      final reading = parser.read('''
Item 10.00
Discount 2.00
Total 8.00
''');
      expect(reading.expectedTotalMinor, 800);
    });
  });

  group('the arithmetic', () {
    test('lines that add up are reported as matching', () {
      final reading = parser.read('''
A 4.00
B 6.00
Total 10.00
''');
      expect(reading.summary(), 'matches');
      expect(reading.differenceMinor, 0);
    });

    test('a receipt that charges more than its lines is caught', () {
      // The whole point of the feature.
      final reading = parser.read('''
A 4.00
B 6.00
Total 10.50
''');
      expect(reading.summary(), 'overBy');
      expect(reading.differenceMinor, 50);
    });

    test('a receipt that charges less than its lines is caught', () {
      final reading = parser.read('''
A 4.00
B 6.00
Total 9.50
''');
      expect(reading.summary(), 'underBy');
      expect(reading.differenceMinor, -50);
    });

    test('a one-cent rounding difference is not reported as an error', () {
      // Two decimals; a hundredth is rounding, not an overcharge.
      final reading = parser.read('''
A 4.00
B 6.00
Total 10.01
''');
      expect(reading.totalsMatch, isTrue);
      expect(reading.summary(), 'matches');
    });

    test('a printed subtotal is used instead of re-adding the items', () {
      // The receipt is telling us which lines it counts. Re-deriving it from
      // the items would disagree for reasons the app cannot see.
      final reading = parser.read('''
A 4.00
Subtotal 8.00
VAT 0.80
Total 8.80
''');
      expect(reading.expectedTotalMinor, 880);
      expect(reading.totalsMatch, isTrue);
    });

    test('with no total, the reading says so instead of guessing', () {
      final reading = parser.read('A 4.00\nB 6.00');
      expect(reading.declaredTotalMinor, isNull);
      expect(reading.summary(), 'noTotal');
    });

    test('no numbers at all is a named outcome, not a crash', () {
      expect(parser.read('').summary(), 'noNumbers');
      expect(parser.read('no numbers here').summary(), 'noNumbers');
    });

    test('an empty reading has no content', () {
      expect(parser.read('just words').hasContent, isFalse);
    });
  });

  group('currency', () {
    test('a printed currency is picked up as a hint', () {
      final reading = parser.read('قهوة 12.50 ريال\nTotal 12.50 ريال');
      expect(reading.currency, 'SAR');
    });

    test('no currency is null, not a default', () {
      // Defaulting to a currency would put a wrong symbol next to a real sum.
      expect(parser.read('Coffee 12.50\nTotal 12.50').currency, isNull);
    });
  });

  group('looksLikeReceipt', () {
    test('a receipt with a total is recognised', () {
      expect(parser.looksLikeReceipt('A 4.00\nTotal 4.00'), isTrue);
    });

    test('prose with prices in it is not a receipt', () {
      // Offering the invoice screen for a page of text is noise.
      expect(parser.looksLikeReceipt('The book costs 12.50 and is good.'),
          isFalse);
    });

    test('empty text is not a receipt', () {
      expect(parser.looksLikeReceipt(''), isFalse);
    });
  });

  group('InvoiceLine.display', () {
    test('minor units render with two decimals', () {
      expect(
        const InvoiceLine(
                label: 'x', amountMinor: 1250, kind: InvoiceLineKind.item)
            .display,
        '12.50',
      );
    });

    test('a whole amount keeps its two decimals', () {
      expect(
        const InvoiceLine(
                label: 'x', amountMinor: 1000, kind: InvoiceLineKind.item)
            .display,
        '10.00',
      );
    });

    test('a negative amount keeps its sign', () {
      expect(
        const InvoiceLine(
          label: 'x',
          amountMinor: -500,
          kind: InvoiceLineKind.discount,
        ).display,
        '-5.00',
      );
    });

    test('a small amount pads the cents', () {
      expect(
        const InvoiceLine(
                label: 'x', amountMinor: 5, kind: InvoiceLineKind.item)
            .display,
        '0.05',
      );
    });
  });
}
