import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../ai/natural_voice_engine.dart';
import '../ai/natural_voice_manifest.dart';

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
  String? _lastSpokenFile;

  /// True while the microphone is open.
  final ValueNotifier<bool> listening = ValueNotifier<bool>(false);

  /// True while the pet is speaking.
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);

  /// 0..1 microphone level while listening, for the UI to pulse with.
  final ValueNotifier<double> level = ValueNotifier<double>(0);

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

  bool _primaryArabic(bool uiArabic) => switch (voiceLanguage) {
        'ar' => true,
        'en' => false,
        _ => _voiceArabic(uiArabic),
      };

  /// The recogniser locale for the next listening window.
  Future<String> recognizerLocale(bool uiArabic) async {
    final arabic = _primaryArabic(uiArabic);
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
  }) async {
    if (!await _initStt()) return false;
    await stopSpeaking();
    if (onMicNeeded != null) {
      onMicNeeded!.call();
      // Give the other recorder a moment to release the microphone.
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    lastError.value = null;
    final locale = await recognizerLocale(arabic);
    debugPrint('Speech: listening in $locale');
    var finished = false;
    await _stt.listen(
      onResult: (SpeechRecognitionResult result) {
        onPartial(result.recognizedWords);
        if (result.finalResult && !finished) {
          finished = true;
          listening.value = false;
          onFinal(result.recognizedWords.trim());
        }
      },
      onSoundLevelChange: (db) {
        // Android reports roughly -2..10 dB.
        level.value = ((db + 2) / 12).clamp(0.0, 1.0);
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
  }

  /// Says [text] in the pet's voice: higher and a little quicker than a
  /// person, so it reads as small and cute rather than as a robot narrator.
  Future<void> speak(
    String text, {
    required bool arabic,
    double pitch = 1.55,
    double rate = 0.5,
  }) async {
    final line = _speakable(text);
    if (line.isEmpty) return;
    // The natural voice is an addition, never a dependency. Any failure -
    // missing files, a native load error, an interrupted download - falls
    // through to the system voice that this method used before the feature
    // existed. A child must never be left with a silent pet because an
    // optional model had a bad day.
    if (await _tryNatural(line, arabic: arabic, rate: rate)) return;
    await _initTts();
    try {
      await _tts.stop();
      final language = arabic ? 'ar' : 'en-US';
      final available = await _tts.isLanguageAvailable(language);
      if (available == true || available == 1) {
        await _tts.setLanguage(language);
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

  Future<bool> _tryNatural(
    String line, {
    required bool arabic,
    required double rate,
  }) async {
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = NaturalVoiceManifest.directory(docs);
      if (!NaturalVoiceManifest.isEnabled(dir) ||
          !NaturalVoiceManifest.isInstalled(dir)) {
        return false;
      }
      _naturalEngine ??= NaturalVoiceEngine();
      final wav = await _naturalEngine!.synthesize(
        dir: dir,
        text: line,
        arabic: arabic,
        speed: NaturalVoiceManifest.speedForRate(rate),
      );
      await _playNatural(wav);
      return true;
    } catch (error) {
      debugPrint('Natural voice failed, using system voice: $error');
      return false;
    }
  }

  Future<void> _playNatural(String path) async {
    _naturalPlayer ??= AudioPlayer()
      ..onPlayerComplete.listen((_) => speaking.value = false);
    // Free the previous WAV before generating another: a long conversation
    // would otherwise leave one file per utterance in documents storage.
    final previous = _lastSpokenFile;
    _lastSpokenFile = path;
    await _naturalPlayer!.stop();
    if (previous != null) {
      try {
        if (File(previous).existsSync()) File(previous).deleteSync();
      } catch (_) {}
    }
    speaking.value = true;
    await _naturalPlayer!.play(DeviceFileSource(path));
  }

  Future<void> stopSpeaking() async {
    try {
      await _naturalPlayer?.stop();
      await _tts.stop();
    } catch (_) {}
    speaking.value = false;
  }

  /// Emoji and stage directions are read out literally by TTS engines.
  static String _speakable(String text) => text
      .replaceAll(
          RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]', unicode: true), '')
      .replaceAll(RegExp(r'\*[^*]*\*'), '')
      .replaceAll('zzz', '')
      .trim();
}
