import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/invoice_reading.dart';
import 'package:rafiq/features/documents/invoice_confirm_screen.dart';
import 'package:rafiq/l10n/app_localizations.dart';

InvoiceReading _reading({
  required int? total,
  List<InvoiceLine>? lines,
}) =>
    InvoiceReading(
      lines: lines ??
          const [
            InvoiceLine(
                label: 'Milk', amountMinor: 400, kind: InvoiceLineKind.item),
            InvoiceLine(
                label: 'Bread', amountMinor: 600, kind: InvoiceLineKind.item),
          ],
      declaredTotalMinor: total,
      currency: 'SAR',
      problem: null,
    );

Future<void> _pump(WidgetTester tester, InvoiceReading reading,
    {void Function(InvoiceReading)? onConfirm}) async {
  await tester.pumpWidget(
    MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: InvoiceConfirmScreen(reading: reading, onConfirm: onConfirm),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the arithmetic is laid out, not summarised', (tester) async {
    // A person has to be able to see why the app says a receipt is wrong.
    await _pump(tester, _reading(total: 1000));
    expect(find.text('Items'), findsOneWidget);
    expect(find.text('Adds up to'), findsOneWidget);
    expect(find.text('Printed total'), findsOneWidget);
    expect(
        find.text('The lines agree with the printed total.'), findsOneWidget);
  });

  testWidgets('a receipt that overcharges says by how much', (tester) async {
    await _pump(tester, _reading(total: 1050));
    expect(
      find.text('The receipt charges 0.50 more than its lines add up to.'),
      findsOneWidget,
    );
  });

  testWidgets('a receipt that undercharges says by how much', (tester) async {
    await _pump(tester, _reading(total: 950));
    expect(
      find.text('The receipt charges 0.50 less than its lines add up to.'),
      findsOneWidget,
    );
  });

  testWidgets('with no printed total it says there is nothing to check',
      (tester) async {
    await _pump(tester, _reading(total: null));
    expect(
      find.textContaining('No total was found'),
      findsOneWidget,
    );
  });

  testWidgets('confirm is disabled when there is nothing to confirm',
      (tester) async {
    // An empty list would record an empty receipt.
    await _pump(tester, _reading(total: null, lines: const []));
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Confirm these numbers'),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('confirming hands back the corrected reading', (tester) async {
    InvoiceReading? confirmed;
    await _pump(tester, _reading(total: 1000),
        onConfirm: (reading) => confirmed = reading);

    await tester
        .tap(find.widgetWithText(FilledButton, 'Confirm these numbers'));
    await tester.pumpAndSettle();

    expect(confirmed, isNotNull);
    expect(confirmed!.declaredTotalMinor, 1000);
    expect(confirmed!.itemsSumMinor, 1000);
    expect(confirmed!.totalsMatch, isTrue);
  });

  testWidgets('a corrected amount changes the verdict', (tester) async {
    // The whole point: the app computes from what the person confirmed, not
    // from what the model guessed.
    InvoiceReading? confirmed;
    await _pump(tester, _reading(total: 1000),
        onConfirm: (reading) => confirmed = reading);

    // The first amount was read as 4.00; the paper says 5.00.
    final amountField = find.widgetWithText(TextField, '4.00');
    expect(amountField, findsOneWidget);
    await tester.enterText(amountField, '5.00');
    await tester.pumpAndSettle();

    // Now the lines add up to 11.00 against a printed 10.00, so the receipt
    // charges less than its lines explain.
    expect(
      find.textContaining('less than its lines add up to'),
      findsOneWidget,
    );

    await tester
        .tap(find.widgetWithText(FilledButton, 'Confirm these numbers'));
    await tester.pumpAndSettle();
    expect(confirmed!.itemsSumMinor, 1100);
    // Printed 10.00 minus an implied 11.00.
    expect(confirmed!.differenceMinor, -100);
  });

  testWidgets('discarding records nothing', (tester) async {
    var called = false;
    await _pump(tester, _reading(total: 1000), onConfirm: (_) => called = true);
    await tester.tap(find.widgetWithText(OutlinedButton, 'Discard'));
    await tester.pumpAndSettle();
    expect(called, isFalse);
  });

  testWidgets('a half-typed amount is not counted as zero', (tester) async {
    // Counting it as zero would make a correct receipt look wrong while the
    // person is still typing.
    await _pump(tester, _reading(total: 1000));
    final amountField = find.widgetWithText(TextField, '6.00');
    await tester.enterText(amountField, '6.');
    await tester.pumpAndSettle();
    // 6. parses as 6.00, so the sum still matches.
    expect(
      find.text('The lines agree with the printed total.'),
      findsOneWidget,
    );
  });

  testWidgets('a line can be removed from the sum', (tester) async {
    await _pump(tester, _reading(total: 1000));
    expect(find.text('Milk'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove this line').first);
    await tester.pumpAndSettle();
    expect(find.text('Milk'), findsNothing);
    // Removing the 4.00 line leaves 6.00 of lines against a printed 10.00, so
    // the receipt charges more than the remaining lines explain.
    expect(
      find.textContaining('more than its lines add up to'),
      findsOneWidget,
    );
  });

  testWidgets('Arabic-Indic digits typed by the person are read',
      (tester) async {
    await _pump(tester, _reading(total: 1000));
    final field = find.widgetWithText(TextField, '4.00');
    await tester.enterText(field, '٤.٠٠');
    await tester.pumpAndSettle();
    expect(
      find.text('The lines agree with the printed total.'),
      findsOneWidget,
    );
  });

  testWidgets('the disclosure that the app cannot know rates is always there',
      (tester) async {
    await _pump(tester, _reading(total: 1000));
    // It sits below the list, so it has to be scrolled to on a short screen.
    await tester.scrollUntilVisible(
      find.textContaining('does not know tax rates'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.textContaining('does not know tax rates'),
      findsOneWidget,
    );
  });
}
