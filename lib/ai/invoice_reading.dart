/// One line of a receipt, as far as it can be read.
///
/// ## Why the label is kept
///
/// A person checking a receipt against what they bought needs to see *which*
/// line is wrong, not only that something is. The amount alone cannot tell them
/// that, so the label is carried through untouched.
class InvoiceLine {
  const InvoiceLine({
    required this.label,
    required this.amountMinor,
    required this.kind,
  });

  /// The words on the line before the number. Never rewritten: it is what the
  /// person will compare against their memory of the purchase.
  final String label;

  /// The amount in the currency's minor unit (piasters, halalas, cents), so the
  /// arithmetic is exact. A receipt added up in floating point drifts by a cent
  /// on a long bill and then reports a false mismatch.
  final int amountMinor;

  final InvoiceLineKind kind;

  /// `12.50` from `1250`. Always two decimals, because a receipt is two
  /// decimals even when the amount is whole.
  String get display {
    final sign = amountMinor < 0 ? '-' : '';
    final abs = amountMinor.abs();
    final whole = abs ~/ 100;
    final cents = (abs % 100).toString().padLeft(2, '0');
    return '$sign$whole.$cents';
  }

  Map<String, Object> toJson() => {
        'label': label,
        'amount': amountMinor,
        'kind': kind.name,
      };
}

/// What a line is, as far as the words on it can tell.
enum InvoiceLineKind {
  /// A thing that was bought.
  item,

  /// The sum before tax and after discounts.
  subtotal,

  /// Tax or VAT, added.
  tax,

  /// A reduction.
  discount,

  /// The final amount. The one number the person actually checks.
  total,

  /// Anything else with a number: a date, a phone number, a receipt number.
  other,
}

/// What the app can honestly say about a receipt's arithmetic.
///
/// ## Why this is arithmetic and not a model
///
/// The whole point of the feature is to tell a person whether the printed total
/// matches the lines above it. A model asked to add a column of numbers is
/// wrong often enough that a wrong answer is worse than no answer: it tells
/// someone they were overcharged when they were not, or reassures them when
/// they were. Every number here is an integer in minor units, so the sum is
/// exact and the comparison is a comparison and not an opinion.
///
/// ## What it refuses to do
///
/// It does not know tax rates, does not check that a price is fair, does not
/// decide whether a discount was applied correctly, and cannot tell a receipt
/// from any other printed list of numbers. When it cannot find a total, or the
/// lines do not add up, it says so plainly instead of choosing a winner.
class InvoiceReading {
  const InvoiceReading({
    required this.lines,
    required this.declaredTotalMinor,
    required this.currency,
    required this.problem,
  });

  final List<InvoiceLine> lines;

  /// The total that is printed on the receipt, if one was found.
  final int? declaredTotalMinor;

  /// A currency hint, or null when nothing recognisable was printed.
  final String? currency;

  /// Why the reading is incomplete, when it is. Null when everything the class
  /// promises could be computed.
  final String? problem;

  Iterable<InvoiceLine> _ofKind(InvoiceLineKind kind) =>
      lines.where((line) => line.kind == kind);

  /// The bought items only.
  List<InvoiceLine> get items => _ofKind(InvoiceLineKind.item).toList();

  int get itemsSumMinor =>
      items.fold<int>(0, (sum, line) => sum + line.amountMinor);

  int get taxSumMinor =>
      _ofKind(InvoiceLineKind.tax).fold<int>(0, (sum, line) => sum + line.amountMinor);

  /// Discounts as a positive number. A receipt prints them negative, and adding
  /// a negative to a sum is the arithmetic mistake this normalises away.
  int get discountSumMinor =>
      _ofKind(InvoiceLineKind.discount)
          .fold<int>(0, (sum, line) => sum + line.amountMinor.abs());

  /// The total the lines imply, when the receipt printed a subtotal.
  ///
  /// Built from the subtotal rather than from the items when one exists: a
  /// receipt that prints its own subtotal is telling us which lines it counts,
  /// and re-deriving it from the items would disagree for reasons the app
  /// cannot see (a line it failed to read, a price it split).
  int get expectedTotalMinor {
    final printedSubtotal = _ofKind(InvoiceLineKind.subtotal).firstOrNull;
    final base = printedSubtotal?.amountMinor ?? itemsSumMinor;
    return base + taxSumMinor - discountSumMinor;
  }

  /// True when a total was printed and the lines agree with it.
  ///
  /// The tolerance is one minor unit. A receipt is two decimals; a difference
  /// of a hundredth is rounding, and reporting it as an overcharge would be
  /// wrong about something the person cannot act on anyway.
  bool get totalsMatch {
    final declared = declaredTotalMinor;
    if (declared == null) return false;
    return (declared - expectedTotalMinor).abs() <= 1;
  }

  /// The difference between what was printed and what the lines add up to,
  /// positive when the receipt charges more than its lines explain.
  int? get differenceMinor {
    final declared = declaredTotalMinor;
    if (declared == null) return null;
    return declared - expectedTotalMinor;
  }

  /// True when there is something worth showing at all.
  bool get hasContent => lines.isNotEmpty;

  /// A short, honest sentence for the confirmation screen.
  ///
  /// Three outcomes only, and no fourth: the lines agree, the lines do not
  /// agree by this much, or there is no total to check against. Anything more
  /// nuanced would be a claim the app cannot support.
  String summary() {
    if (!hasContent) return 'noNumbers';
    if (declaredTotalMinor == null) return 'noTotal';
    if (totalsMatch) return 'matches';
    final difference = differenceMinor!;
    return difference > 0 ? 'overBy' : 'underBy';
  }

  Map<String, Object?> toJson() => {
        'lines': [for (final line in lines) line.toJson()],
        'declaredTotal': declaredTotalMinor,
        'currency': currency,
        'problem': problem,
        'matches': declaredTotalMinor == null ? null : totalsMatch,
      };
}
