import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/services/offline_translator.dart';
import '../../l10n/app_localizations.dart';

/// Translating a piece of text between the languages the app offers.
///
/// ## Why this is not the document translate tool
///
/// `DocumentOps.translate` asks the small language model to rewrite a page. That
/// is a paraphrase, it is slow, and on a 1B model it loses words. A translator
/// is a different job with a different model: ML Kit's language packs are
/// purpose-built for it, run on the CPU, and return in milliseconds. The two
/// coexist because they answer different questions: "rewrite this page in
/// Arabic" is the model's, "what does this sentence say" is this screen's.
///
/// ## The disclosure
///
/// The sheet at the bottom is permanent, not dismissible, and says the one true
/// thing: the words are translated on the phone, and the language pack is
/// downloaded once. [OfflineTranslator] will not fetch a pack without
/// `allowDownload`, and that only becomes true when the person presses the
/// download button in the dialog this screen raises. So the sentence on screen
/// stays true even the first time, which is the only time it matters.
///
/// ## Why the result keeps its status
///
/// [TranslationStatus.unchanged] is the dangerous one. ML Kit returns the input
/// unchanged when it cannot translate, and a screen that shows that text under a
/// "translation" heading has told the person their English paragraph is Arabic.
/// Every non-[TranslationStatus.translated] outcome gets its own sentence here.
class TranslateScreen extends StatefulWidget {
  const TranslateScreen({
    super.key,
    this.translator,
    this.initialText = '',
    this.initialFrom,
    this.initialTo,
    this.askBeforeDownload = true,
  });

  /// Test seam. Production builds the ML Kit backend.
  final OfflineTranslator? translator;

  final String initialText;

  /// Defaults to the app's language for [initialFrom] and the other one of the
  /// app's two for [initialTo], so the common case needs no picker at all.
  final String? initialFrom;
  final String? initialTo;

  /// False in tests that want the download path without a dialog in the way.
  final bool askBeforeDownload;

  @override
  State<TranslateScreen> createState() => _TranslateScreenState();
}

class _TranslateScreenState extends State<TranslateScreen> {
  late final OfflineTranslator _translator =
      widget.translator ?? OfflineTranslator();
  late final TextEditingController _input =
      TextEditingController(text: widget.initialText);

  late String _from;
  late String _to;
  TranslationResult? _result;
  bool _running = false;

  /// True while a language pack is being fetched. The spinner alone was the
  /// whole feedback on a phone with no connection: it turned forever, and
  /// nothing on screen said what it waited for. `translatePackWait` existed as a
  /// string with no one using it, which is how that got missed.
  bool _downloadingPack = false;

  /// True when the last attempt ended with a pack queued for Wi-Fi. On cellular
  /// Android does not fail this download, it waits - so the person needs a way
  /// to spend their data instead of being told to check a working connection.
  bool _waitingForWifi = false;

  @override
  void initState() {
    super.initState();
    final appIsArabic =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ar';
    final fallbackFrom = widget.initialFrom ?? (appIsArabic ? 'ar' : 'en');
    _from = OfflineTranslator.offers(fallbackFrom) ? fallbackFrom : 'en';
    final fallbackTo = widget.initialTo ?? (_from == 'ar' ? 'en' : 'ar');
    _to = OfflineTranslator.offers(fallbackTo) ? fallbackTo : 'en';
    if (_to == _from) {
      _to = _from == 'ar' ? 'en' : 'ar';
    }
  }

  @override
  void dispose() {
    _input.dispose();
    // The ML Kit translator holds a native handle. Closing it here is the only
    // place that happens, so leaving the screen does not leak it for the life of
    // the process.
    unawaited(_translator.dispose().catchError((Object _) {}));
    super.dispose();
  }

  Future<void> _run({bool allowDownload = false, bool wifiOnly = true}) async {
    final l10n = AppLocalizations.of(context)!;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final text = _input.text;
    if (text.trim().isEmpty) {
      setState(() => _result = TranslationResult(
            status: TranslationStatus.emptyInput,
            from: _from,
            to: _to,
          ));
      return;
    }

    setState(() {
      _running = true;
      _result = null;
      _waitingForWifi = false;
    });

    try {
      await _runInner(
        text: text,
        l10n: l10n,
        arabic: arabic,
        allowDownload: allowDownload,
        wifiOnly: wifiOnly,
      );
    } catch (_) {
      // A native translator that fails (OOM on a large block, a disposed
      // engine, a platform channel error) used to leave the button spinning
      // for the rest of the visit. Report it as a failure and let them retry.
      if (mounted) {
        setState(() {
          _running = false;
          _downloadingPack = false;
          _waitingForWifi = false;
          _result = TranslationResult(
            status: TranslationStatus.failed,
            from: _from,
            to: _to,
          );
        });
      }
    }
  }

  Future<void> _runInner({
    required String text,
    required AppLocalizations l10n,
    required bool arabic,
    required bool allowDownload,
    required bool wifiOnly,
  }) async {
    var result = await _translator.translate(
      text: text,
      from: _from,
      to: _to,
      allowDownload: allowDownload,
      wifiOnly: wifiOnly,
    );

    // A missing pack is a question, not an error. Asking here rather than on
    // entry means the person sees the download cost exactly when it applies,
    // and only after they asked to translate.
    if (result.status == TranslationStatus.packMissing && mounted) {
      final agreed = await _askDownload(l10n: l10n, arabic: arabic);
      // The screen may have been closed while the dialog was up; running the
      // download/translate afterwards would use a disposed native translator.
      if (!mounted) return;
      if (agreed) {
        // Name the wait before entering it: the download is the only step here
        // that can take a minute, and it is the only one that needs a network.
        setState(() => _downloadingPack = true);
        result = await _translator.translate(
          text: text,
          from: _from,
          to: _to,
          allowDownload: true,
          wifiOnly: wifiOnly,
        );
        if (mounted) setState(() => _downloadingPack = false);
      }
    }

    // The pack is queued for Wi-Fi on cellular. Offer the data option once,
    // explicitly, rather than leaving a two-minute wait to look like a fault.
    if (result.status == TranslationStatus.packNeedsWifi && mounted) {
      setState(() => _waitingForWifi = true);
      final useData = await _askUseData(l10n: l10n, arabic: arabic);
      if (!mounted) return;
      setState(() => _waitingForWifi = false);
      if (useData) {
        setState(() => _downloadingPack = true);
        result = await _translator.translate(
          text: text,
          from: _from,
          to: _to,
          allowDownload: true,
          wifiOnly: false,
        );
        if (mounted) setState(() => _downloadingPack = false);
      }
    }

    if (!mounted) return;
    setState(() {
      _running = false;
      // Declining the mobile-data question is a legitimate answer, and it used
      // to leave the "waiting for Wi-Fi" banner on screen over a result that
      // was not waiting for anything.
      _waitingForWifi = false;
      _downloadingPack = false;
      _result = result;
    });
  }

  /// Asks whether the pack may be fetched over mobile data.
  ///
  /// Google's own guidance is Wi-Fi unless the user says otherwise - this is
  /// that "otherwise", asked at the moment it costs something rather than buried
  /// in settings where it would be found only after the wait.
  Future<bool> _askUseData({
    required AppLocalizations l10n,
    required bool arabic,
  }) async {
    if (!widget.askBeforeDownload) return true;

    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.translatePackUseDataTitle),
        content: Text(l10n.translatePackUseDataBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.translatePackUseData),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  Future<bool> _askDownload({
    required AppLocalizations l10n,
    required bool arabic,
  }) async {
    String name(String code) {
      final language = kTranslationLanguages.firstWhere(
        (l) => l.code == code,
        orElse: () => TranslationLanguage(code, code, code),
      );
      return language.label(arabic: arabic);
    }

    if (!widget.askBeforeDownload) return true;

    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.translatePackAskTitle),
        content: Text(l10n.translatePackAskBody(
          name(_from),
          name(_to),
        )),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.translatePackDownload),
          ),
        ],
      ),
    );
    return answer ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final result = _result;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.translateTitle),
        actions: [
          IconButton(
            tooltip: l10n.translateClear,
            onPressed: _running
                ? null
                : () {
                    _input.clear();
                    setState(() => _result = null);
                  },
            icon: const Icon(Icons.clear_all_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.translateSubtitle, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _LanguageField(
                  label: l10n.translateFrom,
                  value: _from,
                  arabic: arabic,
                  enabled: !_running,
                  // Excluding the other side keeps an impossible request out of
                  // reach instead of showing an error after the fact.
                  exclude: _to,
                  onChanged: (code) => setState(() => _from = code),
                ),
              ),
              const SizedBox(width: 12),
              Icon(Icons.arrow_forward_rounded,
                  color: theme.colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(
                child: _LanguageField(
                  label: l10n.translateTo,
                  value: _to,
                  arabic: arabic,
                  enabled: !_running,
                  exclude: _from,
                  onChanged: (code) => setState(() => _to = code),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _input,
            readOnly: _running,
            minLines: 5,
            maxLines: 12,
            textDirection: _directionFor(_from),
            decoration: InputDecoration(
              hintText: l10n.translateInputHint,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _running ? null : () => _run(),
            icon: const Icon(Icons.translate_rounded),
            label: Text(l10n.translateAction),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.translatePackNote,
            style: theme.textTheme.bodySmall,
          ),
          if (_running) ...[
            const SizedBox(height: 20),
            const Center(child: CircularProgressIndicator()),
            if (_downloadingPack) ...[
              const SizedBox(height: 12),
              Center(
                child: Text(
                  l10n.translatePackWait,
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (_waitingForWifi) ...[
              const SizedBox(height: 12),
              Text(
                l10n.translatePackWaitWifi,
                style: theme.textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
          ],
          if (result != null) ...[
            const SizedBox(height: 20),
            _ResultCard(
                result: result, l10n: l10n, direction: _directionFor(_to)),
          ],
        ],
      ),
    );
  }

  /// A rough direction for the field, so an Arabic paragraph is not typed into a
  /// left-to-right box. Only the languages that are right-to-left are listed;
  /// everything else is left-to-right, which is the default.
  static TextDirection _directionFor(String code) {
    const rtl = {'ar', 'ur', 'fa', 'he'};
    return rtl.contains(code) ? TextDirection.rtl : TextDirection.ltr;
  }
}

/// One of the two language pickers.
class _LanguageField extends StatelessWidget {
  const _LanguageField({
    required this.label,
    required this.value,
    required this.arabic,
    required this.onChanged,
    required this.exclude,
    this.enabled = true,
  });

  final String label;
  final String value;
  final bool arabic;
  final ValueChanged<String> onChanged;

  /// False while a translation is in flight, so the language the result was
  /// requested for cannot change under it.
  final bool enabled;

  /// The code that must not be offered, because it is the other side.
  final String exclude;

  @override
  Widget build(BuildContext context) {
    final options = kTranslationLanguages
        .where((language) => language.code != exclude)
        .toList(growable: false);
    return DropdownButtonFormField<String>(
      initialValue:
          options.any((l) => l.code == value) ? value : options.first.code,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
      items: [
        for (final language in options)
          DropdownMenuItem(
            value: language.code,
            child: Text(
              language.label(arabic: arabic),
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: enabled
          ? (code) {
              if (code != null) onChanged(code);
            }
          : null,
    );
  }
}

/// The translated text, or the sentence that explains why there is none.
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.result,
    required this.l10n,
    required this.direction,
  });

  final TranslationResult result;
  final AppLocalizations l10n;
  final TextDirection direction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = _message();
    final showText = message == null && result.text.isNotEmpty;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  result.status.ok
                      ? Icons.check_circle_outline_rounded
                      : Icons.info_outline_rounded,
                  size: 18,
                  color: result.status.ok
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 8),
                Text(
                  l10n.translateResultTitle,
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (message != null)
              Text(message, style: theme.textTheme.bodyMedium)
            else if (showText)
              SelectableText(
                result.text,
                textDirection: direction,
                style: theme.textTheme.bodyLarge,
              ),
            if (result.status == TranslationStatus.partial) ...[
              const SizedBox(height: 12),
              Text(
                // Shown *under* the text it qualifies, in the warning colour,
                // because a partial translation read as complete is a wrong
                // answer rather than a short one.
                l10n.translatePartial(result.okChunks, result.chunks),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// The sentence for a non-text outcome, or null when there is text to show.
  String? _message() {
    return switch (result.status) {
      TranslationStatus.translated => null,
      TranslationStatus.partial => null,
      TranslationStatus.unchanged => l10n.translateUnchanged,
      TranslationStatus.sameLanguage => l10n.translateSameLanguage,
      TranslationStatus.emptyInput => l10n.translateEmptyInput,
      TranslationStatus.unsupported => l10n.translateUnsupported,
      TranslationStatus.packMissing => l10n.translatePackMissing,
      TranslationStatus.packDownloadFailed => l10n.translatePackFailed,
      TranslationStatus.packNeedsWifi => l10n.translatePackWaitWifi,
      TranslationStatus.failed => l10n.translateFailed,
    };
  }
}
