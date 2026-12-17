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
/// ## Why two lists instead of one
///
/// The pinned block is the two languages the app itself is written in; the
/// rest sit behind a collapsed "More languages" row. It is still one complete
/// list — nothing was deleted — but the common case (Arabic app, Arabic pet)
/// is now one tap from the top instead of a scroll through thirty rows.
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
    // The app's own two languages, shown as plain buttons above the long
    // list. The owner's complaint was that choosing Arabic took scrolling
    // through thirty rows and looked different every time — the two
    // languages that 99% of people want should be one tap away and always
    // in the same place.
    const pinned = <String>['ar', 'en'];
    final pinnedOptions = <SpokenLanguageOption>[
      for (final code in pinned)
        for (final option in kSpokenLanguageOptions)
          if (option.code == code) option,
    ];
    final rest =
        kSpokenLanguageOptions.where((o) => !pinned.contains(o.code)).toList();

    // One row shape for every language, including the two pinned ones: same
    // indent, same radio size, same subtitle rule. The previous version made
    // the pinned rows look like a different control from the rest, which is
    // what made the dialog feel like two lists stacked on top of each other.
    //
    // [showFallbackMark] is only true for the long list: when the downloaded
    // voice cannot say a language, the row carries a small phone icon so the
    // choice is not a surprise on the first sentence. The pinned languages
    // are long-form supported, so the mark never applies to them.
    Widget radio(
      String value,
      String title, {
      String? subtitle,
      bool showFallbackMark = false,
    }) =>
        ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16),
          leading: Icon(
            selected == value
                ? Icons.radio_button_checked
                : Icons.radio_button_unchecked,
            size: 20,
          ),
          title: Text(title),
          subtitle: subtitle == null ? null : Text(subtitle),
          trailing: showFallbackMark
              ? Tooltip(
                  message: l10n.speakLanguageFallback,
                  child: Icon(
                    Icons.phone_in_talk_outlined,
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                )
              : null,
          onTap: () => Navigator.pop(context, value),
        );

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
            radio(
              VoiceLanguageStore.automatic,
              l10n.speakLanguageAuto,
              subtitle: l10n.speakLanguageAutoHint,
            ),
            const Divider(height: 1),
            for (final option in pinnedOptions)
              radio(
                option.code,
                option.label(arabic),
                subtitle: option.nativeName == option.englishName
                    ? null
                    : (arabic ? option.englishName : option.nativeName),
              ),
            const Divider(height: 1),
            // Everything else, collapsed. The list is still complete — a
            // person learning Japanese must be able to find it — but it is
            // no longer the first thing the eye lands on.
            ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16),
              childrenPadding: EdgeInsets.zero,
              leading: const Icon(Icons.language, size: 20),
              title: Text(l10n.speakLanguageMore),
              subtitle: Text('${rest.length}'),
              children: [
                for (final option in rest)
                  radio(
                    option.code,
                    option.label(arabic),
                    subtitle: option.nativeName == option.englishName
                        ? null
                        : (arabic ? option.englishName : option.nativeName),
                    showFallbackMark:
                        showFallbackNote && !option.supportedByNaturalVoice,
                  ),
              ],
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
