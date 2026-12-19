import 'dart:async';
import 'dart:collection';
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../ai/natural_voice_engine.dart';
import '../ai/natural_voice_manifest.dart';
import '../ai/piper_voice_engine.dart';
import '../ai/piper_voice_manifest.dart';
import '../ai/voice_language.dart';
import '../ai/voice_language_store.dart';
import '../ai/voice_tone.dart';
import '../ai/voice_turn.dart';
import '../core/utils/diag_log.dart';
import 'silence_detector.dart';

/// Talking with the pet out loud: the phone's own speech recognizer for the
/// user's voice and the phone's own TTS engine, pitched up, for the pet's.
///
/// Both run through Android's built-in services, so there is nothing to
/// download and nothing leaves the device beyond what the system recognizer
/// itself does (most recent Android phones recognise Arabic and English
/// on-device).
class VoiceService {
  VoiceService._();
  static final VoiceService instance = VoiceService._();

  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _sttReady = false;
  bool _ttsReady = false;

  // The neural path is optional and lazily created. Constructing an AudioPlayer
  // or reading the documents directory in a unit test would need platform
  // channels, so nothing here runs unless a voice was actually installed.
  AudioPlayer? _naturalPlayer;
  NaturalVoiceEngine? _naturalEngine;
  PiperVoiceEngine? _piperEngine;
  String? _lastSpokenFile;

  /// Bumped by every new utterance and by [stopSpeaking]: a playback chain
  /// started by an older utterance sees the mismatch after its current
  /// chunk and stops instead of talking over the new one.
  int _speakGeneration = 0;

  /// Completed by the player's completion event (or by [stopSpeaking]) so
  /// the chunk chain can advance to the next WAV file.
  Completer<void>? _playDone;

  /// True while the microphone is open.
  final ValueNotifier<bool> listening = ValueNotifier<bool>(false);

  /// True while the pet is speaking.
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);

  /// 0..1 microphone level while listening, for the UI to pulse with.
  final ValueNotifier<double> level = ValueNotifier<double>(0);

  /// 0..1 how close the silence detector is to closing the microphone.
  ///
  /// Zero until speech has actually been heard: before that there is nothing to
  /// count down to, because the app is waiting for the person to start rather
  /// than for them to finish.
  final ValueNotifier<double> silenceProgress = ValueNotifier<double>(0);

  /// The speech gate the last turn actually used, 0..1.
  ///
  /// Exposed because a fixed 0.10 was the defect: in a noisy room every sample
  /// cleared it and the turn ran to the thirty-second ceiling. The gate now rises
  /// with the room, and this is the number it rose to — without it, "it works in
  /// a noisy room" is a claim rather than a measurement.
  final ValueNotifier<double> lastSpeechGate = ValueNotifier<double>(0);

  /// The room level the last turn learned, 0..1.
  final ValueNotifier<double> lastNoiseFloor = ValueNotifier<double>(0);

  /// True when the recogniser is closing because the person stopped talking
  /// rather than because they tapped the mic again.
  final ValueNotifier<bool> endedBySilence = ValueNotifier<bool>(false);

  /// How the last spoken turn sounded, from the level stream only.
  ///
  /// `N-06`: read from loudness, variation and pace. No transcript is kept, no
  /// word is inspected, and the result is never shown to the person — it only
  /// decides whether the pet answers calmly or matches a quiet voice.
  final ValueNotifier<VoiceTone> lastTone = ValueNotifier<VoiceTone>(
    VoiceTone.steady,
  );

  /// The last recogniser error ("error_no_match" = it heard sound but no
  /// words, "error_network" = no internet and no offline language pack).
  final ValueNotifier<String?> lastError = ValueNotifier<String?>(null);

  final Map<bool, String?> _bestLocale = <bool, String?>{};

  static const Set<String> _arabCountries = {
    'DZ',
    'MA',
    'TN',
    'LY',
    'EG',
    'SD',
    'MR',
    'SA',
    'AE',
    'QA',
    'KW',
    'BH',
    'OM',
    'YE',
    'IQ',
    'SY',
    'JO',
    'LB',
    'PS',
  };

  /// For people who speak both languages (an Arabic app, or an English app
  /// in an Arab country), the recogniser listens in Arabic: a phone set to
  /// English in Algeria still gets spoken to in Arabic, and an English
  /// recogniser returns nothing for "رفيق اقفز". (Switching language after
  /// a session without words made background noise flip it to English.)
  /// English commands still work: the Arabic recogniser writes them in
  /// Arabic letters ("جامب"), which the command lists include.
  bool? _nextArabic;
  bool _bilingualSession = false;

  /// The user's choice for spoken commands: auto, ar or en.
  String voiceLanguage = 'auto';

  /// Which language the pet *speaks*, as a BCP-47 tag, or `'auto'` to follow
  /// the app language.
  ///
  /// Distinct from [voiceLanguage], which decides what the recogniser listens
  /// for. A person may want Arabic input with an English pet, and the menus
  /// being Arabic does not mean the animal must be.
  String speakLanguage = 'auto';

  /// The tag [speak] should use for a call site that only knows `arabic`.
  ///
  /// This is the single place the preference is applied, so the ~15 existing
  /// `speak(text, arabic: …)` call sites keep working and none of them has to
  /// learn about 31 languages.
  String resolveSpeakLanguage({required bool arabic}) {
    final preference = speakLanguage.trim();
    if (preference.isEmpty || preference == 'auto') {
      return SpokenLanguage.forArabicFlag(arabic);
    }
    return preference;
  }

  bool _primaryArabic(bool uiArabic) => switch (voiceLanguage) {
        'ar' => true,
        'en' => false,
        _ => _voiceArabic(uiArabic),
      };

  /// The last language the detector was confident about, this session.
  ///
  /// Evidence, never a lever: [recognizerLocale] consults it only when the
  /// person has not pinned a language, and only when it is decisive. Held here
  /// rather than in the screen so a second listening window in the same
  /// conversation does not have to be told again.
  SpeechLanguageGuess? _detectedLanguage;

  /// Called with the recogniser's own language verdict, when it offers one.
  ///
  /// Android's `SpeechRecognizer` does not report a language for a single
  /// short utterance, so this is normally fed by whatever the caller has
  /// (a `SpokenLanguageIdentification` result, or a transcript that is plainly
  /// one script). It is deliberately cheap and forgiving: a weak guess is
  /// recorded and then ignored by the policy.
  void noteDetectedLanguage(String tag, double confidence) {
    _detectedLanguage = SpeechLanguageGuess(
      tag: SpokenLanguage.primary(tag),
      confidence: confidence.clamp(0.0, 1.0),
    );
  }

  /// Forgets the detected language, for a new conversation or a wipe.
  void forgetDetectedLanguage() => _detectedLanguage = null;

  /// Learns the language from words just heard, by their script.
  ///
  /// Called by [listen] on every final result and by the home screen's own
  /// recogniser window, so `auto` mode follows what the person actually
  /// speaks instead of the phone's region. A fragment with no clear script
  /// changes nothing.
  void noteHeardLanguage(String words) {
    final guess = guessLanguageFromScript(words);
    if (guess != null) {
      _detectedLanguage = guess;
    }
  }

  /// A one-shot language for the next listening window only.
  ///
  /// Set when a window dies with error 2/13 ("no network / no offline pack"
  /// for the language it tried): the caller asks for the *other* language
  /// once, so an Arabic window on a phone without the Arabic pack retries in
  /// English instead of failing the same way every time. Honoured only in
  /// `auto` mode — a pinned choice in Settings is never silently undone —
  /// and consumed by the next [recognizerLocale] call.
  String? _nextListenOverride;

  void listenNextIn(String primaryLanguage) {
    _nextListenOverride = primaryLanguage;
  }

  /// The current [listen] caller's error sink, if it gave one.
  ValueChanged<String>? _listenOnError;

  /// What the policy says to listen for, given the settings and the evidence.
  ///
  /// Exposed so the diagnostics screen and the tests can ask the same question
  /// the recogniser asks, instead of re-deriving it.
  String plannedListeningLanguage({required bool uiArabic}) {
    final pinned = switch (voiceLanguage) {
      'ar' => 'ar',
      'en' => 'en',
      _ => null,
    };
    return nextListeningLanguage(
      pinned: pinned,
      guess: _detectedLanguage,
      fallback: SpokenLanguage.forArabicFlag(_voiceArabic(uiArabic)),
    );
  }

  /// The recogniser locale for the next listening window.
  ///
  /// In `auto` mode a decisive language guess wins over the app's own language.
  /// That is the case the old rule got wrong: an Arabic phone whose owner says
  /// "open the camera" in English heard nothing, because the recogniser was
  /// listening for Arabic and the sentence had no Arabic in it. A pinned choice
  /// still wins over any guess — see `nextListeningLanguage`.
  Future<String> recognizerLocale(bool uiArabic) async {
    // A one-shot retry language (see [listenNextIn]) wins over the policy
    // for this window only, and only when the person has not pinned one.
    final override = _nextListenOverride;
    _nextListenOverride = null;
    final pinned = voiceLanguage == 'ar' || voiceLanguage == 'en';
    final planned = (override != null && !pinned)
        ? override
        : plannedListeningLanguage(uiArabic: uiArabic);
    final arabic = planned == 'ar';
    return await _localeFor(arabic) ?? (arabic ? 'ar-SA' : 'en-US');
  }

  /// In auto mode, the other language the recogniser should also expect,
  /// so "Rafiq, jump!" and "رفيق اقفز" both come out right.
  Future<List<String>> extraLanguages(bool uiArabic) async {
    if (voiceLanguage == 'ar' || voiceLanguage == 'en') return const [];
    final other = !_primaryArabic(uiArabic);
    final locale = await _localeFor(other);
    return [locale ?? (other ? 'ar-SA' : 'en-US')];
  }

  /// Which recogniser to use, given the app's language.
  bool _voiceArabic(bool uiArabic) {
    final country = PlatformDispatcher.instance.locale.countryCode ?? '';
    _bilingualSession = uiArabic || _arabCountries.contains(country);
    if (!_bilingualSession) return false;
    return _nextArabic ??= true;
  }

  /// The recogniser locale that fits best: the exact Arabic of this country
  /// (ar-DZ, ar-SA…) or US English, from what the phone actually offers.
  /// A bare "ar" made some recognisers return nothing.
  Future<String?> _localeFor(bool arabic) async {
    if (_bestLocale.containsKey(arabic)) return _bestLocale[arabic];
    String? pick;
    try {
      final locales = await _stt.locales();
      final ids = locales.map((l) => l.localeId.replaceAll('_', '-')).toList();
      final country = PlatformDispatcher.instance.locale.countryCode;
      final wanted = arabic
          ? ['ar-${country ?? ''}', 'ar-SA', 'ar-EG', 'ar-AE', 'ar']
          : ['en-US', 'en-GB', 'en-${country ?? ''}', 'en'];
      for (final w in wanted) {
        final hit =
            ids.where((id) => id.toLowerCase() == w.toLowerCase()).firstOrNull;
        if (hit != null) {
          pick = hit;
          break;
        }
      }
      pick ??= ids
          .where((id) => id.toLowerCase().startsWith(arabic ? 'ar' : 'en'))
          .firstOrNull;
    } catch (_) {}
    pick ??= arabic ? 'ar-SA' : 'en-US';
    _bestLocale[arabic] = pick;
    return pick;
  }

  Future<bool> _initStt() async {
    if (_sttReady) return true;
    try {
      _sttReady = await _stt.initialize(
        onStatus: (status) {
          listening.value = status == 'listening';
        },
        onError: (error) {
          listening.value = false;
          lastError.value = error.errorMsg;

          debugPrint('Speech error: ${error.errorMsg}');
          DiagLog.event('speech: ${error.errorMsg}');
          _listenOnError?.call(error.errorMsg);
        },
      );
    } catch (error) {
      debugPrint('Speech init failed: $error');
      _sttReady = false;
    }
    return _sttReady;
  }

  Future<void> _initTts() async {
    if (_ttsReady) return;
    _tts.setStartHandler(() => speaking.value = true);
    _tts.setCompletionHandler(() => speaking.value = false);
    _tts.setCancelHandler(() => speaking.value = false);
    _tts.setErrorHandler((_) => speaking.value = false);
    _ttsReady = true;
  }

  /// Whether speech recognition exists on this phone at all.
  Future<bool> get canListen => _initStt();

  /// Whoever else records the microphone (the home screen's whistle and
  /// clap ear) registers here to step aside: Android gives the microphone to
  /// one recorder at a time, and the system recogniser would hear silence.
  VoidCallback? onMicNeeded;
  VoidCallback? onMicFree;

  void _micFreeWhenDone() {
    void done() {
      if (listening.value) return;
      listening.removeListener(done);
      onMicFree?.call();
    }

    if (listening.value) {
      listening.addListener(done);
    } else {
      onMicFree?.call();
    }
  }

  /// Listens once. [onPartial] receives the words as they are recognised,
  /// [onFinal] the finished sentence (possibly empty when nothing was heard).
  Future<bool> listen({
    required bool arabic,
    required ValueChanged<String> onPartial,
    required ValueChanged<String> onFinal,
    bool command = false,
    ValueChanged<String>? onError,
  }) async {
    if (!await _initStt()) return false;
    _listenOnError = onError;
    await stopSpeaking();
    if (onMicNeeded != null) {
      onMicNeeded!.call();
      // Give the other recorder a moment to release the microphone.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    lastError.value = null;
    endedBySilence.value = false;
    silenceProgress.value = 0;
    // `N-06`: tone from loudness and pace, never from words.
    final toneAnalyser = VoiceToneAnalyser();
    final turnClock = Stopwatch()..start();
    lastTone.value = VoiceTone.steady;
    // `N-14`: the platform's `pauseFor` counts seconds without a recognition
    // result, which is not the same as seconds without speech. This detector
    // reads the level stream instead, so a person who pauses to think is not
    // cut off mid-sentence and a noisy room cannot hold the mic open.
    final silence = SilenceDetector(
      silenceFor: Duration(seconds: command ? 1 : 2),
    );
    final locale = await recognizerLocale(arabic);
    debugPrint('Speech: listening in $locale');
    var finished = false;
    await _stt.listen(
      onResult: (SpeechRecognitionResult result) {
        onPartial(result.recognizedWords);
        if (result.finalResult && !finished) {
          finished = true;
          listening.value = false;
          lastTone.value = toneAnalyser.tone();
          // Evidence for the next window: in auto mode the recogniser
          // should follow the language just spoken, not the phone region.
          noteHeardLanguage(result.recognizedWords);
          onFinal(result.recognizedWords.trim());
        }
      },
      onSoundLevelChange: (db) {
        // Android reports roughly -2..10 dB.
        final normalised = ((db + 2) / 12).clamp(0.0, 1.0);
        level.value = normalised;
        toneAnalyser.add(normalised, turnClock.elapsed);
        if (silence.feed(normalised, DateTime.now())) {
          silenceProgress.value = 1;
          endedBySilence.value = true;
          lastSpeechGate.value = silence.threshold;
          lastNoiseFloor.value = silence.noiseFloor;
          // Ending the recogniser makes it deliver its final result, which
          // carries whatever it did hear. Nothing is invented here: an empty
          // final result stays empty and the caller sends nothing.
          unawaited(stopListening());
        } else {
          silenceProgress.value = silence.progress;
          lastSpeechGate.value = silence.threshold;
          lastNoiseFloor.value = silence.noiseFloor;
        }
      },
      // Short commands ("Rafiq, jump!") are recognised far better in the
      // confirmation mode than as dictation.
      listenOptions: SpeechListenOptions(
        partialResults: true,
        cancelOnError: true,
        listenMode: command ? ListenMode.confirmation : ListenMode.dictation,
        localeId: locale,
        listenFor: Duration(seconds: command ? 8 : 30),
        pauseFor: Duration(seconds: command ? 2 : 3),
      ),
    );
    // An error during start (no network, busy recogniser) already reported
    // the session as over; do not mark it open again.
    if (lastError.value == null) listening.value = true;
    _micFreeWhenDone();
    return true;
  }

  Future<void> stopListening() async {
    if (!_sttReady) return;
    await _stt.stop();
    listening.value = false;
    silenceProgress.value = 0;
  }

  /// Says [text] in the pet's voice: higher and a little quicker than a
  /// person, so it reads as small and cute rather than as a robot narrator.
  ///
  /// [arabic] is kept because every existing call site passes it, and because
  /// the app's two interface languages are Arabic and English. Prefer [speakIn]
  /// for a line whose language is already known as a tag.
  Future<void> speak(
    String text, {
    required bool arabic,
    double pitch = 1.55,
    double rate = 0.5,
  }) =>
      speakIn(
        text,
        lang: resolveSpeakLanguage(arabic: arabic),
        pitch: pitch,
        rate: rate,
      );

  /// Says [text] in [lang] — a BCP-47 tag such as `ar`, `en-GB`, `fr`, `ja`.
  ///
  /// ## Why a tag and not a bool
  ///
  /// The downloaded voice speaks 31 languages. A `bool arabic` could only ever
  /// ask it for two, so a French or Japanese sentence was sent to the model
  /// with `lang: 'en'` and read aloud with English phonetics. That does not
  /// fail, which is why it went unnoticed: it sounds broken instead.
  ///
  /// When [lang] is outside the model's 31 languages the natural voice is
  /// skipped and the phone's own TTS is used, because a language the model does
  /// not know is exactly what the system voice is for. Neither path invents
  /// words: if the phone has no voice for the language, the call does nothing
  /// and says so through [lastError].
  Future<void> speakIn(
    String text, {
    required String lang,
    double pitch = 1.55,
    double rate = 0.5,
  }) async {
    final line = _speakable(text);
    if (line.isEmpty) return;
    // `N-06`: an agitated speaker gets the same pace, never a louder or
    // quicker pet; a subdued speaker gets a gentler one. The tone is never
    // named in a reply — this is an adjustment, not a diagnosis.
    final tone = lastTone.value;
    rate *= tone.replyRateFactor;
    if (tone.wantsCalmReply) pitch = math.max(1.0, pitch - 0.1);
    // The natural voice is an addition, never a dependency. Any failure -
    // missing files, a native load error, an interrupted download, or simply a
    // language it does not speak - falls through to the system voice that this
    // method used before the feature existed. A child must never be left with a
    // silent pet because an optional model had a bad day.
    if (await _tryNatural(line, lang: lang, rate: rate)) return;
    await _speakSystem(line, lang: lang, pitch: pitch, rate: rate);
  }

  /// True when the optional natural voice is installed and switched on.
  Future<bool> get naturalVoiceReady async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = NaturalVoiceManifest.directory(docs);
      return NaturalVoiceManifest.isEnabled(dir) &&
          NaturalVoiceManifest.isInstalled(dir);
    } catch (_) {
      return false;
    }
  }

  /// Starts the natural voice for [line] and returns whether it handled the
  /// utterance, plus the playback chain's completion future.
  ///
  /// Split from [_tryNatural] so the streaming-speech queue can await each
  /// sentence in turn while one-shot callers keep their fire-and-forget
  /// timing. The first chunk is rendered here (its failure is the caller's
  /// cue to fall back to the system voice); the rest render overlapped
  /// with playback inside the chain.
  Future<(bool, Future<void>)> _startNatural(
    String line, {
    required String lang,
    required double rate,
  }) async {
    // Outside the model's 31 languages the system voice is the right answer,
    // not a degraded guess.
    final naturalLang = SpokenLanguage.naturalLang(lang);
    if (naturalLang == null) return (false, Future<void>.value());
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = NaturalVoiceManifest.directory(docs);
      if (!NaturalVoiceManifest.isEnabled(dir) ||
          !NaturalVoiceManifest.isInstalled(dir)) {
        return (false, Future<void>.value());
      }
      _naturalEngine ??= NaturalVoiceEngine();
      // Synthesis runs in the engine's worker isolate, chunked by sentence:
      // the native call used to block the UI isolate for the whole answer
      // (the read-aloud freeze), and one long call also delayed the first
      // word until every sentence existed. The first chunk is awaited here
      // (its failure still falls back to the system voice, as before); the
      // rest are synthesised while the previous chunk plays, so a long
      // answer starts talking after its first sentence, not after all of
      // them were rendered. The very first utterance of a session also
      // pays the worker isolate's one-time model load (~120 MB) — see
      // [warmUpNatural], which moves that cost to app start.
      final chunks = speechChunks(line);
      final speed = NaturalVoiceManifest.speedForRate(rate);
      final firstWav = await _naturalEngine!.synthesizeIsolated(
        dir: dir,
        text: chunks.first,
        lang: naturalLang,
        speed: speed,
      );
      final done = _speakChunksOverlapped(
        chunks: chunks,
        firstWav: firstWav,
        dirPath: dir.path,
        lang: naturalLang,
        speed: speed,
      );
      return (true, done);
    } catch (error) {
      // DiagLog, not debugPrint: debugPrint is a no-op in release builds, so
      // a permanently-failing natural voice was invisible everywhere -
      // including the diagnostics screen built exactly for this. The event
      // is what the next device session reads to know synthesis is broken
      // (and how) instead of guessing from the sound of the fallback.
      DiagLog.event('voice: natural synthesis failed, system fallback: $error');
      debugPrint('Natural voice failed, using system voice: $error');
      return (false, Future<void>.value());
    }
  }

  /// One-shot [_startPiper] mirror of [_startNatural]: the fast voice
  /// rendered chunk-by-chunk through the same overlapped playback
  /// chain. Handled=false means Piper should not speak this line (no
  /// voice for the language, fast voices off/not installed, or the
  /// first synthesis failed) and the caller falls back to the natural
  /// voice exactly as before this path existed.
  Future<(bool, Future<void>)> _startPiper(
    String line, {
    required String lang,
    required double rate,
  }) async {
    final voice = PiperVoiceManifest.forLanguageTag(lang);
    if (voice == null) return (false, Future<void>.value());
    try {
      final docs = await getApplicationDocumentsDirectory();
      final root = PiperVoiceManifest.rootDirectory(docs);
      if (!PiperVoiceManifest.isEnabled(root)) {
        return (false, Future<void>.value());
      }
      final dir = PiperVoiceManifest.voiceDirectory(docs, voice);
      if (!PiperVoiceManifest.isInstalled(dir, voice)) {
        return (false, Future<void>.value());
      }
      _piperEngine ??= PiperVoiceEngine();
      final chunks = speechChunks(line);
      final speed = NaturalVoiceManifest.speedForRate(rate);
      Future<String> synth(String chunk) => _piperEngine!.synthesizeIsolated(
            voice: voice,
            voiceDir: dir,
            text: chunk,
            speed: speed,
          );
      final firstWav = await synth(chunks.first);
      final done = _speakChunksOverlapped(
        chunks: chunks,
        firstWav: firstWav,
        dirPath: dir.path,
        lang: lang,
        speed: speed,
        synth: synth,
      );
      return (true, done);
    } catch (error) {
      DiagLog.event('voice: piper synthesis failed, natural fallback: $error');
      debugPrint('Piper voice failed, using natural voice: $error');
      return (false, Future<void>.value());
    }
  }

  /// One-shot spoken line with the original timing: render the first
  /// chunk, start the overlapped chain, return. The fast voice speaks
  /// first when it is installed and enabled for this language — the
  /// owner turned the natural voice off and set the pet's voice to
  /// Arabic, and the pet kept answering in the phone's old voice
  /// because this path never tried Piper. Any Piper miss falls back
  /// to [_startNatural], then to the system voice in [speakIn].
  Future<bool> _tryNatural(
    String line, {
    required String lang,
    required double rate,
  }) async {
    final (piperHandled, piperDone) =
        await _startPiper(line, lang: lang, rate: rate);
    if (piperHandled) {
      unawaited(piperDone);
      return true;
    }
    final (handled, done) = await _startNatural(line, lang: lang, rate: rate);
    if (handled) unawaited(done);
    return handled;
  }

  /// The phone's stock TTS for [line]: the fallback underneath every
  /// natural-voice path, extracted so the streaming queue can use it too.
  Future<void> _speakSystem(
    String line, {
    required String lang,
    required double pitch,
    required double rate,
  }) async {
    await _initTts();
    try {
      await _tts.stop();
      final language = SpokenLanguage.systemLocale(lang);
      final available = await _tts.isLanguageAvailable(language);
      if (available == true || available == 1) {
        await _tts.setLanguage(language);
      } else {
        // A language the phone has no voice for. Saying nothing is better
        // than reading a Japanese sentence with an English voice, which is
        // the behaviour this whole path exists to avoid.
        debugPrint('TTS: no system voice for $language');
        lastError.value = 'tts_no_voice';
        speaking.value = false;
        return;
      }
      await _tts.setPitch(pitch);
      await _tts.setSpeechRate(rate);
      await _tts.setVolume(1.0);
      await _tts.speak(line);
    } catch (error) {
      speaking.value = false;
      debugPrint('TTS failed: $error');
    }
  }

  // --- Streaming speech queue --------------------------------------------
  //
  // One continuous drain loop owns playback for a whole streamed reply.
  // The previous design started a separate playback chain per sentence:
  // chains raced each other for the single player, every chunk paid a
  // player stop() before it could start, and the gaps the owner heard at
  // punctuation were those seams. Now the loop synthesises the next
  // clause while the current one plays, plays chunks back-to-back with
  // no stop() in between, and only waits when the brain has not produced
  // the next clause yet.

  final Queue<({String text, String lang, double pitch, double rate})>
      _streamQueue =
      Queue<({String text, String lang, double pitch, double rate})>();
  bool _streamDraining = false;
  bool _streamClosing = false;
  Completer<void>? _streamSignal;

  void _signalStream() {
    final signal = _streamSignal;
    _streamSignal = null;
    if (signal != null && !signal.isCompleted) signal.complete();
  }

  /// Queues one streamed sentence for speech. Fire-and-forget: [stopSpeaking]
  /// clears whatever has not played yet.
  ///
  /// The sentence is flattened into synthesis-sized chunks first, so the
  /// drain loop deals in uniform units. The pending backlog is capped:
  /// when generation runs ahead of speech (easy on a slow brain), the
  /// oldest unspoken chunks are dropped instead of letting the voice fall
  /// minutes behind the text and read out a previous turn's answer over
  /// the current one — the stale-voice bug the owner reported. The pet
  /// skips to the newest material; what was dropped was already on screen
  /// as text.
  void speakStreamingSentence(
    String text, {
    required String lang,
    double pitch = 1.55,
    double rate = 0.5,
  }) {
    final line = _speakable(text);
    if (line.isEmpty) return;
    final chunks = speechChunks(line);
    // Cap the backlog from *earlier* sentences, oldest dropped first, but
    // never a chunk of the sentence being queued right now: a single long
    // sentence packed into more than six chunks used to lose its own first
    // words before they had played once. If this sentence alone exceeds the
    // cap, everything older is dropped and the sentence still plays whole.
    final keep = 6 - chunks.length;
    while (_streamQueue.length > (keep < 0 ? 0 : keep)) {
      _streamQueue.removeFirst();
    }
    for (final chunk in chunks) {
      _streamQueue.add((text: chunk, lang: lang, pitch: pitch, rate: rate));
    }
    _streamClosing = false;
    _signalStream();
    unawaited(_drainStreamQueue());
  }

  /// Starts a fresh spoken turn: drops every queued sentence from the
  /// previous turn and stops whatever is playing. Callers invoke this when
  /// a new reply begins streaming so the voice can never lag one turn
  /// behind the text again.
  Future<void> beginStreamTurn() => stopSpeaking();

  /// Marks the streamed reply finished: the drain loop ends once every
  /// queued chunk has played. Without this the loop would wait forever
  /// for a next clause that is never coming.
  void endStreamingSpeech() {
    _streamClosing = true;
    _signalStream();
  }

  /// The next queued chunk, waiting for one while the session is open.
  /// Null when the session closed (or a newer turn superseded this loop).
  Future<({String text, String lang, double pitch, double rate})?>
      _nextStreamItem(int generation) async {
    while (generation == _speakGeneration) {
      if (_streamQueue.isNotEmpty) return _streamQueue.removeFirst();
      if (_streamClosing) return null;
      _streamSignal ??= Completer<void>();
      await _streamSignal!.future;
    }
    return null;
  }

  /// Tries the fast Piper voice for one streamed chunk. Null whenever
  /// Piper should not speak this chunk — no voice for the language,
  /// fast voices off or not installed, or a synthesis failure — in
  /// which case the natural voice (below) takes the chunk unchanged.
  Future<String?> _tryPiperStreaming(
    ({String text, String lang, double pitch, double rate}) item,
  ) async {
    final voice = PiperVoiceManifest.forLanguageTag(item.lang);
    if (voice == null) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final root = PiperVoiceManifest.rootDirectory(docs);
      if (!PiperVoiceManifest.isEnabled(root)) return null;
      final voiceDir = PiperVoiceManifest.voiceDirectory(docs, voice);
      if (!PiperVoiceManifest.isInstalled(voiceDir, voice)) return null;
      _piperEngine ??= PiperVoiceEngine();
      final tone = lastTone.value;
      final speed =
          NaturalVoiceManifest.speedForRate(item.rate * tone.replyRateFactor);
      return await _piperEngine!.synthesizeIsolated(
        voice: voice,
        voiceDir: voiceDir,
        text: item.text,
        speed: speed,
      );
    } catch (error) {
      DiagLog.event(
          'voice: fast voice synthesis failed, natural fallback: $error');
      debugPrint('Piper voice failed, using natural voice: $error');
      return null;
    }
  }

  /// Synthesises one queued chunk with the fast voice when installed,
  /// else the natural voice, or null when neither can take it
  /// (language outside their sets, not installed, or a synthesis
  /// failure) — the caller falls back to the system voice for that
  /// chunk alone.
  Future<String?> _synthesizeStreamingItem(
    ({String text, String lang, double pitch, double rate}) item,
  ) async {
    final piperWav = await _tryPiperStreaming(item);
    if (piperWav != null) return piperWav;
    final naturalLang = SpokenLanguage.naturalLang(item.lang);
    if (naturalLang == null) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = NaturalVoiceManifest.directory(docs);
      if (!NaturalVoiceManifest.isEnabled(dir) ||
          !NaturalVoiceManifest.isInstalled(dir)) {
        return null;
      }
      _naturalEngine ??= NaturalVoiceEngine();
      final tone = lastTone.value;
      final speed =
          NaturalVoiceManifest.speedForRate(item.rate * tone.replyRateFactor);
      return await _naturalEngine!.synthesizeIsolated(
        dir: dir,
        text: item.text,
        lang: naturalLang,
        speed: speed,
      );
    } catch (error) {
      DiagLog.event('voice: natural synthesis failed, system fallback: $error');
      debugPrint('Natural voice failed, using system voice: $error');
      return null;
    }
  }

  Future<void> _speakSystemForStreamItem(
    ({String text, String lang, double pitch, double rate}) item,
  ) async {
    final tone = lastTone.value;
    var pitch = item.pitch;
    if (tone.wantsCalmReply) pitch = math.max(1.0, pitch - 0.1);
    await _speakSystem(
      item.text,
      lang: item.lang,
      pitch: pitch,
      rate: item.rate * tone.replyRateFactor,
    );
  }

  /// Deletes a synthesis that finished after its loop was superseded, so
  /// orphaned WAVs do not accumulate in the voice directory.
  void _deleteStreamSynth(Future<String?> synth) {
    unawaited(synth.then((wav) {
      if (wav != null) _deleteFile(wav);
    }).catchError((Object _) {}));
  }

  Future<void> _drainStreamQueue() async {
    if (_streamDraining) return;
    _streamDraining = true;
    final generation = _speakGeneration;
    try {
      var item = await _nextStreamItem(generation);
      Future<String?>? itemSynth =
          item == null ? null : _synthesizeStreamingItem(item);
      while (item != null) {
        if (generation != _speakGeneration) {
          if (itemSynth != null) _deleteStreamSynth(itemSynth);
          break;
        }
        // Start the next chunk's synthesis before playing this one: the
        // worker isolate renders it in parallel with playback, so the
        // seam between chunks is the player's, not the synthesiser's.
        ({String text, String lang, double pitch, double rate})? nextItem;
        Future<String?>? nextSynth;
        if (_streamQueue.isNotEmpty) {
          nextItem = _streamQueue.removeFirst();
          nextSynth = _synthesizeStreamingItem(nextItem);
        }
        final wav = await itemSynth!;
        if (generation != _speakGeneration) {
          if (wav != null) _deleteFile(wav);
          if (nextSynth != null) _deleteStreamSynth(nextSynth);
          break;
        }
        if (wav != null) {
          await _playOneChunk(wav);
          _deleteFile(wav);
        } else {
          await _speakSystemForStreamItem(item);
        }
        item = nextItem;
        itemSynth = nextSynth;
        if (item == null) {
          item = await _nextStreamItem(generation);
          if (item != null) itemSynth = _synthesizeStreamingItem(item);
        }
      }
    } finally {
      _streamDraining = false;
      if (_streamQueue.isNotEmpty) unawaited(_drainStreamQueue());
    }
  }

  /// Warms the natural voice's worker isolate: spawns it and loads the
  /// ~120 MB model there, once, in the background.
  ///
  /// Without this the first spoken line of a session paid the whole load
  /// (~15 s on the test phone) before its first word — the read-aloud lag
  /// the owner reported after the freeze itself was fixed. Called once at
  /// app start; a no-op when the natural voice is off or not installed, and
  /// every failure is swallowed (the first real utterance retries, and the
  /// system voice remains the fallback underneath).
  Future<void> warmUpNatural({bool? uiArabic}) async {
    try {
      if (!await naturalVoiceReady) return;
      final docs = await getApplicationDocumentsDirectory();
      // When the fast voice is enabled and installed for the language the pet
      // speaks first, [_tryNatural] hands the line to Piper; loading the
      // natural model at startup would pin ~120 MB that this session probably
      // never uses. It still loads lazily on the first fallback if Piper fails.
      final stored = await VoiceLanguageStore().read();
      final firstLanguage = stored != VoiceLanguageStore.automatic
          ? SpokenLanguage.primary(stored)
          : SpokenLanguage.forArabicFlag(uiArabic ??
              PlatformDispatcher.instance.locale.languageCode == 'ar');
      if (PiperVoiceManifest.handles(docs, firstLanguage)) {
        DiagLog.event(
            'voice: natural warm-up skipped (Piper speaks $firstLanguage)');
        return;
      }
      final dir = NaturalVoiceManifest.directory(docs);
      _naturalEngine ??= NaturalVoiceEngine();
      final wav = await _naturalEngine!.synthesizeIsolated(
        dir: dir,
        text: '.',
        lang: 'en',
        speed: 1.0,
      );
      try {
        if (File(wav).existsSync()) File(wav).deleteSync();
      } catch (_) {}
      DiagLog.event('voice: worker warmed');
    } catch (error) {
      DiagLog.event('voice: warm-up failed ($error)');
    }
  }

  /// Frees the resident natural-voice model and stops its worker isolate.
  ///
  /// Disabling the natural voice only flips a one-byte flag; the worker
  /// isolate kept its ~120 MB model loaded for the rest of the process. Off
  /// must mean the memory is actually back.
  Future<void> releaseNaturalVoice() async {
    final engine = _naturalEngine;
    _naturalEngine = null;
    if (engine == null) return;
    try {
      await engine.free();
    } catch (error) {
      DiagLog.event('voice: natural release failed ($error)');
    }
  }

  /// Frees the resident Piper model and stops its worker isolate.
  ///
  /// Called before a fast voice is removed: the worker keeps the loaded model
  /// in memory, and because [_startPiper] caches by directory path, a reinstall
  /// to the same folder would otherwise reuse the stale engine and never free
  /// the old model's RAM. A synthesis in flight fails and falls back normally.
  Future<void> releasePiperVoice() async {
    final engine = _piperEngine;
    _piperEngine = null;
    if (engine == null) return;
    try {
      await engine.free();
    } catch (error) {
      DiagLog.event('voice: piper release failed ($error)');
    }
  }

  /// Speaks [chunks] with synthesis overlapped onto playback: the next
  /// chunk is rendered in the worker while the current one sounds, so the
  /// gaps between sentences are the player's, not the renderer's.
  ///
  /// The first chunk ([firstWav]) was already rendered by [_tryNatural],
  /// whose error handling owns the system-voice fallback; a failure in a
  /// later chunk simply ends the utterance there (the part already heard
  /// stands) and is DiagLog-recorded. [stopSpeaking] bumps
  /// [_speakGeneration] and completes [_playDone] so the chain unwinds
  /// instead of hanging on a stopped player.
  Future<void> _speakChunksOverlapped({
    required List<String> chunks,
    required String firstWav,
    required String dirPath,
    required String lang,
    required double speed,

    /// Overrides the per-chunk synthesis (the fast Piper path passes
    /// its own; null keeps the natural voice via [lang]/[speed]).
    Future<String> Function(String chunk)? synth,
  }) async {
    final generation = ++_speakGeneration;
    _ensureNaturalPlayer();
    var wav = firstWav;
    final dir = Directory(dirPath);
    for (var i = 0; i < chunks.length; i++) {
      if (generation != _speakGeneration) {
        _deleteFile(wav);
        break;
      }
      // Start rendering the next chunk before playing this one: the worker
      // isolate runs in parallel with playback on the UI isolate.
      Future<String>? upcoming;
      if (i + 1 < chunks.length) {
        upcoming = synth != null
            ? synth(chunks[i + 1])
            : _naturalEngine!.synthesizeIsolated(
                dir: dir,
                text: chunks[i + 1],
                lang: lang,
                speed: speed,
              );
      }
      await _playOneChunk(wav);
      _deleteFile(wav);
      if (upcoming == null) break;
      try {
        wav = await upcoming;
      } catch (error) {
        DiagLog.event('voice: natural synthesis failed mid-utterance: $error');
        break;
      }
    }
    if (generation == _speakGeneration) speaking.value = false;
  }

  /// The one shared player, created with its completion listener once.
  AudioPlayer _ensureNaturalPlayer() {
    final existing = _naturalPlayer;
    if (existing != null) return existing;
    final created = AudioPlayer()
      ..onPlayerComplete.listen((_) {
        final done = _playDone;
        _playDone = null;
        if (done != null && !done.isCompleted) done.complete();
        speaking.value = false;
      });
    _naturalPlayer = created;
    return created;
  }

  /// Plays one WAV file to completion (or until [stopSpeaking] completes
  /// the wait). The caller owns deleting the file afterwards.
  ///
  /// No stop() before play(): every caller reaches here only after the
  /// previous chunk completed, and a stop+play round trip per chunk was
  /// an audible seam between sentences in streamed speech.
  Future<void> _playOneChunk(String path) async {
    final player = _ensureNaturalPlayer();
    final generation = _speakGeneration;
    final previous = _lastSpokenFile;
    _lastSpokenFile = path;
    if (previous != null && previous != path) _deleteFile(previous);
    final done = Completer<void>();
    // A new utterance can begin while an earlier one is still playing: a
    // second tap on "read aloud", or the next document chunk. Take the
    // playback slot over cleanly by releasing the previous waiter, otherwise
    // the old chain hangs forever on a completer nobody will complete again.
    final prior = _playDone;
    _playDone = done;
    if (prior != null && !prior.isCompleted) prior.complete();
    speaking.value = true;
    try {
      await player.play(DeviceFileSource(path));
    } catch (_) {
      if (identical(_playDone, done)) _playDone = null;
      return;
    }
    if (generation != _speakGeneration) {
      // stopSpeaking() ran while play() was still on its way to the player,
      // so its stop() happened first and this chunk would start talking
      // after being stopped. Stop it now unless a newer utterance has
      // already claimed the player.
      if (identical(_playDone, done)) {
        _playDone = null;
        try {
          await player.stop();
        } catch (_) {}
      }
      return;
    }
    await done.future;
    if (_lastSpokenFile == path) _lastSpokenFile = null;
  }

  static void _deleteFile(String path) {
    try {
      if (File(path).existsSync()) File(path).deleteSync();
    } catch (_) {}
  }

  Future<void> stopSpeaking() async {
    _streamQueue.clear();
    _speakGeneration++;
    _streamClosing = false;
    _signalStream();
    final done = _playDone;
    _playDone = null;
    if (done != null && !done.isCompleted) done.complete();
    try {
      await _naturalPlayer?.stop();
      await _tts.stop();
    } catch (_) {}
    // A new utterance may have claimed the player while stop() was awaiting;
    // its playback, not this stop, decides when speaking is false.
    if (_playDone == null) speaking.value = false;
  }

  /// Emoji and stage directions are read out literally by TTS engines.
  static String _speakable(String text) => text
      .replaceAll(
          RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true), '')
      .replaceAll(RegExp(r'\*[^*]*\*'), '')
      .replaceAll('zzz', '')
      .trim();
}
