import 'package:flutter/material.dart';

import '../../ai/voice_language_store.dart';
import '../../l10n/app_localizations.dart';

/// The dialog that chooses which of the downloaded voice's 31 languages the pet
/// speaks.
///
/// ## Why this is a widget and not a private method on the settings screen
///
/// The list is the part that can be wrong: a language offered here that the
/// model cannot say is a promise the app breaks on the first sentence, and a
/// language the model *can* say that is missing here is a feature nobody finds.
/// Both are testable only if the dialog can be pumped on its own, without the
/// settings screen's database, providers and platform channels.
///
/// ## Why the list scrolls
///
/// The first version put 31 rows straight into a `SimpleDialog`. That widget
/// lays its children out in a `Column`, so on a phone the bottom of the list —
/// Vietnamese, Ukrainian, Turkish — was simply cut off, and Flutter reported an
/// overflow rather than making the rest reachable. A language you cannot scroll
/// to is a language the app does not have, so the body is a bounded-height
/// `ListView` instead.
///
/// ## What it deliberately does not do
///
/// It does not install the voice, does not check whether it is installed, and
/// does not decide the fallback. It answers one question — which language —
/// and the caller stores the answer.
class SpokenLanguageDialog extends StatelessWidget {
  const SpokenLanguageDialog({
    super.key,
    required this.selected,
    this.showFallbackNote = false,
  });

  /// The current choice: a code, or [VoiceLanguageStore.automatic].
  final String selected;

  /// True when the downloaded voice is installed, so a language it cannot say
  /// would actually be read by the phone voice and saying so is useful.
  final bool showFallbackNote;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final theme = Theme.of(context);
    // Cap the height so the dialog never grows past the screen on a small
    // phone: 0.72 of the viewport leaves room for the title and the note.
    final maxHeight = MediaQuery.sizeOf(context).height * 0.72;

    return AlertDialog(
      title: Text(l10n.speakLanguageTitle),
      contentPadding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
      content: SizedBox(
        width: double.maxFinite,
        height: maxHeight,
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                l10n.speakLanguageDesc,
                style: theme.textTheme.bodySmall,
              ),
            ),
            ListTile(
              dense: true,
              leading: Icon(
                selected == VoiceLanguageStore.automatic
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                size: 20,
              ),
              title: Text(l10n.speakLanguageAuto),
              onTap: () => Navigator.pop(context, VoiceLanguageStore.automatic),
            ),
            const Divider(height: 1),
            for (final option in kSpokenLanguageOptions)
              ListTile(
                dense: true,
                leading: Icon(
                  selected == option.code
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 20,
                ),
                // The interface language decides which name is the headline and
                // which is the help line. The first version put the English
                // name in the subtitle in an English interface too, so a row
                // read "Vietnamese" twice and the second line helped nobody.
                title: Text(option.label(arabic)),
                subtitle: option.nativeName == option.englishName
                    ? null
                    : Text(arabic ? option.englishName : option.nativeName),
                trailing: showFallbackNote && !option.supportedByNaturalVoice
                    ? Tooltip(
                        message: l10n.speakLanguageFallback,
                        child: Icon(
                          Icons.phone_in_talk_outlined,
                          size: 18,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      )
                    : null,
                onTap: () => Navigator.pop(context, option.code),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: Text(
                l10n.speakLanguageInterfaceNote,
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
      ],
    );
  }
}

/// Shows [SpokenLanguageDialog] and returns the chosen code, or null when the
/// person dismissed it without choosing.
Future<String?> showSpokenLanguageDialog(
  BuildContext context, {
  required String selected,
  bool showFallbackNote = false,
}) =>
    showDialog<String>(
      context: context,
      builder: (_) => SpokenLanguageDialog(
        selected: selected,
        showFallbackNote: showFallbackNote,
      ),
    );
