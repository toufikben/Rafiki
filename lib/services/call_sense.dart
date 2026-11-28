import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// A sound that is not a word, heard by the pet.
enum CallKind { whistle, clap, doubleClap, voice }

/// One analysed 32 ms hop of microphone audio from the native side.
class CallFrame {
  const CallFrame(
      {required this.rms,
      required this.hz,
      required this.tonality,
      required this.flatness});

  factory CallFrame.fromMap(Map<Object?, Object?> m) => CallFrame(
        rms: (m['r'] as num?)?.toDouble() ?? 0,
        hz: (m['hz'] as num?)?.toDouble() ?? 0,
        tonality: (m['t'] as num?)?.toDouble() ?? 0,
        flatness: (m['f'] as num?)?.toDouble() ?? 0,
      );

  final double rms;
  final double hz;
  final double tonality;
  final double flatness;
}

/// Turns the stream of analysed frames into whistles and claps.
///
/// - A **whistle** is a near-pure tone (one spectral peak holding most of
///   the energy) between 600 and 4000 Hz, clearly above the room's noise,
///   held for about a fifth of a second. Its pitch may glide, as whistles
///   do, but not jump around like speech harmonics.
/// - A **clap** is a sudden broadband burst (flat spectrum) far above the
///   noise floor that dies away within about a tenth of a second; two
///   within 0.7 s are a double clap.
///
/// Pure Dart, fed frame by frame, so it is unit-tested with synthetic
/// frames.
class CallInterpreter {
  CallInterpreter({this.hopSeconds = 0.032});

  final double hopSeconds;

  double _floor = 0.004;
  int _toneFrames = 0;
  double _toneHz = 0;
  double _time = 0;
  double _quietUntil = 0;

  // Clap state: the loudness of a burst being watched, and for how long.
  double _burstPeak = 0;
  int _burstFrames = 0;
  double _prevRms = 0;
  double _lastClap = -10;
  bool _clapPending = false;

  // Voice state: voiced frames in a row (short gaps between syllables allowed).
  int _voiceFrames = 0;
  int _voiceGap = 0;
  double _voiceQuietUntil = 0;

  static const int _whistleFrames = 5;
  static const int _voiceFramesNeeded = 6;

  /// Feeds one frame; returns what it completes, if anything.
  CallKind? feed(CallFrame f) {
    _time += hopSeconds;
    CallKind? out;

    // A single clap is announced once no second one followed in time.
    if (_clapPending && _time - _lastClap > 0.7) {
      _clapPending = false;
      out = CallKind.clap;
    }

    final loud = f.rms > math.max(_floor * 3, 0.006);

    // --- whistle -------------------------------------------------------
    final tonal = loud && f.tonality >= 0.4 && f.hz >= 600 && f.hz <= 4000;
    if (tonal &&
        (_toneFrames == 0 || (f.hz - _toneHz).abs() <= _toneHz * 0.2)) {
      _toneFrames++;
      _toneHz = f.hz;
      if (_toneFrames == _whistleFrames && _time >= _quietUntil) {
        _quietUntil = _time + 1.5;
        _clapPending = false;
        _prevRms = f.rms;
        return CallKind.whistle;
      }
    } else if (tonal) {
      _toneFrames = 1;
      _toneHz = f.hz;
    } else {
      _toneFrames = 0;
    }

    // --- clap ------------------------------------------------------------
    if (_burstFrames > 0) {
      _burstFrames++;
      if (f.rms < _burstPeak * 0.35) {
        // It died away quickly: a clap.
        _burstFrames = 0;
        if (_time >= _quietUntil) {
          if (_clapPending && _time - _lastClap <= 0.7) {
            _clapPending = false;
            _lastClap = _time;
            _quietUntil = _time + 1.2;
            _prevRms = f.rms;
            return CallKind.doubleClap;
          }
          _clapPending = true;
          _lastClap = _time;
        }
      } else if (_burstFrames > 4) {
        // Too long for a clap (a shout, a door, music).
        _burstFrames = 0;
      }
    } else if (f.rms > math.max(_floor * 6, 0.04) &&
        f.rms > _prevRms * 2.5 &&
        f.flatness >= 0.25 &&
        f.tonality < 0.35) {
      _burstPeak = f.rms;
      _burstFrames = 1;
    }

    // --- voice -----------------------------------------------------------
    // Someone talking: a fifth of a second of loud, non-tonal, non-noise
    // sound (speech has harmonics and formants, not one pure peak and not
    // a flat hiss). It only wakes the recogniser; words decide the rest.
    final voiced = f.rms > math.max(_floor * 4, 0.012) &&
        f.tonality < 0.4 &&
        f.flatness < 0.5 &&
        _toneFrames == 0;
    if (voiced) {
      _voiceFrames++;
      _voiceGap = 0;
      if (_voiceFrames == _voiceFramesNeeded &&
          _time >= _voiceQuietUntil &&
          _time >= _quietUntil) {
        _voiceQuietUntil = _time + 1.5;
        _prevRms = f.rms;
        return CallKind.voice;
      }
    } else if (_voiceFrames > 0 && ++_voiceGap > 2) {
      _voiceFrames = 0;
      _voiceGap = 0;
    }

    // The noise floor follows quiet frames slowly and loud ones barely.
    if (_burstFrames == 0 && _toneFrames == 0) {
      final a = f.rms < _floor ? 0.1 : 0.01;
      _floor = (_floor + (f.rms - _floor) * a).clamp(0.001, 0.05);
    }
    _prevRms = f.rms;
    return out;
  }
}

/// A short recogniser window fed from the app's own microphone (Android 13+),
/// including the second of audio before it opened. See HearWindow.kt.
///
/// While [CallSense] records, a recogniser that opens the microphone itself
/// hears silence; this one never needs to. If the phone's recogniser does
/// not accept audio this way, [supported] turns false and the caller falls
/// back to handing the microphone over.
class PetHearing {
  PetHearing._();

  static const MethodChannel _channel = MethodChannel('rafiq/hear');
  static bool supported = true;
  static bool _handlerSet = false;

  static ValueChanged<String>? _onPartial;
  static ValueChanged<String>? _onFinal;
  static ValueChanged<int>? _onError;
  static VoidCallback? _onEnd;

  /// Android's recogniser error codes worth telling apart.
  static const int errorNetwork = 2;
  static const int errorServer = 4;
  static const int errorNoMatch = 7;
  static const int errorLanguageUnavailable = 13;

  static Future<bool> listen({
    required String locale,
    required ValueChanged<String> onPartial,
    required ValueChanged<String> onFinal,
    required ValueChanged<int> onError,
    required VoidCallback onEnd,
    int seconds = 7,
    List<String> alsoLanguages = const [],
  }) async {
    if (!supported) return false;
    if (!_handlerSet) {
      _channel.setMethodCallHandler(_handle);
      _handlerSet = true;
    }
    _onPartial = onPartial;
    _onFinal = onFinal;
    _onError = onError;
    _onEnd = onEnd;
    try {
      return await _channel.invokeMethod<bool>(
            'start',
            {'locale': locale, 'seconds': seconds, 'also': alsoLanguages},
          ) ??
          false;
    } catch (error) {
      debugPrint('Hear: $error');
      return false;
    }
  }

  static Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
  }

  static Future<void> _handle(MethodCall call) async {
    switch (call.method) {
      case 'partial':
        _onPartial?.call('${call.arguments}');
      case 'final':
        _onFinal?.call('${call.arguments}'.trim());
      case 'error':
        debugPrint('Hear: error ${call.arguments}');
        _onError?.call((call.arguments as num?)?.toInt() ?? 0);
      case 'unsupported':
        debugPrint('Hear: recogniser ignores the audio pipe; falling back');
        supported = false;
      case 'end':
        final end = _onEnd;
        _onPartial = null;
        _onFinal = null;
        _onError = null;
        _onEnd = null;
        end?.call();
    }
  }
}

/// The microphone's non-word sounds as a stream, live only while listened to.
class CallSense {
  CallSense._();

  static const EventChannel _channel = EventChannel('rafiq/call');

  static Stream<CallKind> events() {
    final interpreter = CallInterpreter();
    var frames = 0;
    var maxRms = 0.0;
    var maxTone = 0.0;
    var toneHz = 0.0;
    // Frames arrive in small batches; each is fed in order.
    return _channel
        .receiveBroadcastStream()
        .expand((e) => e is List ? e : [e])
        .where((e) => e is Map)
        .map((e) {
          final f = CallFrame.fromMap(e as Map<Object?, Object?>);
          if (kDebugMode) {
            // A summary every ~3 s, to tune the thresholds on real phones.
            frames++;
            maxRms = math.max(maxRms, f.rms);
            if (f.tonality > maxTone) {
              maxTone = f.tonality;
              toneHz = f.hz;
            }
            if (frames % 94 == 0) {
              debugPrint('Call sense: rms<=${maxRms.toStringAsFixed(3)} '
                  'tone<=${maxTone.toStringAsFixed(2)} @${toneHz.round()}Hz');
              maxRms = 0;
              maxTone = 0;
            }
          }
          final kind = interpreter.feed(f);
          if (kind != null) debugPrint('Call sense: heard ${kind.name}');
          return kind;
        })
        .where((k) => k != null)
        .cast<CallKind>();
  }
}
