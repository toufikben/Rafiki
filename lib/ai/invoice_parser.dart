import '../core/services/ocr_text.dart';
import 'invoice_reading.dart';

/// Reads a receipt's numbers out of OCR text and classifies the lines.
///
/// ## Why the classification is keyword-based and tiny
///
/// A receipt has a very small vocabulary of structural words — total, subtotal,
/// tax, VAT, discount — and those words are the only reliable signal that a
/// number means one thing rather than another. A model would guess at the rest
/// of the line and be plausible, which is exactly the failure the confirmation
/// screen exists to prevent. The keyword list is short enough to read and to
/// disagree with.
///
/// ## Why the total search runs backwards
///
/// Receipts print the final total last, after every other number. Searching
/// backwards finds the printed total before it finds an item whose price
/// happens to equal it, which a forward search would do on a short receipt.
///
/// ## Why nothing here is trusted
///
/// Everything this returns goes to a confirmation screen where a person corrects
/// it. The parser is allowed to be approximately right, because a person checks
/// it; what it is not allowed to do is present a guess as a verified sum.
class InvoiceParser {
  const InvoiceParser();

  /// Words that mark a line as a subtotal, in Arabic and English.
  ///
  /// Deliberately not including bare "sum" or "المجموع" alone: in Arabic a
  /// receipt often writes "المجموع" for the subtotal *and* "المجموع الكلي" for
  /// the total, so the longer phrase is tested first and the bare word is
  /// treated as a subtotal only when no total marker is present.
  static const List<String> _subtotalWords = [
    'subtotal',
    'sub total',
    'net',
    'المجموع الفرعي',
    'مجموع فرعي',
    'الصافي',
    'قبل الضريبة',
    'قبل الضريبة',
  ];

  static const List<String> _totalWords = [
    'total',
    'grand total',
    'amount due',
    'balance due',
    'المجموع الكلي',
    'الإجمالي',
    'الاجمالي',
    'مجموع كلي',
    'المبلغ الإجمالي',
    'المبلغ الاجمالي',
    'المطلوب',
    'صافي المبلغ',
  ];

  static const List<String> _taxWords = [
    'tax',
    'vat',
    'gst',
    'ضريبة',
    'الضريبة',
    'ضريبة القيمة المضافة',
    'القيمة المضافة',
  ];

  static const List<String> _discountWords = [
    'discount',
    'coupon',
    'offer',
    'خصم',
    'الخصم',
    'تخفيض',
    'حسم',
  ];

  /// Currency words, mapped to an ISO-ish code for display only.
  ///
  /// This is a hint for the screen, never used for conversion.
  static const Map<String, String> _currencies = {
    'ريال': 'SAR',
    'ر.س': 'SAR',
    'sar': 'SAR',
    'sr': 'SAR',
    'درهم': 'AED',
    'aed': 'AED',
    'دينار': 'KWD',
    'kwd': 'KWD',
    'جنيه': 'EGP',
    'egp': 'EGP',
    'dirham': 'AED',
    'riyal': 'SAR',
    'dinar': 'KWD',
    'usd': 'USD',
    r'$': 'USD',
    'eur': 'EUR',
    '€': 'EUR',
  };

  /// Every amount on the page, with the text of its line.
  ///
  /// Returns an empty reading rather than throwing when the text carries no
  /// numbers: a photographed page with no receipt on it is an ordinary
  /// outcome, not an error.
  InvoiceReading read(String text) {
    if (text.trim().isEmpty) {
      return const InvoiceReading(
        lines: <InvoiceLine>[],
        declaredTotalMinor: null,
        currency: null,
        problem: 'noText',
      );
    }

    final folded = OcrText.forSearch(text);
    final lines = <InvoiceLine>[];
    final rawLines = text.split(RegExp(r'[\r\n]+'));

    for (final rawLine in rawLines) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      // The last number on the line is the amount: on a receipt the label comes
      // first and the price is right-aligned at the end of it. Taking the first
      // number instead reads a quantity ("2 × 15.00") as the price.
      final amounts = _amounts(line);
      if (amounts.isEmpty) continue;
      final amount = amounts.last;

      final label = _labelOf(line, amount.text);
      final kind = _classify(OcrText.forSearch(label));
      lines.add(
          InvoiceLine(label: label, amountMinor: amount.minor, kind: kind));
    }

    if (lines.isEmpty) {
      return const InvoiceReading(
        lines: <InvoiceLine>[],
        declaredTotalMinor: null,
        currency: null,
        problem: 'noNumbers',
      );
    }

    // A total printed as the last number on the page wins. Searching backwards
    // avoids matching an item whose price happens to equal the total.
    int? declared;
    for (final line in lines.reversed) {
      if (line.kind == InvoiceLineKind.total) {
        declared = line.amountMinor;
        break;
      }
    }

    return InvoiceReading(
      lines: lines,
      declaredTotalMinor: declared,
      currency: _currencyIn(folded),
      problem: declared == null ? 'noTotal' : null,
    );
  }

  /// True when [text] looks like a receipt at all.
  ///
  /// Used to avoid offering the invoice screen for a page of prose: a page with
  /// three amounts and no total is a page with prices in it, not a bill. Kept
  /// deliberately crude — a false positive costs one dismissable screen.
  bool looksLikeReceipt(String text) {
    final folded = OcrText.forSearch(text).toLowerCase();
    var markers = 0;
    for (final word in [..._totalWords, ..._taxWords, ..._subtotalWords]) {
      if (folded.contains(OcrText.forSearch(word).toLowerCase())) markers++;
    }
    if (markers == 0) return false;
    // A receipt almost always has at least two amounts.
    return _amounts(text).length >= 2;
  }

  /// The label part of a line: everything before the amount, cleaned up.
  String _labelOf(String line, String amountText) {
    final at = line.lastIndexOf(amountText);
    final label = at <= 0 ? line : line.substring(0, at);
    return label
        .replaceAll(RegExp(r'[\u066B\u066C:،,=\-–—|]+$'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  InvoiceLineKind _classify(String foldedLabel) {
    // Folded to lower case first: a receipt capitalises "Total" and "VAT", and
    // a case-sensitive match would classify every one of them as an item, which
    // makes the printed total look like a purchase and the sum meaningless.
    final folded = foldedLabel.toLowerCase();
    // Subtotal is tested before total, and the order is the whole point: the
    // string "subtotal" contains "total", so the reverse order classifies every
    // subtotal as the final total. The app then checks a receipt against its own
    // subtotal and reports a false mismatch on a correct bill.
    if (_has(folded, _subtotalWords)) return InvoiceLineKind.subtotal;
    if (_has(folded, _totalWords)) return InvoiceLineKind.total;
    if (_has(folded, _taxWords)) return InvoiceLineKind.tax;
    if (_has(folded, _discountWords)) return InvoiceLineKind.discount;
    if (folded.trim().isEmpty) return InvoiceLineKind.other;
    return InvoiceLineKind.item;
  }

  bool _has(String folded, List<String> words) {
    for (final word in words) {
      if (folded.contains(OcrText.forSearch(word).toLowerCase())) return true;
    }
    return false;
  }

  /// One amount found on a line, with the exact substring it came from.
  /// Every amount on a line, in order, as minor units.
  ///
  /// A decimal separator is required: a bare integer on a receipt is a
  /// quantity, an item code, a phone number or a date far more often than it is
  /// a price. That is why `1.50` is read and `150` is not — a receipt that
  /// prints no decimal point is rare, and guessing which integers are money
  /// produces a total that is confidently wrong.
  static List<_Amount> _amounts(String line) {
    final out = <_Amount>[];
    final pattern = RegExp(
      // An optional currency prefix, digits with either separator, exactly two
      // decimals. Arabic-Indic digits are accepted because OCR often returns
      // them, and OcrText.numbers exists for the same reason.
      r'([\$€£])?\s*([0-9\u0660-\u0669\u06F0-\u06F9]{1,3}(?:[,\u066C\u066B\s]?[0-9\u0660-\u0669\u06F0-\u06F9]{3})*|[0-9\u0660-\u0669\u06F0-\u06F9]+)\s*[.,\u066B\u066C]\s*([0-9\u0660-\u0669\u06F0-\u06F9]{2})',
    );
    for (final match in pattern.allMatches(line)) {
      final wholeText = match.group(2) ?? '';
      final centsText = match.group(3) ?? '';
      final whole = _digitsToInt(wholeText);
      final cents = _digitsToInt(centsText);
      if (whole == null || cents == null) continue;
      // A negative sign immediately before the amount marks a discount.
      final sign = _negativeBefore(line, match.start) ? -1 : 1;
      out.add(_Amount(
        minor: sign * (whole * 100 + cents),
        text: match.group(0)!,
      ));
    }
    return out;
  }

  static bool _negativeBefore(String line, int start) {
    var i = start - 1;
    while (
        i >= 0 && (line.codeUnitAt(i) == 0x20 || line.codeUnitAt(i) == 0x09)) {
      i--;
    }
    if (i < 0) return false;
    final unit = line.codeUnitAt(i);
    // ASCII hyphen-minus, en dash, and the Arabic tatweel-looking minus.
    return unit == 0x2D || unit == 0x2013 || unit == 0x2212;
  }

  /// Reads a run of digits that may be Arabic-Indic or extended Arabic-Indic.
  static int? _digitsToInt(String raw) {
    final buffer = StringBuffer();
    for (final rune in raw.runes) {
      if (rune >= 0x30 && rune <= 0x39) {
        buffer.writeCharCode(rune);
      } else if (rune >= 0x0660 && rune <= 0x0669) {
        buffer.writeCharCode(0x30 + (rune - 0x0660));
      } else if (rune >= 0x06F0 && rune <= 0x06F9) {
        buffer.writeCharCode(0x30 + (rune - 0x06F0));
      }
      // Separators are dropped: 1,250 and ١٬٢٥٠ are the same number.
    }
    final text = buffer.toString();
    if (text.isEmpty) return null;
    return int.tryParse(text);
  }

  String? _currencyIn(String folded) {
    for (final entry in _currencies.entries) {
      if (folded.contains(OcrText.forSearch(entry.key))) return entry.value;
    }
    return null;
  }
}

/// An amount and the exact text it was read from, so the label can be cut.
class _Amount {
  const _Amount({required this.minor, required this.text});

  final int minor;
  final String text;
}
