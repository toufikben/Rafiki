/// Reading a document out loud, without pretending the phone can read anything.
///
/// Two rules decide everything here:
///
/// 1. **The language is the text's, not the interface's.** A person reading an
///    English contract in an Arabic interface must hear English, or the voice
///    reads Latin letters with Arabic phonetics and the result is unusable. The
///    language is taken from the first few hundred characters of the text
///    itself.
/// 2. **A long page is not one utterance.** Handing a TTS engine forty thousand
///    characters either fails outright on Android's binder limit or produces
///    one unbroken stream nobody can follow. The text is cut at sentence ends
///    into chunks the engine can say, and the person can stop between them.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../../ai/chat_language.dart';
import '../../l10n/app_localizations.dart';
import '../../services/voice_service.dart';

/// The BCP-47 tag to read [text] in.
///
/// Arabic script or not, decided on the text. Short strings that carry no
/// letters at all (`— 12 —`, a page number) fall back to the interface
/// language, which is the only signal left.
String documentSpeakLang(String text, {required bool uiArabic}) {
  final sample = text.length <= 600 ? text : text.substring(0, 600);
  final detected = ChatLanguageDetector.detect(sample);
  return switch (detected) {
    ChatLanguage.arabic => 'ar',
    ChatLanguage.english => 'en',
    ChatLanguage.unknown => uiArabic ? 'ar' : 'en',
  };
}

/// Cuts [text] into pieces a speech engine can say.
///
/// Split at `.`/`؟`/`!`/newline where possible, then at a space, then hard. The
/// hard cut exists because a page of unbroken Arabic without punctuation is
/// real, and refusing to speak it would be a silent failure.
List<String> speechChunks(String text, {int maxChars = 600}) {
  final clean = text.replaceAll(RegExp(r'\r\n?'), '\n').trim();
  if (clean.isEmpty) return const [];
  final chunks = <String>[];
  var start = 0;
  while (start < clean.length) {
    var end = (start + maxChars).clamp(0, clean.length);
    if (end < clean.length) {
      final window = clean.substring(start, end);
      final boundary = _lastBoundary(window);
      if (boundary > maxChars ~/ 3) {
        end = start + boundary + 1;
      } else {
        final space = window.lastIndexOf(' ');
        if (space > maxChars ~/ 3) end = start + space + 1;
      }
    }
    final piece = clean.substring(start, end).trim();
    if (piece.isNotEmpty) chunks.add(piece);
    start = end;
  }
  return chunks;
}

int _lastBoundary(String window) {
  var best = -1;
  for (final mark in const ['.', '؟', '!', '\n', '。', '؛']) {
    final at = window.lastIndexOf(mark);
    if (at > best) best = at;
  }
  return best;
}

/// A speaker in an app bar: reads [text] aloud, and stops when pressed again.
///
/// Owns no state beyond "am I talking", because the voice service already owns
/// the audio and the fallbacks. Two screens showing the same document do not
/// fight each other: pressing play anywhere stops whatever was speaking, since
/// the natural voice engine is a single instance with one player.
class DocumentSpeakButton extends StatefulWidget {
  const DocumentSpeakButton({
    super.key,
    required this.text,
    this.label,
  });

  /// What to read. Empty disables the button rather than failing on tap.
  final String Function() text;

  /// Optional caption used when the button is drawn as a chip instead of an
  /// app-bar icon.
  final String? label;

  @override
  State<DocumentSpeakButton> createState() => _DocumentSpeakButtonState();
}

class _DocumentSpeakButtonState extends State<DocumentSpeakButton> {
  bool _speaking = false;
  int _run = 0;

  @override
  void dispose() {
    // Leaving the screen must stop the voice: a page read aloud that keeps
    // talking on the chat screen is the phone talking to itself.
    unawaited(_stop());
    super.dispose();
  }

  Future<void> _stop() async {
    _run++;
    await VoiceService.instance.stopSpeaking();
    if (mounted) setState(() => _speaking = false);
  }

  Future<void> _speak() async {
    if (_speaking) {
      await _stop();
      return;
    }
    final text = widget.text().trim();
    if (text.isEmpty) return;
    setState(() => _speaking = true);
    final run = ++_run;
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    final lang = documentSpeakLang(text, uiArabic: arabic);
    final voice = VoiceService.instance;
    for (final chunk in speechChunks(text)) {
      if (run != _run || !mounted) return;
      await voice.speakIn(chunk, lang: lang, pitch: 1.0, rate: 0.5);
      // The engines queue asynchronously; a short gap keeps the next chunk
      // from being swallowed by a `stop()` the previous one issues on start.
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    if (run != _run || !mounted) return;
    setState(() => _speaking = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final label = widget.label;
    if (label == null) {
      return IconButton(
        tooltip: _speaking ? l10n.documentListenStop : l10n.documentListen,
        icon: Icon(_speaking
            ? Icons.stop_circle_outlined
            : Icons.volume_up_rounded),
        onPressed: _speak,
      );
    }
    return OutlinedButton.icon(
      onPressed: _speak,
      icon: Icon(
        _speaking ? Icons.stop_circle_outlined : Icons.volume_up_rounded,
        size: 18,
      ),
      label: Text(_speaking ? l10n.documentListenStop : label),
    );
  }
}
