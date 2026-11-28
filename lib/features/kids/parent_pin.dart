import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';

/// Asks for the 4-digit parent PIN. With [confirm], asks twice (setting a
/// new PIN). Returns the PIN, or null when cancelled.
Future<String?> askParentPin(
  BuildContext context, {
  required String title,
  bool confirm = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _PinDialog(title: title, confirm: confirm),
  );
}

/// The dialog owns its text controllers and disposes them only when it is
/// really gone: disposing them as soon as `showDialog` returned (while the
/// dialog was still animating out) broke the widget tree.
class _PinDialog extends StatefulWidget {
  const _PinDialog({required this.title, required this.confirm});
  final String title;
  final bool confirm;

  @override
  State<_PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<_PinDialog> {
  final TextEditingController _first = TextEditingController();
  final TextEditingController _second = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController c, String label,
          {bool autofocus = false, String? error}) =>
      TextField(
        controller: c,
        autofocus: autofocus,
        obscureText: true,
        keyboardType: TextInputType.number,
        maxLength: 4,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: InputDecoration(
            labelText: label, counterText: '', errorText: error),
      );

  void _submit() {
    final l10n = AppLocalizations.of(context)!;
    if (_first.text.length != 4) return;
    if (widget.confirm && _first.text != _second.text) {
      setState(() => _error = l10n.pinMismatch);
      return;
    }
    Navigator.pop(context, _first.text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field(_first, l10n.pinEnter, autofocus: true),
          if (widget.confirm) _field(_second, l10n.pinRepeat, error: _error),
        ],
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(l10n.cancel)),
        FilledButton(onPressed: _submit, child: Text(l10n.save)),
      ],
    );
  }
}
