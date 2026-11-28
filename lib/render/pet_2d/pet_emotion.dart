import 'dart:math' as math;

/// What the dog feels, as opposed to what it is doing.
///
/// The behavior engine already answers *doing* (walking, eating, sleeping).
/// Feelings are a separate channel: the same walk can be a happy trot or a
/// sulking shuffle, and the face is where the difference is drawn. Keeping the
/// two apart means a new behaviour never has to invent an expression and a new
/// expression never has to invent a behaviour.
enum PetEmotion {
  calm,
  joy,
  anger,
  sadness,
  fear,
  surprise,
  boredom,

  // --- The five the app was missing ---------------------------------------

  /// Asleep or nearly: lids heavy, ears slack, mouth closed and loose.
  /// Not the same as calm - a calm animal is awake and looking.
  sleepy,

  /// Fed, warm, nothing wanted. The lowest-arousal good mood there is, and the
  /// one a pet is actually in most of the time. Joy is an event; this is a
  /// state, which is why it needs its own face rather than borrowing joy's.
  content,

  /// A boundary was crossed and only just. Narrower than anger and it fades;
  /// the face is a warning, not a fight.
  annoyed,

  /// Something is worth investigating and nothing is decided yet.
  curious,

  /// What an animal shows after it has done something well. Head up, chest
  /// forward, tail high. It is not joy: joy is excited, this is *satisfied*.
  proud,
}

/// The face an emotion puts on the pet, in the same normalised units the
/// painter consumes: negative brow lowers the inner end, positive lifts it;
/// mouth curve is a smile sign; eye width and tremble are amounts, not angles.
///
/// Nine channels, not five. Brow, mouth and eye width are what a cartoon face
/// needs to read at all; the four added here are what separate three animals
/// with the same five dials. An ear is the loudest signal a cat or a rabbit
/// owns and it was living in a separate `PetCarriage`, which meant a face
/// could be joyful while the ears were pinned back in fear - two channels for
/// one emotion, free to disagree. They live together now: one emotion, one
/// answer, no drift.
class PetFace {
  const PetFace({
    required this.brow,
    required this.mouthCurve,
    required this.mouthOpen,
    required this.eyeWide,
    required this.tremble,
    this.earAngle = 0,
    this.earSpread = 0,
    this.pupil = 0,
    this.whisker = 0,
  });

  final double brow;
  final double mouthCurve;
  final double mouthOpen;
  final double eyeWide;
  final double tremble;

  /// Ear rotation about its root. Negative perks them forward and up,
  /// positive lays them back along the skull.
  final double earAngle;

  /// How far the two ears splay apart. A frightened animal's ears part; a
  /// curious one's come together and point.
  final double earSpread;

  /// Pupil dilation, -1 (a slit) .. 1 (a full round pupil). Wide means either
  /// very interested or very afraid, which is why it is not simply "happy".
  final double pupil;

  /// Whisker lift: negative droops them, positive fans them forward. A rabbit
  /// and a cat read here; a dog's whiskers barely move, so it stays near zero.
  final double whisker;

  @override
  bool operator ==(Object other) =>
      other is PetFace &&
      other.brow == brow &&
      other.mouthCurve == mouthCurve &&
      other.mouthOpen == mouthOpen &&
      other.eyeWide == eyeWide &&
      other.tremble == tremble &&
      other.earAngle == earAngle &&
      other.earSpread == earSpread &&
      other.pupil == pupil &&
      other.whisker == whisker;

  @override
  int get hashCode => Object.hash(
        brow,
        mouthCurve,
        mouthOpen,
        eyeWide,
        tremble,
        earAngle,
        earSpread,
        pupil,
        whisker,
      );
}

extension PetEmotionFace on PetEmotion {
  /// The face this emotion asks the painter to draw.
  ///
  /// The ear values are the *inner* truth and `PetCarriage.ear` is what the
  /// body does about it; they are written to agree here rather than derived
  /// from each other, because a spring-driven ear that lags a thought is right
  /// for a shuffle and wrong for a flinch.
  PetFace get face => switch (this) {
        PetEmotion.calm => const PetFace(
            brow: 0,
            mouthCurve: 0,
            mouthOpen: 0,
            eyeWide: 0,
            tremble: 0,
          ),
        PetEmotion.joy => const PetFace(
            brow: 0.15,
            mouthCurve: 0.8,
            mouthOpen: 0.55,
            eyeWide: 0,
            tremble: 0,
            earAngle: -0.22,
            earSpread: -0.1,
            pupil: 0.3,
            whisker: 0.35,
          ),
        PetEmotion.anger => const PetFace(
            brow: -0.85,
            mouthCurve: -0.5,
            mouthOpen: 0.1,
            eyeWide: -0.25,
            tremble: 0.15,
            earAngle: 0.55,
            earSpread: 0.15,
            pupil: -0.35,
            whisker: -0.4,
          ),
        PetEmotion.sadness => const PetFace(
            brow: 0.6,
            mouthCurve: -0.6,
            mouthOpen: 0.15,
            eyeWide: -0.35,
            tremble: 0.05,
            earAngle: 0.62,
            earSpread: 0.3,
            pupil: 0.1,
            whisker: -0.55,
          ),
        PetEmotion.fear => const PetFace(
            brow: 0.35,
            mouthCurve: -0.4,
            mouthOpen: 0.7,
            eyeWide: 0.9,
            tremble: 0.8,
            earAngle: 0.72,
            earSpread: 0.45,
            pupil: 0.85,
            whisker: -0.2,
          ),
        PetEmotion.surprise => const PetFace(
            brow: 0.7,
            mouthCurve: 0,
            mouthOpen: 0.45,
            eyeWide: 0.75,
            tremble: 0.1,
            // Ears snap up and forward - the opposite of fear's pinned-back
            // spread, which is the whole reason both channels exist.
            earAngle: -0.45,
            earSpread: -0.25,
            pupil: 0.7,
            whisker: 0.5,
          ),
        PetEmotion.boredom => const PetFace(
            brow: -0.15,
            mouthCurve: -0.2,
            mouthOpen: 0.25,
            eyeWide: -0.45,
            tremble: 0,
            earAngle: 0.22,
            earSpread: 0.12,
            pupil: -0.15,
            whisker: -0.25,
          ),
        PetEmotion.sleepy => const PetFace(
            brow: 0.12,
            mouthCurve: 0.05,
            mouthOpen: 0.3,
            // Lids low but not shut: the yawn that follows is what closes them.
            eyeWide: -0.65,
            tremble: 0,
            earAngle: 0.18,
            earSpread: 0.2,
            pupil: -0.4,
            whisker: -0.3,
          ),
        PetEmotion.content => const PetFace(
            brow: 0.05,
            mouthCurve: 0.32,
            mouthOpen: 0.05,
            // The eyes nearly closed in a squint of comfort, not of sleep.
            eyeWide: -0.3,
            tremble: 0,
            earAngle: -0.08,
            earSpread: 0,
            pupil: -0.1,
            whisker: 0.1,
          ),
        PetEmotion.annoyed => const PetFace(
            brow: -0.4,
            mouthCurve: -0.22,
            mouthOpen: 0.05,
            eyeWide: -0.1,
            tremble: 0.05,
            earAngle: 0.3,
            earSpread: 0.08,
            pupil: -0.2,
            whisker: -0.15,
          ),
        PetEmotion.curious => const PetFace(
            brow: 0.2,
            mouthCurve: 0.1,
            mouthOpen: 0.12,
            eyeWide: 0.25,
            tremble: 0,
            earAngle: -0.3,
            earSpread: -0.15,
            pupil: 0.5,
            whisker: 0.4,
          ),
        PetEmotion.proud => const PetFace(
            brow: 0.25,
            mouthCurve: 0.45,
            mouthOpen: 0.2,
            eyeWide: -0.05,
            tremble: 0,
            earAngle: -0.18,
            earSpread: -0.05,
            pupil: 0.05,
            whisker: 0.25,
          ),
      };
}

/// How an emotion sits on the body: the tail, ears, stance and wag rate the
/// motion layer springs toward, alongside the face.
///
/// The face says what the pet feels; the carriage is what gives it away from
/// across the room. A frightened dog with a happy tail is a bug the player sees
/// immediately, so both live in one place and cannot drift apart.
class PetCarriage {
  const PetCarriage({
    required this.tail,
    required this.ear,
    required this.drop,
    required this.lean,
    required this.wag,
  });

  /// Added to whatever tail angle the behaviour wants. Positive raises.
  final double tail;

  /// Added to the ear target. Positive pins the ears back, negative perks them.
  final double ear;

  /// How far the dog sinks into itself, 0..1 of the crouch the painter knows.
  final double drop;

  /// Forward (+) or backward (-) lean of the whole body.
  final double lean;

  /// Extra wag rate in hertz over the idle sway.
  final double wag;

  @override
  bool operator ==(Object other) =>
      other is PetCarriage &&
      other.tail == tail &&
      other.ear == ear &&
      other.drop == drop &&
      other.lean == lean &&
      other.wag == wag;

  @override
  int get hashCode => Object.hash(tail, ear, drop, lean, wag);
}

extension PetEmotionCarriage on PetEmotion {
  PetCarriage get carriage => switch (this) {
        PetEmotion.calm =>
          const PetCarriage(tail: 0, ear: 0, drop: 0, lean: 0, wag: 0),
        PetEmotion.joy => const PetCarriage(
            tail: 0.5, ear: -0.25, drop: 0, lean: 0.03, wag: 2.2),
        PetEmotion.anger => const PetCarriage(
            tail: -0.55,
            ear: 0.5,
            drop: 0.06,
            lean: 0.12,
            wag: 0.5,
          ),
        PetEmotion.sadness => const PetCarriage(
            tail: -0.6,
            ear: 0.6,
            drop: 0.18,
            lean: -0.05,
            wag: 0,
          ),
        PetEmotion.fear => const PetCarriage(
            tail: -0.8,
            ear: 0.7,
            drop: 0.3,
            lean: -0.12,
            wag: 0,
          ),
        PetEmotion.surprise => const PetCarriage(
            tail: 0.25,
            ear: -0.4,
            drop: 0,
            lean: 0,
            wag: 1.0,
          ),
        PetEmotion.boredom => const PetCarriage(
            tail: -0.1,
            ear: 0.2,
            drop: 0.08,
            lean: 0,
            wag: 0,
          ),
        PetEmotion.sleepy => const PetCarriage(
            tail: -0.35,
            ear: 0.45,
            drop: 0.22,
            lean: -0.03,
            wag: 0,
          ),
        PetEmotion.content => const PetCarriage(
            // Tail low and loose, not wagging: a content animal's tail hangs.
            tail: -0.05,
            ear: 0.05,
            drop: 0.05,
            lean: 0,
            wag: 0.2,
          ),
        PetEmotion.annoyed => const PetCarriage(
            tail: -0.25,
            ear: 0.3,
            drop: 0.04,
            lean: 0.05,
            wag: 0.3,
          ),
        PetEmotion.curious => const PetCarriage(
            // Weight forward, ears up, tail up but still.
            tail: 0.3,
            ear: -0.35,
            drop: 0,
            lean: 0.09,
            wag: 0.6,
          ),
        PetEmotion.proud => const PetCarriage(
            tail: 0.45,
            ear: -0.2,
            drop: 0,
            lean: 0.04,
            wag: 1.0,
          ),
      };
}

/// The sound an emotion lets out, chosen from the samples the app actually
/// ships. `none` matters as much as the rest: a pet that noises on its own
/// every few seconds is an alarm, not a companion.
enum PetVocalization { bark, whine, happy, none }

extension PetEmotionVoice on PetEmotion {
  PetVocalization get voice => switch (this) {
        PetEmotion.anger => PetVocalization.bark,
        PetEmotion.surprise => PetVocalization.bark,
        PetEmotion.sadness => PetVocalization.whine,
        PetEmotion.fear => PetVocalization.whine,
        PetEmotion.joy => PetVocalization.happy,
        PetEmotion.proud => PetVocalization.happy,
        // The new five are all quiet, and that is the point: an animal that
        // announced every mood would be an alarm. A curious pet is silent
        // because it is listening; a content one because it has nothing to say.
        PetEmotion.calm => PetVocalization.none,
        PetEmotion.boredom => PetVocalization.none,
        PetEmotion.sleepy => PetVocalization.none,
        PetEmotion.content => PetVocalization.none,
        PetEmotion.annoyed => PetVocalization.none,
        PetEmotion.curious => PetVocalization.none,
      };
}

/// The slow blink: a deliberate, unhurried closing of the eyes at someone.
///
/// Not a blink. A blink is 100 ms and protects the eye; this takes about a
/// second, both lids come down all the way, and it is aimed. In cats it is one
/// of the very few signals that means what people hope it means - it is
/// offered to animals and people the cat trusts, and it is returned.
///
/// It is modelled separately from [BlinkSchedule] for that reason: folding it
/// into the normal blink would make it indistinguishable from the thing every
/// animal does sixty times a minute, and it would stop being a signal.
class SlowBlink {
  SlowBlink({this.length = const Duration(milliseconds: 1100)});

  final Duration length;

  double _t = 0;
  double _cooldown = 0;

  /// True while the eyes are on their way down or up.
  bool get active => _t > 0;

  /// How closed the eyes are right now, 0..1. A smooth down-and-up: it holds
  /// shut for a moment in the middle, because a signal held too briefly is
  /// just a blink.
  double get closure {
    if (_t <= 0) return 0;
    final total = length.inMilliseconds / 1000.0;
    if (total <= 0) return 0;
    final u = 1 - (_t / total);
    // Down for the first 40%, held to 60%, up for the rest.
    if (u < 0.4) return u / 0.4;
    if (u < 0.6) return 1;
    return 1 - (u - 0.6) / 0.4;
  }

  /// Offer one. Rate-limited hard: the signal is rare and its rarity is most
  /// of its meaning. An animal that slow-blinked every ten seconds would be
  /// winking, which is a different and much worse thing.
  void offer({double cooldownSeconds = 45}) {
    if (_t > 0 || _cooldown > 0) return;
    _t = length.inMilliseconds / 1000.0;
    _cooldown = cooldownSeconds;
  }

  void step(double dt) {
    if (_t > 0) _t = math.max(0, _t - dt);
    if (_cooldown > 0) _cooldown = math.max(0, _cooldown - dt);
  }
}

// --- The Tell ---------------------------------------------------------------

/// The face an animal leaks for a fraction of a second before it puts the
/// polite one back on.
///
/// This is the single most human thing in the whole render layer, and it is
/// real: mammals have a fast, involuntary facial response that is masked
/// within a few hundred milliseconds by a social one. A dog that has been
/// left alone all day wags when you come back, and for about a third of a
/// second first, its face says something else.
///
/// It is a *leak*, not a look: it lasts [microLength], it cannot be triggered
/// by the player, and the pet never acknowledges it. Which is why it is worth
/// having - it is the one channel that cannot be performed.
class MicroExpression {
  MicroExpression({this.microLength = const Duration(milliseconds: 400)});

  final Duration microLength;

  PetEmotion? _leaked;
  double _left = 0;
  double _cooldown = 0;

  /// True while the true feeling is showing through.
  bool get leaking => _left > 0;

  /// What is showing through, if anything.
  PetEmotion? get leak => leaking ? _leaked : null;

  /// How strong the leak is, 1 at the first frame and 0 at the last.
  ///
  /// A tell that appeared and vanished at full strength would be a flicker,
  /// which reads as a rendering glitch rather than a feeling. It decays.
  double get strength {
    if (_left <= 0) return 0;
    final total = microLength.inMilliseconds / 1000.0;
    if (total <= 0) return 1;
    return (_left / total).clamp(0.0, 1.0);
  }

  /// Something happened that the animal does not want to show.
  ///
  /// Ignored if a leak is already running: the first honest reaction is the
  /// real one, and a second thought arriving 40 ms later must not overwrite
  /// it. Also rate-limited, because an animal that leaks every two seconds is
  /// not masking anything - the caller is just being noisy.
  void note(PetEmotion hidden, {double cooldownSeconds = 18}) {
    if (_left > 0 || _cooldown > 0) return;
    _leaked = hidden;
    _left = microLength.inMilliseconds / 1000.0;
    _cooldown = cooldownSeconds;
  }

  void step(double dt) {
    if (_left > 0) {
      _left = math.max(0, _left - dt);
      if (_left == 0) _leaked = null;
    }
    if (_cooldown > 0) _cooldown = math.max(0, _cooldown - dt);
  }
}

/// Emotional memory: a bad day does not end at midnight.
///
/// This is a slow, sticky bias that survives a night's sleep. It is not a
/// second emotion and it never draws a face on its own; it *shifts* the face
/// the pet would otherwise have. A pet that was frightened all evening wakes
/// up wary, with its ears a little lower than its mood alone would explain.
///
/// The reason it belongs here rather than in the needs system: the needs
/// system knows that a pet has been neglected, but only the face knows how
/// that *looks*. Keeping the bias next to the face means the drawing code
/// never has to consult a second system to know why the animal seems off.
class EmotionalMemory {
  EmotionalMemory({this.halfLifeHours = 9.0});

  /// Hours for the residue to halve. Nine hours is roughly a night: a bad
  /// evening is still faintly there in the morning and gone by the afternoon,
  /// which is the shape of a real grudge in a small animal.
  final double halfLifeHours;

  /// Residue per emotion, 0..1. Only the negative ones are worth carrying:
  /// a pet does not wake up still faintly delighted about yesterday.
  final Map<PetEmotion, double> _residue = {};

  /// How much bad feeling is still hanging over the animal, 0..1.
  double get total {
    var t = 0.0;
    for (final v in _residue.values) {
      t += v;
    }
    return t.clamp(0.0, 1.0);
  }

  /// The worst thing still in memory, or null when the animal is clear.
  PetEmotion? get dominant {
    if (_residue.isEmpty) return null;
    var best = 0.0;
    PetEmotion? which;
    for (final e in _residue.entries) {
      if (e.value > best) {
        best = e.value;
        which = e.key;
      }
    }
    return best < 0.12 ? null : which;
  }

  /// Something happened worth remembering.
  ///
  /// Only states that a pet would actually carry are recorded, and anger and
  /// joy are deliberately excluded: an animal that held a grudge over being
  /// told off would be a worse companion, and one that remembered being happy
  /// yesterday as a *current* mood is not remembering, it is stuck.
  void remember(PetEmotion e) {
    final weight = switch (e) {
      PetEmotion.fear => 1.0,
      PetEmotion.sadness => 0.8,
      PetEmotion.boredom => 0.35,
      PetEmotion.sleepy => 0.0,
      _ => 0.0,
    };
    if (weight <= 0) return;
    _residue[e] = ((_residue[e] ?? 0) + weight * 0.5).clamp(0.0, 1.0);
  }

  /// Let the whole thing decay. `hours` is simulated time, not wall-clock: a
  /// pet that was asleep for eight hours has had eight hours to get over it.
  void decay(double hours) {
    if (hours <= 0 || _residue.isEmpty) return;
    if (halfLifeHours <= 0) {
      _residue.clear();
      return;
    }
    final factor = math.pow(0.5, hours / halfLifeHours).toDouble();
    _residue.removeWhere((key, value) {
      final next = value * factor;
      if (next < 0.02) return true;
      _residue[key] = next;
      return false;
    });
  }

  /// Wipe it. Used when the player does something that earns a clean slate.
  void forget() => _residue.clear();
}

/// A mood that takes time to change.
///
/// The needs system can flip from "hungry" to "happy" between two frames - it
/// only knows the numbers. An animal does not do that. A bad afternoon is still
/// in the face an hour later, and a sudden fright fades over seconds, not
/// instantly. This is the piece that makes an expression look felt rather than
/// printed.
///
/// Two rules, and they are deliberately asymmetric:
///
/// * **Fear spikes fast and decays slowly.** The whole point of fear is that it
///   starts before you decide to feel it.
/// * **Everything else ramps in and runs down at the same slow rate**, because a
///   pet that slowly becomes joyful is a pet that noticed something, and one
///   that slowly stops being joyful is one that got over it.
class MoodInertia {
  MoodInertia({
    PetEmotion initial = PetEmotion.calm,
    this.rampSeconds = 1.8,
    this.fadeSeconds = 4.5,
    this.fearRampSeconds = 0.16,
    this.fearFadeSeconds = 7.0,
  }) : _settled = initial;

  final double rampSeconds;
  final double fadeSeconds;
  final double fearRampSeconds;
  final double fearFadeSeconds;

  PetEmotion _settled;
  PetEmotion _target = PetEmotion.calm;
  double _t = 1;

  /// The emotion actually on the face right now.
  PetEmotion get value => _t >= 1 ? _target : _settled;

  /// What it is moving toward.
  PetEmotion get target => _target;

  /// True while the face is still catching up.
  bool get settling => _t < 1;

  /// How far through the change it is, 0..1.
  double get progress => _t.clamp(0.0, 1.0);

  /// Ask for a new mood. Asking for the one it is already heading to is not an
  /// event, so it does not restart the clock - otherwise a caller that passes
  /// the same mood every frame would hold the pet permanently frozen between
  /// two expressions.
  void want(PetEmotion next) {
    if (next == _target) return;
    _settled = value;
    _target = next;
    _t = 0;
    // The very first call has nothing to move away from; snap so an app that
    // opens on a startled pet does not spend two seconds blank.
    if (_settled == _target) _t = 1;
  }

  void step(double dt) {
    if (_t >= 1) return;
    final duration = _target == PetEmotion.fear
        ? fearRampSeconds
        : _settled == PetEmotion.fear
            ? fearFadeSeconds
            // "Ramping up" is not `index >` anything: enum order is not
            // intensity, and using it would silently reclassify every emotion
            // the day a new value is inserted in the middle. What actually
            // decides the speed is whether the animal is moving *toward* a
            // low-arousal state or away from one.
            : _isLowEnergy(_target) && !_isLowEnergy(_settled)
                ? fadeSeconds
                : rampSeconds;
    if (duration <= 0) {
      _t = 1;
      return;
    }
    _t = (_t + dt / duration).clamp(0.0, 1.0);
    if (_t >= 1) _settled = _target;
  }

  static bool _isLowEnergy(PetEmotion e) =>
      e == PetEmotion.calm ||
      e == PetEmotion.content ||
      e == PetEmotion.sleepy ||
      e == PetEmotion.boredom;

  /// Jump straight to a mood with no transition. Only for restoring a saved
  /// state, where the pet was already feeling this before the app closed.
  void snapTo(PetEmotion next) {
    _settled = next;
    _target = next;
    _t = 1;
  }
}

/// Two feelings at once, resolved into one face.
///
/// Real animals do not have eighteen expressions; they have a small set of
/// blends, and the blends are where the character lives. A dog that is
/// frightened *and* pleased (someone it loves has just appeared, loudly) does
/// not pick one: it shows both, and the result is what people call "excited".
/// Resolving the blend here means no caller has to invent a third emotion.
PetEmotion blendOf(PetEmotion a, PetEmotion b) {
  if (a == b) return a;
  // Order-independent: the table is read as an unordered pair.
  final pair = {a, b};
  if (pair.length != 2) return a;

  bool has(PetEmotion x) => pair.contains(x);

  // Fear plus anything positive is excitement, the single most common blend a
  // pet owner sees: tail going, body pulled back, mouth open.
  if (has(PetEmotion.fear) && (has(PetEmotion.joy) || has(PetEmotion.proud))) {
    return PetEmotion.joy;
  }
  // Joy plus surprise used to resolve to joy, on the theory that a delighted
  // animal is a happy one. That rule made every startle invisible on a happy
  // pet: `flash(surprise)` landing on joy drew a smiling face, which is the
  // precise failure a flinch exists to prevent. A startle must always show, so
  // this pair now falls through to the priority loop below and keeps surprise.
  // Sadness plus anger is frustration, which reads on an animal as plain
  // anger with a sag: anger's face, sadness' carriage is the honest split, and
  // the face is what the caller asked about.
  if (has(PetEmotion.sadness) && has(PetEmotion.anger)) {
    return PetEmotion.annoyed;
  }
  // Anger plus surprise is a startle-flinch: annoyed, not enraged.
  if (has(PetEmotion.anger) && has(PetEmotion.surprise)) {
    return PetEmotion.annoyed;
  }
  // Boredom plus curiosity is what an animal looks like when something finally
  // happens after a long nothing.
  if (has(PetEmotion.boredom) && has(PetEmotion.curious)) {
    return PetEmotion.curious;
  }
  // Fatigue beats everything except fear: a tired animal's face relaxes
  // regardless of what it was feeling a moment ago.
  if (has(PetEmotion.sleepy) &&
      !has(PetEmotion.fear) &&
      !has(PetEmotion.anger)) {
    return PetEmotion.sleepy;
  }
  // Anything else: the more intense of the two wins, in the order the enum
  // declares - fear, anger, sadness, surprise, joy, annoyance, curiosity,
  // sleepiness, boredom, contentment, calm.
  for (final e in const [
    PetEmotion.fear,
    PetEmotion.anger,
    PetEmotion.sadness,
    PetEmotion.surprise,
    PetEmotion.annoyed,
    PetEmotion.curious,
    PetEmotion.proud,
    PetEmotion.joy,
    PetEmotion.sleepy,
    PetEmotion.boredom,
    PetEmotion.content,
  ]) {
    if (has(e)) return e;
  }
  return a;
}

/// How a need shows on the body as opposed to on the mouth.
///
/// The app used to put hunger entirely in a mouth shape, which meant a hungry
/// pet and a bored pet had the same face. A hungry animal looks first: the eyes
/// go to where food comes from, the nostrils work, and the whole head lifts and
/// scans. This is that offset, in the same normalised units as [PetFace].
class NeedTell {
  const NeedTell({
    this.gazeBiasY = 0,
    this.headLift = 0,
    this.nostril = 0,
  });

  /// Where the eyes drift, as an offset to the look target. Negative is up.
  final double gazeBiasY;

  /// How much the head lifts and scans, 0..1.
  final double headLift;

  /// Nostril flare, 0..1. A hungry animal smells the room harder.
  final double nostril;

  bool get isNeutral => gazeBiasY == 0 && headLift == 0 && nostril == 0;
}

/// Derive the body's answer to a need.
///
/// Hunger is the one with a real tell: an animal that has not eaten searches.
/// Thirst looks much the same from outside, so it shares the channel rather
/// than pretending to have its own - the app has one food source and one water
/// source, and inventing a second expression for them would be detail the
/// player could not act on differently.
NeedTell needTell({double? fullness, double? hydration}) {
  final hungry = (1 - (fullness ?? 1)).clamp(0.0, 1.0);
  final thirsty = (1 - (hydration ?? 1)).clamp(0.0, 1.0);
  final drive = math.max(hungry, thirsty);
  if (drive < 0.45) return const NeedTell();
  // Ramps in from 45% and saturates at 90%: a pet that is slightly peckish
  // should not be scanning the room.
  final t = ((drive - 0.45) / 0.45).clamp(0.0, 1.0);
  return NeedTell(
    gazeBiasY: -26 * t,
    headLift: 0.7 * t,
    nostril: t,
  );
}

/// Turns the mood string the needs system writes into an emotion.
///
/// Total on purpose: an unknown or half-written mood must still land on a
/// face, never on an exception. Strain outranks the label, because a pet the
/// simulation is pushing hard is frightened whatever word was stored for it.
///
/// The five newer emotions are reached from a state tuple as well, not from
/// the mood string alone, because they are not moods - they are conditions.
/// "Content" is not a word the needs system ever writes; it is what a pet with
/// nothing wanting looks like. Deriving them here keeps one function as the
/// single door into the face.
PetEmotion emotionFor({
  required String mood,
  required double stress,
  double? energy,
  double? fullness,
  bool asleep = false,
}) {
  if (stress >= 0.85) return PetEmotion.fear;
  final base = switch (mood) {
    'excited' || 'happy' => PetEmotion.joy,
    'sad' || 'lonely' => PetEmotion.sadness,
    'stressed' => PetEmotion.anger,
    'hungry' => PetEmotion.boredom,
    _ => PetEmotion.calm,
  };
  // A pet that is asleep is sleepy whatever else is on its mind: the eyes are
  // shut, and a joyful face behind shut lids is invisible anyway. This check
  // comes after strain (a nightmare is still fear) and before everything else.
  if (asleep && base != PetEmotion.fear) return PetEmotion.sleepy;
  // Well fed and rested, with nothing to be upset about: content, which is a
  // different face from calm because calm is still watching. Both numbers must
  // be *known*: a caller that does not say how full the pet is must not be
  // assumed to be saying "full", or every pet in the app would be content
  // forever and the calm face would never be drawn again.
  if (base == PetEmotion.calm &&
      energy != null &&
      fullness != null &&
      energy >= 0.72 &&
      fullness >= 0.7) {
    return PetEmotion.content;
  }
  return base;
}
