import 'package:flutter/material.dart';

import '../../ai/invoice_reading.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../l10n/app_localizations.dart';

/// The screen that stands between a photographed receipt and a number the app
/// is willing to state.
///
/// ## Why this screen is not optional
///
/// Every number here was read by Tesseract from a photograph. OCR is wrong in
/// ways that are hard to predict — a `3` read as an `8`, a decimal point that
/// vanished, a hundredth that belongs to the line above. The app's rule is that
/// a number taken from an image is never shown as fact until a person has seen
/// it and pressed confirm, and this is that screen. It cannot be dismissed by
/// tapping outside, and it has no "I'll check later": either the person confirms
/// the numbers they can see, or nothing is recorded.
///
/// ## What it deliberately shows
///
/// The arithmetic is laid out rather than summarised. Subtotals, tax, discounts
/// and the printed total each get a row, the implied total is computed in front
/// of the person, and the difference is stated with its sign. A single line
/// saying "does not match" would be a claim without a reason; a person who can
/// see the four numbers can tell whether the app is wrong or the receipt is.
///
/// ## Why every field is editable
///
/// The reading is a guess about which line is the total and which is a purchase.
/// A person knows. Letting them fix it here is far cheaper than a second scan,
/// and it is the only way the arithmetic can be trusted: the app computes from
/// what the person confirmed, not from what the model guessed.
class InvoiceConfirmScreen extends StatefulWidget {
  const InvoiceConfirmScreen({
    super.key,
    required this.reading,
    this.onConfirm,
  });

  /// What the parser read. Never trusted as final.
  final InvoiceReading reading;

  /// Called with the corrected reading when the person confirms. Returning null
  /// from this screen without confirming means nothing was recorded.
  final void Function(InvoiceReading corrected)? onConfirm;

  @override
  State<InvoiceConfirmScreen> createState() => _InvoiceConfirmScreenState();
}

class _InvoiceConfirmScreenState extends State<InvoiceConfirmScreen> {
  late List<_EditableLine> _lines;
  late final TextEditingController _total;
  late final TextEditingController _currencyController;
  String _currency = '';

  @override
  void initState() {
    super.initState();
    _lines = [
      for (final line in widget.reading.lines) _EditableLine.from(line),
    ];
    final declared = widget.reading.declaredTotalMinor;
    _total = TextEditingController(
      text: declared == null ? '' : _asText(declared),
    );
    _currency = widget.reading.currency ?? '';
    // One controller owned by the state, disposed with it. The previous version
    // built a fresh controller inside build(), which leaked a scroll position
    // and caret on every rebuild and made typing in the field drop characters.
    _currencyController = TextEditingController(text: _currency);
  }

  @override
  void dispose() {
    for (final line in _lines) {
      line.dispose();
    }
    _total.dispose();
    _currencyController.dispose();
    super.dispose();
  }

  /// The reading as the person has corrected it, which is what gets recorded.
  InvoiceReading get _corrected {
    final lines = <InvoiceLine>[];
    for (final line in _lines) {
      final amount = _parseAmount(line.amount.text);
      if (amount == null) continue;
      lines.add(InvoiceLine(
        label: line.label.text.trim(),
        amountMinor: amount,
        kind: line.kind,
      ));
    }
    return InvoiceReading(
      lines: lines,
      declaredTotalMinor: _parseAmount(_total.text),
      currency: _currency.trim().isEmpty ? null : _currency.trim(),
      problem: null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final reading = _corrected;

    return PopScope(
      // Backing out of this screen with the system gesture is fine — it records
      // nothing. What is not fine is a confirm button that looks like a
      // dismissal, so the two are visually and verbally distinct.
      canPop: true,
      child: Scaffold(
        appBar: AppBar(title: Text(l10n.invoiceConfirmTitle)),
        body: Column(
          children: [
            // The verdict sits above the list, not below it. The one thing a
            // person came here to learn is whether the receipt adds up, and on
            // a phone with three lines the arithmetic would otherwise be below
            // the fold: they would confirm the numbers without ever seeing the
            // answer the screen exists to give.
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                0,
              ),
              child: _Arithmetic(reading: reading),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.lg,
                  AppSpacing.xl + MediaQuery.paddingOf(context).bottom,
                ),
                children: [
                  _Banner(text: l10n.invoiceConfirmIntro),
                  const SizedBox(height: AppSpacing.lg),
                  Text(l10n.invoiceLines, style: theme.textTheme.titleSmall),
                  const SizedBox(height: AppSpacing.sm),
                  for (var i = 0; i < _lines.length; i++)
                    _LineRow(
                      key: ValueKey(_lines[i].id),
                      line: _lines[i],
                      onKind: (kind) => setState(() => _lines[i].kind = kind),
                      onDelete: () => setState(() {
                        _lines.removeAt(i).dispose();
                      }),
                      onChanged: () => setState(() {}),
                    ),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: () => setState(() {
                        _lines.add(_EditableLine.blank());
                      }),
                      icon: const Icon(Icons.add, size: 18),
                      label: Text(l10n.invoiceAddLine),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _TotalField(
                    controller: _total,
                    onChanged: () => setState(() {}),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _currencyController,
                    decoration:
                        InputDecoration(labelText: l10n.invoiceCurrency),
                    onChanged: (value) => setState(() => _currency = value),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    l10n.invoiceCannotKnow,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.invoiceDiscard),
                ),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                flex: 2,
                child: FilledButton(
                  // Enabled only when there is something to confirm: a confirm
                  // button over an empty list would record an empty receipt.
                  onPressed: reading.hasContent
                      ? () {
                          widget.onConfirm?.call(reading);
                          Navigator.of(context).pop(reading);
                        }
                      : null,
                  child: Text(l10n.invoiceConfirmAction),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One editable line: its words, its kind, and its amount.
class _EditableLine {
  _EditableLine({
    required this.id,
    required this.label,
    required this.amount,
    required this.kind,
  });

  factory _EditableLine.from(InvoiceLine line) => _EditableLine(
        id: Object(),
        label: TextEditingController(text: line.label),
        amount: TextEditingController(text: _asText(line.amountMinor)),
        kind: line.kind,
      );

  factory _EditableLine.blank() => _EditableLine(
        id: Object(),
        label: TextEditingController(),
        amount: TextEditingController(),
        kind: InvoiceLineKind.item,
      );

  final Object id;
  final TextEditingController label;
  final TextEditingController amount;
  InvoiceLineKind kind;

  void dispose() {
    label.dispose();
    amount.dispose();
  }
}

class _LineRow extends StatelessWidget {
  const _LineRow({
    super.key,
    required this.line,
    required this.onKind,
    required this.onDelete,
    required this.onChanged,
  });

  final _EditableLine line;
  final ValueChanged<InvoiceLineKind> onKind;
  final VoidCallback onDelete;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 4,
            child: TextField(
              controller: line.label,
              decoration: InputDecoration(
                isDense: true,
                labelText: l10n.invoiceLineLabel,
              ),
              onChanged: (_) => onChanged(),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            flex: 2,
            child: TextField(
              controller: line.amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
                signed: true,
              ),
              decoration: InputDecoration(
                isDense: true,
                labelText: l10n.invoiceLineAmount,
              ),
              onChanged: (_) => onChanged(),
            ),
          ),
          PopupMenuButton<InvoiceLineKind>(
            tooltip: l10n.invoiceLineKind,
            initialValue: line.kind,
            onSelected: onKind,
            icon: const Icon(Icons.more_vert, size: 20),
            itemBuilder: (context) => [
              for (final kind in InvoiceLineKind.values)
                PopupMenuItem(value: kind, child: Text(_kindLabel(l10n, kind))),
            ],
          ),
          IconButton(
            tooltip: l10n.invoiceLineDelete,
            icon: const Icon(Icons.close, size: 18),
            onPressed: onDelete,
          ),
        ],
      ),
    );
  }
}

class _TotalField extends StatelessWidget {
  const _TotalField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return TextField(
      controller: controller,
      keyboardType: const TextInputType.numberWithOptions(
        decimal: true,
        signed: true,
      ),
      decoration: InputDecoration(
        labelText: l10n.invoicePrintedTotal,
        helperText: l10n.invoicePrintedTotalHint,
      ),
      onChanged: (_) => onChanged(),
    );
  }
}

/// The arithmetic, laid out so a person can check the app rather than trust it.
class _Arithmetic extends StatelessWidget {
  const _Arithmetic({required this.reading});

  final InvoiceReading reading;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final difference = reading.differenceMinor;
    final matches = reading.totalsMatch;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Row(
                label: l10n.invoiceItemsSum,
                value: _money(reading.itemsSumMinor)),
            if (reading.taxSumMinor != 0)
              _Row(
                  label: l10n.invoiceTaxSum,
                  value: _money(reading.taxSumMinor)),
            if (reading.discountSumMinor != 0)
              _Row(
                label: l10n.invoiceDiscountSum,
                value: _money(-reading.discountSumMinor),
              ),
            const Divider(height: AppSpacing.lg),
            _Row(
              label: l10n.invoiceExpectedTotal,
              value: _money(reading.expectedTotalMinor),
              bold: true,
            ),
            if (reading.declaredTotalMinor != null)
              _Row(
                label: l10n.invoiceDeclaredTotal,
                value: _money(reading.declaredTotalMinor!),
              ),
            if (reading.declaredTotalMinor == null)
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  l10n.invoiceNoTotal,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.only(top: AppSpacing.sm),
                child: Text(
                  matches
                      ? l10n.invoiceMatches
                      : (difference! > 0
                          ? l10n.invoiceOverBy(_money(difference))
                          : l10n.invoiceUnderBy(_money(-difference))),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: matches
                        ? theme.colorScheme.primary
                        : theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.bold = false});

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = bold
        ? theme.textTheme.titleSmall
        : theme.textTheme.bodyMedium?.copyWith(color: AppColors.textSecondary);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(value,
              style: style?.copyWith(fontFeatures: const [
                FontFeature.tabularFigures(),
              ])),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.edit_note, size: 20, color: theme.colorScheme.secondary),
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium)),
        ],
      ),
    );
  }
}

/// `1250` to `12.50`. Always two decimals: a receipt is two decimals even when
/// the amount is whole, and `12.5` next to `12.50` looks like a different number.
String _asText(int minor) {
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

/// Reads what the person typed, in either digit block.
///
/// Returns null for anything that is not an amount, so a half-typed field is
/// simply left out of the sum rather than counted as zero — counting it as zero
/// would make the receipt look wrong while the person is still typing.
int? _parseAmount(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final normalised = StringBuffer();
  for (final rune in text.runes) {
    if (rune >= 0x30 && rune <= 0x39) {
      normalised.writeCharCode(rune);
    } else if (rune >= 0x0660 && rune <= 0x0669) {
      normalised.writeCharCode(0x30 + (rune - 0x0660));
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      normalised.writeCharCode(0x30 + (rune - 0x06F0));
    } else if (rune == 0x2E ||
        rune == 0x2C ||
        rune == 0x066B ||
        rune == 0x066C) {
      normalised.write('.');
    } else if (rune == 0x2D || rune == 0x2212) {
      normalised.write('-');
    }
  }
  final parsed = double.tryParse(normalised.toString());
  if (parsed == null) return null;
  // Rounded to the nearest minor unit rather than truncated: 12.505 typed by a
  // person rounding up should be 12.51, not 12.50.
  return (parsed * 100).round();
}

String _money(int minor) => _asText(minor);

String _kindLabel(AppLocalizations l10n, InvoiceLineKind kind) {
  switch (kind) {
    case InvoiceLineKind.item:
      return l10n.invoiceKindItem;
    case InvoiceLineKind.subtotal:
      return l10n.invoiceKindSubtotal;
    case InvoiceLineKind.tax:
      return l10n.invoiceKindTax;
    case InvoiceLineKind.discount:
      return l10n.invoiceKindDiscount;
    case InvoiceLineKind.total:
      return l10n.invoiceKindTotal;
    case InvoiceLineKind.other:
      return l10n.invoiceKindOther;
  }
}
