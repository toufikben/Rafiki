import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';

/// Asks for the 4-digit parent PIN. With [confirm], asks twice (setting a
/// new PIN). Returns the PIN, or null when cancelled.
Future<String?> askParentPin(
  BuildContext context, {
  required String title,
  bool confirm = false,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final first = TextEditingController();
  final second = TextEditingController();
  String? error;
  final pin = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        InputDecoration deco(String label) => InputDecoration(
              labelText: label,
              counterText: '',
              errorText: label == l10n.pinRepeat ? error : null,
            );
        Widget field(TextEditingController c, String label, {bool autofocus = false}) => TextField(
              controller: c,
              autofocus: autofocus,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 4,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: deco(label),
            );
        return AlertDialog(
          title: Text(title),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              field(first, l10n.pinEnter, autofocus: true),
              if (confirm) field(second, l10n.pinRepeat),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l10n.cancel)),
            FilledButton(
              onPressed: () {
                if (first.text.length != 4) return;
                if (confirm && first.text != second.text) {
                  setState(() => error = l10n.pinMismatch);
                  return;
                }
                Navigator.pop(ctx, first.text);
              },
              child: Text(l10n.save),
            ),
          ],
        );
      },
    ),
  );
  first.dispose();
  second.dispose();
  return pin;
}
