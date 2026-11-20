import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';

import '../core/models/behavior_type.dart';
import '../render/dog/dog_brain.dart';
import '../render/pet_2d/pet_emotion.dart';
import 'audio_cooldown_policy.dart';

/// Central audio mixer for the virtual pet.
///
/// - Body loops (breathing, panting, snoring) have their own player.
/// - Footsteps have their own player.
/// - One-shot sounds go through a small round-robin pool, so a bark does not
///   cut off the crunch that started a moment before.
/// - Every one-shot gets a slightly different pitch and is panned to where
///   the dog stands, which is most of what makes repeated samples sound alive
///   instead of looped.
class AudioService {
  // No position listener exists in Rafiq, and a live FramePositionUpdater
  // polls the platform channel every frame per running player; re-triggered
  // one-shots stack chains and flood the message queue.
  static AudioPlayer _newPlayer(String playerId) {
    final player = AudioPlayer(playerId: playerId);
    player.positionUpdater = null;
    return player;
  }

  static final AudioPlayer _oneshot = _newPlayer('rafiq-oneshot');
  static final List<AudioPlayer> _pool = [
    _oneshot,
    _newPlayer('rafiq-oneshot-2'),
    _newPlayer('rafiq-oneshot-3'),
  ];
  static int _poolNext = 0;
  static final AudioPlayer _body = _newPlayer('rafiq-body');
  static final AudioPlayer _steps = _newPlayer('rafiq-steps');
  static bool _enabled = true;
  static bool _initialized = false;
  static String? _bodyLoop;
  static double _bodyVolume = -1;
  static final AudioCooldownPolicy _cooldowns = AudioCooldownPolicy();
  static final math.Random _rng = math.Random();

  static const _minStepGap = Duration(milliseconds: 360);
  static const _minBarkGap = Duration(seconds: 3);
  static const _minWhineGap = Duration(seconds: 5);
  static const _minTouchGap = Duration(milliseconds: 850);
  static const _minTouchMoveGap = Duration(milliseconds: 280);

  static void init() {
    _initialized = true;
    for (final player in [..._pool, _body, _steps]) {
      unawaited(player.setReleaseMode(ReleaseMode.stop));
    }
  }

  static void setEnabled(bool value) {
    _enabled = value;
    if (!value) unawaited(stopAll());
  }

  static bool get isEnabled => _enabled;

  static Future<void> _playOneShot(
    String asset, {
    double volume = 0.85,
    double pan = 0,
    double pitchJitter = 0.06,
  }) async {
    if (!_enabled || !_initialized) return;
    final player = _pool[_poolNext];
    _poolNext = (_poolNext + 1) % _pool.length;
    try {
      await player.stop();
      await player.setVolume(volume.clamp(0.0, 1.0));
      await player.setBalance(pan.clamp(-1.0, 1.0) * 0.6);
      if (pitchJitter > 0) {
        await player.setPlaybackRate(
          1 + (_rng.nextDouble() * 2 - 1) * pitchJitter,
        );
      }
      await player.play(AssetSource(asset));
    } catch (_) {}
  }

  static Future<void> _startBodyLoop(
    String asset, {
    double volume = 0.42,
  }) async {
    if (!_enabled || !_initialized || _bodyLoop == asset) return;
    try {
      await _body.stop();
      await _body.setReleaseMode(ReleaseMode.loop);
      await _body.setVolume(volume.clamp(0.0, 1.0));
      _bodyVolume = volume;
      _bodyLoop = asset;
      await _body.play(AssetSource(asset));
    } catch (_) {
      _bodyLoop = null;
    }
  }

  static Future<void> _stopBodyLoop() async {
    if (_bodyLoop == null) return;
    _bodyLoop = null;
    try {
      await _body.stop();
    } catch (_) {}
  }

  /// Only crosses the platform channel when the volume really changed.
  static Future<void> setBodyVolume(double volume) async {
    if (!_enabled || _bodyLoop == null) return;
    final v = volume.clamp(0.0, 1.0);
    if ((v - _bodyVolume).abs() < 0.04) return;
    _bodyVolume = v;
    try {
      await _body.setVolume(v);
    } catch (_) {}
  }

  static Future<void> playPurr() => _playOneShot('sounds/purr.mp3', volume: 0.58);
  static Future<void> playMeow() => _playOneShot('sounds/meow.mp3');
  static Future<void> playHappy() => _playOneShot('sounds/happy.mp3');

  static Future<void> playDogBark({double pan = 0}) async {
    if (!_cooldowns.allow('bark', _minBarkGap)) return;
    // Four real barks (CC0 recordings), never the same one twice in a row.
    await _playOneShot(_variant('bark', 4), volume: 0.8, pan: pan);
  }

  static final Map<String, int> _lastVariant = <String, int>{};

  /// One of [count] numbered recordings, avoiding an immediate repeat.
  static String _variant(String name, int count) {
    var pick = 1 + _rng.nextInt(count);
    if (count > 1 && pick == _lastVariant[name]) pick = pick % count + 1;
    _lastVariant[name] = pick;
    return 'sounds/dog/${name}_$pick.wav';
  }

  /// A short playful growl: irritation, never menace.
  static Future<void> playDogGrowl({double pan = 0}) async {
    if (!_cooldowns.allow('growl', _minBarkGap)) return;
    await _playOneShot('sounds/dog/growl.wav', volume: 0.6, pan: pan);
  }

  static Future<void> playDogTouch() async {
    if (!_cooldowns.allow('touch', _minTouchGap)) return;
    await _playOneShot('sounds/dog/boop.wav', volume: 0.5);
  }

  static Future<void> playDogTouchMove() async {
    if (!_cooldowns.allow('touch_move', _minTouchMoveGap)) return;
    try {
      await _steps.setVolume(0.12);
      await _steps.play(AssetSource('sounds/dog_steps.mp3'));
    } catch (_) {}
  }

  static Future<void> playDogWhine({double pan = 0}) async {
    if (!_cooldowns.allow('whine', _minWhineGap)) return;
    await _playOneShot('sounds/dog/whine.wav', volume: 0.5, pan: pan);
  }

  static Future<void> playDogSteps({required bool running}) async {
    final gap = running ? const Duration(milliseconds: 230) : _minStepGap;
    if (!_cooldowns.allow('steps', gap)) return;
    try {
      await _steps.setVolume(running ? 0.45 : 0.28);
      await _steps.play(AssetSource('sounds/dog_steps.mp3'));
    } catch (_) {}
  }

  /// One soft paw contact, triggered by the gait itself.
  static Future<void> _footstep(double pan) async {
    if (!_enabled || !_initialized) return;
    if (!_cooldowns.allow('footstep', const Duration(milliseconds: 90))) return;
    try {
      await _steps.stop();
      await _steps.setVolume(0.16 + _rng.nextDouble() * 0.06);
      await _steps.setBalance(pan * 0.6);
      await _steps.setPlaybackRate(0.9 + _rng.nextDouble() * 0.2);
      await _steps.play(AssetSource('sounds/dog/step_${1 + _rng.nextInt(3)}.wav'));
    } catch (_) {}
  }

  /// The sounds the new dog's body asks for.
  static Future<void> playCue(DogCue cue, {double pan = 0}) async {
    switch (cue) {
      case DogCue.footstep:
        return _footstep(pan);
      case DogCue.bark:
        return playDogBark(pan: pan);
      case DogCue.yip:
        if (!_cooldowns.allow('yip', const Duration(milliseconds: 900))) return;
        return _playOneShot(_variant('yip', 3), volume: 0.6, pan: pan);
      case DogCue.whine:
        return playDogWhine(pan: pan);
      case DogCue.happy:
        if (!_cooldowns.allow('happy', const Duration(milliseconds: 1200))) {
          return;
        }
        return _playOneShot('sounds/dog/happy_huff.wav', volume: 0.6, pan: pan);
      case DogCue.sniff:
        return _playOneShot('sounds/dog/sniff.wav', volume: 0.45, pan: pan);
      case DogCue.crunch:
        return _playOneShot('sounds/dog/crunch.wav', volume: 0.55, pan: pan,
            pitchJitter: 0.12);
      case DogCue.lap:
        return _playOneShot('sounds/dog/lap.wav', volume: 0.5, pan: pan,
            pitchJitter: 0.1);
      case DogCue.shake:
        return _playOneShot('sounds/dog/shake.wav', volume: 0.6, pan: pan);
      case DogCue.yawn:
        return _playOneShot('sounds/dog/yawn.wav', volume: 0.55, pan: pan);
      case DogCue.thud:
        if (!_cooldowns.allow('thud', const Duration(milliseconds: 400))) return;
        return _playOneShot('sounds/dog/thud.wav', volume: 0.5, pan: pan);
      case DogCue.sparkle:
        return _playOneShot('sounds/dog/sparkle.wav', volume: 0.5,
            pitchJitter: 0);
      case DogCue.boop:
        if (!_cooldowns.allow('boop', const Duration(milliseconds: 250))) return;
        return _playOneShot('sounds/dog/boop.wav', volume: 0.5, pan: pan,
            pitchJitter: 0.15);
      case DogCue.pantOn:
        return _startBodyLoop('sounds/dog/pant.wav', volume: 0.32);
      case DogCue.snoreOn:
        return _startBodyLoop('sounds/dog/snore.wav', volume: 0.3);
      case DogCue.pantOff:
        if (_bodyLoop == 'sounds/dog/pant.wav') return _stopBodyLoop();
      case DogCue.snoreOff:
        if (_bodyLoop == 'sounds/dog/snore.wav') return _stopBodyLoop();
      case DogCue.purrOn:
      case DogCue.purrOff:
        // Only a cat purrs. The cue exists for every species because the enum
        // is shared, but a dog that purred would be a bug.
        return;
    }
  }

  /// A cat's voice for the body's cues: meows instead of barks, a purr for
  /// happiness and while asleep, no panting.
  static Future<void> playCatCue(DogCue cue, {double pan = 0}) async {
    switch (cue) {
      case DogCue.bark:
      case DogCue.yip:
      case DogCue.whine:
        if (!_cooldowns.allow('meow', const Duration(seconds: 3))) return;
        return _playOneShot('sounds/meow.mp3',
            volume: cue == DogCue.whine ? 0.45 : 0.6, pan: pan, pitchJitter: 0.15);
      case DogCue.happy:
        if (!_cooldowns.allow('purr', const Duration(seconds: 4))) return;
        return _playOneShot('sounds/purr.mp3', volume: 0.55, pan: pan);
      case DogCue.snoreOn:
        return _startBodyLoop('sounds/purr.mp3', volume: 0.22);
      case DogCue.snoreOff:
        if (_bodyLoop == 'sounds/purr.mp3') return _stopBodyLoop();
      case DogCue.purrOn:
        // The purr is quiet on purpose: run at its face value and it reads as
        // a motor, not a cat. Under the resting snore's volume and it becomes
        // something you notice only when you stop talking.
        return _startBodyLoop('sounds/purr.mp3', volume: 0.19);
      case DogCue.purrOff:
        if (_bodyLoop == 'sounds/purr.mp3') return _stopBodyLoop();
      case DogCue.pantOn:
      case DogCue.pantOff:
        return;
      case DogCue.footstep:
        // Cats walk on silent paws.
        return;
      default:
        return playCue(cue, pan: pan);
    }
  }

  /// A rabbit is nearly silent: soft squeaks for its little calls, a loud
  /// thump of the hind foot when startled, nothing for panting or snoring.
  static Future<void> playBunnyCue(DogCue cue, {double pan = 0}) async {
    switch (cue) {
      case DogCue.bark:
      case DogCue.yip:
      case DogCue.happy:
        if (!_cooldowns.allow('squeak', const Duration(seconds: 2))) return;
        return _playOneShot('sounds/dog/bunny_squeak.wav', volume: 0.4, pan: pan, pitchJitter: 0.12);
      case DogCue.thud:
        if (!_cooldowns.allow('thump', const Duration(milliseconds: 500))) return;
        return _playOneShot('sounds/dog/thud.wav', volume: 0.75, pan: pan);
      case DogCue.footstep:
        if (!_cooldowns.allow('hop', const Duration(milliseconds: 280))) return;
        return _playOneShot('sounds/dog/bunny_step.wav', volume: 0.34, pan: pan, pitchJitter: 0.2);
      case DogCue.whine:
      case DogCue.pantOn:
      case DogCue.pantOff:
      case DogCue.snoreOn:
      case DogCue.snoreOff:
      case DogCue.purrOn:
      case DogCue.purrOff:
        return;
      default:
        return playCue(cue, pan: pan);
    }
  }

  static Future<void> syncDogBehavior({
    required BehaviorType behavior,
    required double speed,
  }) async {
    if (!_enabled || !_initialized) return;
    switch (behavior) {
      case BehaviorType.begging:
      case BehaviorType.hiding:
        await playDogWhine();
      case BehaviorType.celebrating:
        await playDogBark();
      default:
        break;
    }
  }

  static Future<void> stopAll() async {
    // Nothing has been played, so there is nothing to stop. Touching the
    // players before init() would build them just to silence them.
    if (!_initialized) return;
    await Future.wait<void>([
      for (final p in _pool) p.stop(),
      _body.stop(),
      _steps.stop(),
    ]);
    _bodyLoop = null;
    _bodyVolume = -1;
    _cooldowns.reset();
  }

  static Future<void> dispose() async {
    if (!_initialized) return;
    await stopAll();
    for (final p in [..._pool, _body, _steps]) {
      await p.dispose();
    }
    _initialized = false;
  }
}

/// Coordinates sound with the dog's behaviour and feelings: a behaviour or a
/// feeling is voiced when it *starts*, never on every frame it lasts.
class DogAudioController {
  BehaviorType? _lastBehavior;
  PetEmotion? _lastEmotion;
  bool _isDog = false;
  bool _isCat = false;
  bool _isBunny = false;

  void setSpecies(String species) {
    final s = species.toLowerCase();
    _isDog = s.contains('dog') || s.contains('puppy') || species.contains('كلب');
    _isCat = s.contains('cat') || species.contains('قط');
    _isBunny = s.contains('bunny') || s.contains('rabbit') || species.contains('أرنب');
  }

  void tick({required BehaviorType behavior, required double speed}) {
    if (!_isDog) return;
    if (_lastBehavior != behavior) {
      _lastBehavior = behavior;
      unawaited(AudioService.syncDogBehavior(behavior: behavior, speed: speed));
    }
  }

  /// Voices a feeling the dog just had, and returns what it let out so callers
  /// can react too. Only the change is sounded.
  PetVocalization? feel(PetEmotion emotion) {
    if (_isCat || _isBunny) {
      final isNew = _lastEmotion != emotion;
      _lastEmotion = emotion;
      if (!isNew || emotion.voice == PetVocalization.none) return null;
      final cue = switch (emotion.voice) {
        PetVocalization.happy => DogCue.happy,
        PetVocalization.whine => DogCue.whine,
        _ => DogCue.bark,
      };
      unawaited(_isCat ? AudioService.playCatCue(cue) : AudioService.playBunnyCue(cue));
      return emotion.voice;
    }
    if (!_isDog) return null;
    final isNew = _lastEmotion != emotion;
    _lastEmotion = emotion;
    if (!isNew || emotion.voice == PetVocalization.none) return null;

    switch (emotion.voice) {
      case PetVocalization.bark:
        unawaited(emotion == PetEmotion.anger
            ? AudioService.playDogGrowl()
            : AudioService.playDogBark());
      case PetVocalization.whine:
        unawaited(AudioService.playDogWhine());
      case PetVocalization.happy:
        unawaited(AudioService.playCue(DogCue.happy));
      case PetVocalization.none:
        break;
    }
    return emotion.voice;
  }

  void cue(DogCue cue, double pan) {
    if (_isCat) {
      unawaited(AudioService.playCatCue(cue, pan: pan));
    } else if (_isBunny) {
      unawaited(AudioService.playBunnyCue(cue, pan: pan));
    } else if (_isDog) {
      unawaited(AudioService.playCue(cue, pan: pan));
    }
  }

  void dispose() {
    _lastBehavior = null;
    _lastEmotion = null;
    _isDog = false;
    unawaited(AudioService.stopAll());
  }
}
