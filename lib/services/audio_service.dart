import 'dart:async';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';

import '../core/models/behavior_type.dart';
import '../render/dog/dog_brain.dart';
import '../render/pet_2d/pet_emotion.dart';
import 'audio_cooldown_policy.dart';

/// `AU-02`: the kinds of thing a cat says.
///
/// Named for what the animal is doing, not for a file: a greeting, a demand, a
/// warning. [rate] is how much faster or slower the recording is played, which
/// is what separates a clipped chirp from a long yowl until real recordings
/// exist for each.
enum CatVoice {
  /// The ordinary meow.
  meow(1.0),

  /// A short rising hello, made at a person rather than for a reason.
  trill(1.28),

  /// A clipped hunting chirp, aimed at something moving.
  chirp(1.45),

  /// A long, low complaint.
  yowl(0.72),

  /// The warning. Never playful.
  hiss(0.88);

  const CatVoice(this.rate);

  final double rate;
}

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
  static bool _cuesEnabled = true;
  static bool _bodyEnabled = true;
  static bool _initialized = false;
  static String? _bodyLoop;
  static double _bodyVolume = -1;
  static double _bodyPan = 0;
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
    // The master switch moves both channels with it: a person turning sound
    // off expects silence, not a purr that survived because it lives in a
    // different field.
    _cuesEnabled = value;
    _bodyEnabled = value;
    if (!value) unawaited(stopAll());
  }

  static bool get isEnabled => _enabled;

  /// The one-shots — a bark, a whine, a purr when stroked, the footstep.
  ///
  /// A separate switch from [setBodyEnabled] because they are different
  /// stimuli. A purr is a continuous loop that sits under everything; a bark is
  /// a single event. A parent turning the loop off to escape the drone should
  /// not also lose the bark they wanted, and `AUTISM.md` `AT-02` says exactly
  /// this. Turning the master switch off still silences both.
  static void setCuesEnabled(bool value) {
    _cuesEnabled = value;
    if (!value) unawaited(stopAll());
  }

  /// The continuous body loop — breathing, purring, the low hum of a sleeping
  /// animal.
  static void setBodyEnabled(bool value) {
    _bodyEnabled = value;
    if (!value) unawaited(_stopBodyLoop());
  }

  static bool get cuesEnabled => _enabled && _cuesEnabled;

  static bool get bodyEnabled => _enabled && _bodyEnabled;

  static Future<void> _playOneShot(
    String asset, {
    double volume = 0.85,
    double pan = 0,
    double pitchJitter = 0.06,
    double? rate,
  }) async {
    if (!cuesEnabled || !_initialized) return;
    final player = _pool[_poolNext];
    _poolNext = (_poolNext + 1) % _pool.length;
    try {
      await player.stop();
      await player.setVolume(volume.clamp(0.0, 1.0));
      await player.setBalance(pan.clamp(-1.0, 1.0) * 0.6);
      if (rate != null) {
        await player.setPlaybackRate(rate.clamp(0.5, 2.0));
      } else if (pitchJitter > 0) {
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
    double rate = 1.0,
  }) async {
    if (!bodyEnabled || !_initialized || _bodyLoop == asset) return;
    try {
      await _body.stop();
      await _body.setReleaseMode(ReleaseMode.loop);
      await _body.setVolume(volume.clamp(0.0, 1.0));
      await _body.setPlaybackRate(rate.clamp(0.5, 2.0));
      // `AU-11`: the body loop follows the animal. It starts where the animal
      // currently is, then `setBodyPan` keeps it there as it walks.
      await _body.setBalance(_bodyPan * 0.6);
      _bodyVolume = volume;
      _bodyLoop = asset;
      await _body.play(AssetSource(asset));
    } catch (_) {
      _bodyLoop = null;
    }
  }

  /// `AU-11`: move the body loop to where the animal now stands.
  ///
  /// The position is remembered even when nothing is playing, so a purr that
  /// starts after the cat has walked to the left wall begins on the left rather
  /// than in the middle. Only the platform call is skipped.
  static Future<void> setBodyPan(double pan) async {
    final p = pan.clamp(-1.0, 1.0);
    if ((p - _bodyPan).abs() < 0.05) return;
    _bodyPan = p;
    if (!bodyEnabled || _bodyLoop == null) return;
    try {
      await _body.setBalance(p * 0.6);
    } catch (_) {}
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
    if (!bodyEnabled || _bodyLoop == null) return;
    final v = volume.clamp(0.0, 1.0);
    if ((v - _bodyVolume).abs() < 0.04) return;
    _bodyVolume = v;
    try {
      await _body.setVolume(v);
    } catch (_) {}
  }

  /// `AU-05`: how hard the cat is purring, 0..1.
  ///
  /// Only touches the body player when the purr is what is playing, so a level
  /// computed while the animal is snoring cannot quietly turn the snore up.
  /// Mapped into a narrow band: the purr is meant to be felt more than heard,
  /// and the top of the range is still quieter than a bark.
  static Future<void> setPurrLevel(double level) async {
    if (_bodyLoop != 'sounds/purr.mp3') return;
    await setBodyVolume(0.12 + level.clamp(0.0, 1.0) * 0.16);
  }

  static Future<void> playPurr() =>
      _playOneShot('sounds/purr.mp3', volume: 0.58);
  static Future<void> playMeow() => _playOneShot('sounds/meow.mp3');
  static Future<void> playHappy() => _playOneShot('sounds/happy.mp3');

  /// `AU-02`: the kinds of thing a cat says.
  ///
  /// The plan asks for six separate recordings (`meow_1..4`, `trill`, `chirp`,
  /// `hiss`, `yowl`). There is one recording, and inventing audio is not
  /// something a build step can do honestly. What *is* honest is that these are
  /// genuinely different calls — a trill is short and rising, a yowl is long and
  /// low, a chirp is a clipped greeting — so each is shaped from the recording
  /// by pitch and rate, which produces a recognisably different sound even
  /// before the real files exist. When they do, only [assetFor] changes.
  static Future<void> playCatVoice(
    CatVoice voice, {
    double pan = 0,
  }) async {
    if (!_cooldowns.allow('catvoice', const Duration(milliseconds: 700))) {
      return;
    }
    await _playOneShot(
      assetFor(voice),
      volume: switch (voice) {
        CatVoice.yowl => 0.55,
        CatVoice.hiss => 0.42,
        CatVoice.trill || CatVoice.chirp => 0.42,
        CatVoice.meow => 0.55,
      },
      pan: pan,
      pitchJitter: 0.04,
      rate: voice.rate,
    );
  }

  /// Which recording answers [voice].
  ///
  /// One file today. The switch is the seam: drop `meow_2.wav` into the assets,
  /// name it here, and the call changes without touching any caller.
  static String assetFor(CatVoice voice) => 'sounds/meow.mp3';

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
    if (!cuesEnabled || !_initialized) return;
    if (!_cooldowns.allow('footstep', const Duration(milliseconds: 90))) return;
    try {
      await _steps.stop();
      await _steps.setVolume(0.16 + _rng.nextDouble() * 0.06);
      await _steps.setBalance(pan * 0.6);
      await _steps.setPlaybackRate(0.9 + _rng.nextDouble() * 0.2);
      await _steps
          .play(AssetSource('sounds/dog/step_${1 + _rng.nextInt(3)}.wav'));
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
        return _playOneShot('sounds/dog/crunch.wav',
            volume: 0.55, pan: pan, pitchJitter: 0.12);
      case DogCue.lap:
        return _playOneShot('sounds/dog/lap.wav',
            volume: 0.5, pan: pan, pitchJitter: 0.1);
      case DogCue.shake:
        return _playOneShot('sounds/dog/shake.wav', volume: 0.6, pan: pan);
      case DogCue.yawn:
        return _playOneShot('sounds/dog/yawn.wav', volume: 0.55, pan: pan);
      case DogCue.thud:
        if (!_cooldowns.allow('thud', const Duration(milliseconds: 400))) {
          return;
        }
        return _playOneShot('sounds/dog/thud.wav', volume: 0.5, pan: pan);
      case DogCue.sparkle:
        return _playOneShot('sounds/dog/sparkle.wav',
            volume: 0.5, pitchJitter: 0);
      case DogCue.boop:
        if (!_cooldowns.allow('boop', const Duration(milliseconds: 250))) {
          return;
        }
        return _playOneShot('sounds/dog/boop.wav',
            volume: 0.5, pan: pan, pitchJitter: 0.15);
      case DogCue.pantOn:
        return _startBodyLoop('sounds/dog/pant.wav', volume: 0.32);
      case DogCue.snoreOn:
        // `AU-09`: the sleep layer. A sleeping dog breathes first and only
        // occasionally snores, so the bed sound is its breathing at a slow rate
        // rather than the snore loop on its own. The snore sample is still the
        // body of the sound - it is the only sustained recording there is - but
        // pitched down and quietened it reads as breath, and a dog that snores
        // continuously for eight hours is a joke rather than an animal asleep.
        return _startBodyLoop('sounds/dog/snore.wav', volume: 0.26, rate: 0.72);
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
        // `AU-02`: shaped rather than a flat meow - a complaint is a yowl, a
        // greeting is a trill.
        return playCatVoice(
          cue == DogCue.whine ? CatVoice.yowl : CatVoice.meow,
          pan: pan,
        );
      case DogCue.happy:
        if (!_cooldowns.allow('purr', const Duration(seconds: 4))) return;
        return _playOneShot('sounds/purr.mp3', volume: 0.55, pan: pan);
      case DogCue.crunch:
        // `AU-07`: a cat eating is not a dog eating. Both crunch dry food, but a
        // cat's jaw is smaller and faster, so the same recording at a higher
        // playback rate and a lower volume is a small animal eating rather than
        // a dog. Distinct from the cat's *drinking* below, which is a different
        // sound entirely - a cat eats with its teeth and laps with its tongue.
        if (!_cooldowns.allow('catbites', const Duration(milliseconds: 420))) {
          return;
        }
        return _playOneShot('sounds/dog/crunch.wav',
            volume: 0.22, pan: pan, rate: 1.35);
      case DogCue.lap:
        // A cat laps faster and lighter than a dog, and without the dog's jaw
        // weight - hence the higher rate and the jitter.
        if (!_cooldowns.allow('catlap', const Duration(milliseconds: 380))) {
          return;
        }
        return _playOneShot('sounds/dog/lap.wav',
            volume: 0.24, pan: pan, pitchJitter: 0.25, rate: 1.25);
      case DogCue.snoreOn:
        // `AU-09`: a sleeping cat is not just a snore. It breathes - a quiet
        // purr at a sleeping volume, which is what a cat actually does on a
        // cushion in the afternoon.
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
        return _playOneShot('sounds/dog/bunny_squeak.wav',
            volume: 0.4, pan: pan, pitchJitter: 0.12);
      case DogCue.thud:
        if (!_cooldowns.allow('thump', const Duration(milliseconds: 500))) {
          return;
        }
        return _playOneShot('sounds/dog/thud.wav', volume: 0.75, pan: pan);
      case DogCue.footstep:
        if (!_cooldowns.allow('hop', const Duration(milliseconds: 280))) return;
        return _playOneShot('sounds/dog/bunny_step.wav',
            volume: 0.34, pan: pan, pitchJitter: 0.2);
      case DogCue.whine:
      case DogCue.pantOn:
      case DogCue.pantOff:
      case DogCue.snoreOn:
      case DogCue.snoreOff:
      case DogCue.purrOn:
      case DogCue.purrOff:
        return;
      case DogCue.crunch:
      case DogCue.lap:
        // `AU-07`: a rabbit eating is nearly silent - quiet, rapid nibbling
        // that a phone speaker barely carries. A rabbit has no jaw weight at
        // all, so this is the dog's crunch played very fast and very quiet,
        // which is what a rabbit working through a leaf actually sounds like.
        // Never a footstep: a mouth is not a paw.
        if (!_cooldowns.allow('nibble', const Duration(milliseconds: 300))) {
          return;
        }
        return _playOneShot('sounds/dog/crunch.wav',
            volume: 0.14, pan: pan, rate: 1.7);
      default:
        return playCue(cue, pan: pan);
    }
  }

  static Future<void> syncDogBehavior({
    required BehaviorType behavior,
    required double speed,
  }) async {
    if (!cuesEnabled || !_initialized) return;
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
    _isDog =
        s.contains('dog') || s.contains('puppy') || species.contains('كلب');
    _isCat = s.contains('cat') || species.contains('قط');
    _isBunny =
        s.contains('bunny') || s.contains('rabbit') || species.contains('أرنب');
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
      if (_isCat) {
        // `AU-02`: a cat does not make one sound for everything. Anger is a
        // hiss, a greeting is a trill, a complaint is a yowl, and the ordinary
        // meow is what is left. Same recording, four call shapes.
        final voice = switch (emotion) {
          PetEmotion.anger => CatVoice.hiss,
          PetEmotion.joy => CatVoice.trill,
          PetEmotion.sadness || PetEmotion.boredom => CatVoice.yowl,
          _ => CatVoice.meow,
        };
        unawaited(AudioService.playCatVoice(voice, pan: _pan));
      } else {
        unawaited(AudioService.playBunnyCue(cue, pan: _pan));
      }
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

  /// `AU-05`: how hard a cat is purring, 0..1. Only a cat purrs.
  void purrLevel(double level) {
    if (!_isCat) return;
    unawaited(AudioService.setPurrLevel(level));
  }

  /// `AU-10`: the sound of being touched, per species.
  ///
  /// A dog does not purr, so being stroked makes it huff softly; a cat purrs;
  /// a rabbit has almost no voice and answers with a soft squeak that it would
  /// not otherwise make. The cue exists for all three because "a hand is on me"
  /// is the same event, and what each animal does with it is not.
  ///
  /// Every one of these is a *one-shot*. A stroke must never start the body
  /// loop: the purr is owned by the safety clock in the brain, which starts it
  /// when the animal has been settled long enough and stops it when anything
  /// startles it. Letting a touch start the loop would leave a cat purring
  /// forever after a single pat, with nothing in the model to switch it off.
  void stroke() {
    if (_isCat) {
      // The soft breathy one, not the complaint: being touched is pleasant.
      unawaited(AudioService.playCatVoice(CatVoice.trill, pan: _pan));
    } else if (_isDog) {
      unawaited(AudioService.playCue(DogCue.happy, pan: _pan));
    } else if (_isBunny) {
      unawaited(AudioService.playBunnyCue(DogCue.happy, pan: _pan));
    }
  }

  /// `AU-11`: where the animal is standing, -1 (left) .. 1 (right).
  ///
  /// Stored rather than passed at every call site so the *body* sounds - the
  /// purr, the snore, the pant - can be panned too, not just the one-shots.
  /// A sound that stays in the centre while the animal walks across the room
  /// is the single thing that makes a pet app feel like a video and not a place.
  void place(double pan) {
    _pan = pan.clamp(-1.0, 1.0);
    unawaited(AudioService.setBodyPan(_pan));
  }

  double _pan = 0;
  double get pan => _pan;

  void dispose() {
    _lastBehavior = null;
    _lastEmotion = null;
    _isDog = false;
    unawaited(AudioService.stopAll());
  }
}
