import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../core/models/behavior_type.dart';
import '../pet_2d/pet_emotion.dart';
import '../pet_2d/springs.dart';
import 'dog_particles.dart';
import 'dog_rig.dart';

part 'species_profile.dart';

/// Whole-body stances the dog blends between.
enum DogPosture {
  stand,
  sit,
  lie,
  sleep,
  bow,
  beg,
  crouch,
  dangle,
  loaf,
  sphinx,
  flopped
}

/// Short self-contained actions that ride on top of a posture.
enum DogAction {
  none,
  sniff,
  scratch,
  yawn,
  stretch,
  shake,
  lookAround,
  headTilt,
  chaseTail,
  eat,
  drink,
  jump,
  wiggle,
  bellyKick,
  startle,
  lick,

  // --- Cat repertoire -------------------------------------------------------
  // Kept in the same enum rather than a per-species one, because posture,
  // priority and the solve pass are shared machinery: a cat's pounce is still
  // "an action with an envelope" to everything downstream. What differs is
  // which species can choose it, which is the profile's business.

  /// Sitting up, tail vertical, rubbing a cheek on whatever is in reach: the
  /// way a cat greets someone it is pleased to see.
  greet,

  /// Pressing the front paws alternately into something soft. A kitten habit a
  /// cat keeps for life, aimed at a bed it intends to stay on.
  knead,

  /// The hunt: flatten, stare, wiggle the rump, launch. One action, because
  /// the four beats only read as a cat when they arrive in that order.
  stalk,

  /// A soft warning nip. No blood, no anger - the end of patience.
  loveBite,

  /// Eyes only: tracking something small and moving without moving the body.
  watchSomething,

  /// Getting into a box that is already in the room.
  boxSit,

  /// Sitting precisely inside a circle drawn on the floor, which cats do.
  circleSit,

  // --- Dog repertoire -------------------------------------------------------

  /// The whole-body greeting: run up, tail going, and a full rear-end wag.
  /// A cat answers a returning person with its tail; a dog answers with its
  /// entire back half, which is a different order of enthusiasm.
  runToGreet,

  /// Front paws alternately into the ground, soil out behind.
  dig,

  /// Carrying something around, visibly, for no reason except having it.
  carry,

  /// Three turns on the spot before lying down. Nobody knows why.
  turnBeforeSleep,

  /// A bark with a backward hop: the answer to a sudden noise.
  alarmBark,

  /// Leaning the body's weight against a person's leg.
  leanOn,

  // --- Rabbit repertoire ----------------------------------------------------

  /// Up on the hind legs, front paws to the chest, looking over something.
  periscope,

  /// Raking a hind foot past the ear.
  washEar,

  /// Chewing something that should not be chewed. Slow, and it leaves debris.
  gnaw,

  /// Onto the side, all at once, because it feels safe.
  flop,

  // --- Shared, event-driven ------------------------------------------------

  /// A short burst of running with no destination: sharp turns, the body low
  /// over the front legs, dust coming up. Dogs do this and nothing else does.
  ///
  /// Never reachable from the idle repertoire. A zoomie is an *overflow* - it
  /// happens because the animal is too happy and too rested to stand still -
  /// and putting it on a timer would make it a tic instead of an event.
  zoom,
}

/// Sounds the body asks for. The stage turns them into audio, so the brain
/// stays testable and silent.
enum DogCue {
  footstep,
  bark,
  yip,
  whine,
  happy,
  sniff,
  crunch,
  lap,
  shake,
  yawn,
  thud,
  sparkle,
  boop,
  pantOn,
  pantOff,
  snoreOn,
  snoreOff,

  /// A cat's contentment loop, started and stopped by the safety clock.
  purrOn,
  purrOff,
}

/// Decides, frame by frame, where every part of the dog is.
///
/// Feet are planted: the gait clock advances with the distance actually
/// travelled, so a paw on the ground stays where it was put while the body
/// passes over it. Everything that reacts (posture, ears, tail, face) goes
/// through springs, so it lags, overshoots and settles like flesh.
class DogBrain {
  DogBrain({int seed = 7, this.kind = PetKind.dog, double growth = 1.0})
      : _seed = seed,
        _prop = SpeciesProportions.of(kind).at(growth),
        _growth = growth.clamp(0.0, 1.0),
        _rng = math.Random(seed),
        // A blink is decorative: it must never draw from `_rng`, because that
        // would shift every downstream idle decision and change the animal's
        // personality from a cosmetic detail. Its own stream, seeded from the
        // same number so the whole brain still reproduces from one seed.
        _blinkRng = math.Random(seed ^ 0x5B1),
        _drift = ValueNoise(seed: seed),
        _blink = BlinkSchedule(
          period: 3.6 + (seed % 5) * 0.31,
          duration: 0.12,
          seed: seed,
        ) {
    _nextIdleAction = 3 + _rng.nextDouble() * 4;
    for (final p in _table[DogPosture.stand]!._fields) {
      _post.add(SpringDamper(target: p, stiffness: 60, dampingRatio: 0.9));
    }
  }

  /// Dog, cat or bunny: one engine, each species' own body and habits.
  final int _seed;
  final PetKind kind;
  final SpeciesProportions _prop;
  Map<DogPosture, PostureTargets> get _table => _postures;
  late final Map<DogPosture, PostureTargets> _postures = _grownTable();

  /// Torso thickness relative to an adult of this species, 1.0 when grown.
  ///
  /// Read by the painter so the outline widens with age. The brain owns it
  /// because the brain already owns the age, and two owners of one number is
  /// how a drawn body stops matching the skeleton it is drawn on.
  double get bodyScale => _prop.bodyScale;

  /// Where this animal is between newborn (0) and adult (1).
  ///
  /// The brain needs it, not only the painter: an animal whose legs are short
  /// but whose hips are still at adult height does not stand on the ground.
  /// Both numbers come from the same growth factor so the body and the
  /// geometry can never disagree.
  final double _growth;

  /// The species' posture table, re-measured for this animal's age.
  ///
  /// A juvenile's table is not a scaled copy of the adult's: the vertical
  /// numbers follow the legs and the horizontal ones the torso, because those
  /// two grow at different rates and a single factor would make a small adult
  /// instead of a young animal.
  Map<DogPosture, PostureTargets> _grownTable() {
    final base = PostureTargets.tableFor(kind);
    if (_growth >= 0.999) return base;
    final adult = SpeciesProportions.of(kind);
    final legs = _prop.frontUpper / adult.frontUpper;
    final torso = _prop.bodyScale;
    return {
      for (final e in base.entries)
        e.key: e.value.juvenileWithHead(
          legs: legs,
          torso: torso,
          headScale: _prop.headScale,
          adultHeadScale: adult.headScale,
        ),
    };
  }

  /// A rabbit's twisting happy leap: seconds left.
  double _binky = 0;

  final math.Random _rng;
  final math.Random _blinkRng;
  final ValueNoise _drift;
  BlinkSchedule _blink;
  final DogParticles particles = DogParticles();
  final List<DogCue> _cues = <DogCue>[];

  double _time = 0;
  double get time => _time;

  // --- State -----------------------------------------------------------------
  BehaviorType _behavior = BehaviorType.idle;
  BehaviorType get behavior => _behavior;

  DogPosture _posture = DogPosture.stand;
  DogPosture get posture => _posture;

  /// A posture chosen by the dog itself while idle (sit for a while, lie
  /// down), with how long it keeps it.
  DogPosture? _idlePosture;
  double _idlePostureLeft = 0;

  DogAction _action = DogAction.none;
  double _actionTime = 0;
  double _actionLength = 0;
  DogAction get action => _action;

  double _nextIdleAction = 4;
  bool _pickedUp = false;
  bool get pickedUp => _pickedUp;

  PetEmotion _flash = PetEmotion.calm;
  double _flashLeft = 0;

  /// The mood the face is actually showing, which is not always the mood the
  /// simulation just wrote. A pet that flipped from hungry to joyful between
  /// two frames has not *become* joyful yet.
  final MoodInertia _moodInertia = MoodInertia();

  /// The true feeling leaking through for a fraction of a second, and the
  /// composed expression it is leaking past.
  final MicroExpression _tell = MicroExpression();

  /// The deliberate, unhurried blink that means trust.
  final SlowBlink _slowBlink = SlowBlink();

  /// A bad day, carried into the next one.
  final EmotionalMemory _memory = EmotionalMemory();

  /// What yesterday still does to the face, if anything.
  PetEmotion? get emotionalResidue => _memory.dominant;

  /// How much of it is left, 0..1. Exposed so a test can watch the residue
  /// shrink instead of only checking whether it crosses the visibility floor -
  /// "still haunted" and "not fading at all" look identical from the outside.
  double get emotionalResidueAmount => _memory.total;

  /// Let the residue fade by simulated hours. Called when the app has been
  /// away: eight hours asleep is eight hours of getting over it, whether the
  /// player was watching or not.
  void letTimePass(int hours) {
    if (hours <= 0) return;
    _memory.decay(hours.toDouble());
  }

  /// A bad night happened to this animal.
  ///
  /// Exists so a session's history can be replayed into the face without
  /// staging an actual fright - and so the behaviour is testable. It is not a
  /// shortcut around the real path: `feel(PetEmotion.fear)` records the same
  /// residue, this just makes the residue large enough to outlive a night.
  void fearfulNight() {
    _memory.remember(PetEmotion.fear);
    _memory.remember(PetEmotion.fear);
  }

  /// How a need shows in where the animal looks. Set from outside, because
  /// the brain has no idea what its own fullness is - that is the simulation's
  /// number, not the body's.
  NeedTell _needTell = const NeedTell();
  void noteNeeds({double? fullness, double? hydration}) {
    _needTell = needTell(fullness: fullness, hydration: hydration);
  }

  /// What the head and eyes do about an unmet need.
  NeedTell get needTellNow => _needTell;

  /// Whether the animal is offering a slow blink right now, and how shut its
  /// eyes are because of it.
  bool get slowBlinking => _slowBlink.active;

  double get slowBlinkClosure => _slowBlink.closure;

  /// 0..1 a leg or ear moving in sleep. Zero whenever the animal is awake.
  ///
  /// Driven by the drift noise rather than by a fresh random draw, so it costs
  /// nothing per frame and the same seed still produces the same night. The
  /// frequency is deliberately low - real twitches come in short irregular
  /// bursts every half minute or so, and a fast oscillation would look like a
  /// seizure instead of a dream.
  double get _dreamTwitch {
    if (_posture != DogPosture.sleep) return 0;
    // A slow envelope that spends most of its time near zero: the animal is
    // still, then something happens, then it is still again.
    final e = _drift.at(_time * 0.35 + 21);
    return (e.abs() < 0.55 ? 0.0 : (e.abs() - 0.55) / 0.45).clamp(0.0, 1.0);
  }

  /// A short flash (a reaction to an event) outranks the settled mood, which
  /// is the right order: a dog that was content and has just been startled is
  /// startled, not content-with-a-wide-mouth.
  ///
  /// A flash is *also* a leak: it goes through the inertia instantly, because
  /// the whole point of a flinch is that it does not wait to be scheduled.
  ///
  /// A flash does not however *erase* the mood it lands on. Someone the animal
  /// loves appearing loudly while it is dozing produces `blendOf(sleepy, joy)`
  /// - a pet that wakes up pleased - not a pet that was never asleep. Passing
  /// the pair through `blendOf` is what makes the mood a background rather
  /// than something the event overwrites.
  PetEmotion get emotion {
    if (_tell.leaking) return _tell.leak!;
    if (_flashLeft > 0) {
      final mood = _moodInertia.value;
      return mood == _flash ? _flash : blendOf(mood, _flash);
    }
    return _moodInertia.value;
  }

  /// The mood the simulation believes the animal is in, before inertia and
  /// before any leak. Exposed for tests and for the debug overlay; nothing in
  /// the drawing path should use it, because it is the *intention* rather than
  /// the face.
  PetEmotion get settledEmotion => _moodInertia.target;

  /// Offer a slow blink of trust, if this species does that at all and if the
  /// animal is calm enough to mean it.
  void offerSlowBlink() {
    if (!_profile.slowBlinks) return;
    // The settled mood, not the emotion: a flash of surprise is not a reason
    // to refuse a signal that the animal's actual state would permit.
    final s = _moodInertia.target;
    if (s == PetEmotion.fear || s == PetEmotion.anger) return;
    _slowBlink.offer();
  }

  /// Seconds of bliss left after a stroke (eyes ^ ^, leaning in).
  double _bliss = 0;

  /// How much the animal is currently enjoying being touched, 0 upwards.
  ///
  /// Read-only and exposed because it is the one honest measure of whether a
  /// petting interaction is working; the painter turns it into eyes and blush,
  /// and tests need to assert it rather than infer it from a drawn frame.
  double get bliss => _bliss;

  bool _stroking = false;

  /// How long a hand has been on the animal without a break. Past the
  /// species' tolerance it asks to be put down, once, and stops gaining bliss.
  double _touchFor = 0;
  bool _hadEnough = false;

  /// How long nothing has happened to it. A cat's patience is much shorter
  /// than a dog's, and when it runs out the animal gives up and sleeps.
  double _boredFor = 0;
  bool _boredomNoted = false;

  /// True once the animal has asked to play during the current boredom
  /// episode. Cleared when something finally happens, so it can ask again next
  /// time, but never twice in the same stretch of nothing.
  bool _askedToPlay = false;

  /// Whether the animal has asked the player for something.
  bool get askedToPlay => _askedToPlay;

  /// Licks left in the current grooming bout.
  ///
  /// A cat does not lick once and stop: it works through five or six strokes of
  /// the tongue at a time. Modelling that as one action that re-arms itself
  /// keeps the drawn action short and the behaviour long, which is how it
  /// actually looks.
  int _lickLeft = 0;

  /// How long the animal has been still and content.  ///
  /// Separate from [_boredFor], which counts *nothing happening*. This counts
  /// *nothing wrong*: safety rather than stimulation. A cat purrs off this
  /// clock, which is why a purr means "I have decided nothing is going to
  /// happen" and not "I am having fun".
  double _settledFor = 0;
  bool _purring = false;

  /// True while the animal is making its contentment audible.
  bool get purring => _purring;

  /// `AU-05`: how hard the cat is purring, 0..1.
  ///
  /// A purr is not a switch. A cat settles, starts a quiet purr, and it grows
  /// as the animal relaxes — the volume *is* the signal, and a purr pinned at
  /// one level is a motor. Driven by how long it has been undisturbed and by
  /// how much stroking it is getting, and it never reaches full volume: the top
  /// of the range is still a quiet sound you notice only when you stop talking.
  double get purrLevel => _purrLevel;
  double _purrLevel = 0;

  /// How long it has been still and content, in seconds - exposed so a test
  /// can assert the purr is tied to safety rather than to joy.
  double get settledFor => _settledFor;

  /// `GR-01`: whether the animal is down on the floor, whatever shape that is.
  ///
  /// A cat's loaf, a dog's sphinx and a rabbit's flop are the same *event* -
  /// the animal has settled - in three different silhouettes. Anything that
  /// asks "is it lying down?" must ask this, not `== DogPosture.lie`, or it
  /// will silently stop matching the moment the species uses its own shape.
  bool get isResting => _isRestPosture(_posture);

  /// Whether [posture] is any of the settled shapes.
  ///
  /// Static because the same question is asked about two different fields: the
  /// posture the animal is *in* (`_posture`) and the one it has *asked for*
  /// (`_idlePosture`). Answering them with different code is how they drift.
  static bool _isRestPosture(DogPosture? posture) =>
      posture == DogPosture.lie ||
      posture == DogPosture.loaf ||
      posture == DogPosture.sphinx ||
      posture == DogPosture.flopped;

  /// Whether the animal has settled down or is about to.
  bool get isRestingIntent => _isRestPosture(_idlePosture);

  /// Whether the animal is deeply asleep rather than merely resting.
  bool get isAsleep => _posture == DogPosture.sleep;

  /// Set when the person comes back to the app, so the next idle fidget is a
  /// greeting rather than whatever the repertoire rolled.
  ///
  /// A cat that is pleased to see you does not wait for a random draw to
  /// notice; it walks up with its tail vertical the moment you return. One
  /// shot: consumed by the gesture it produces.
  bool _petWantsGreeting = false;
  bool get petWantsGreeting => _petWantsGreeting;

  /// The person has just come back. Ask for one greeting.
  void greetOnReturn() {
    _petWantsGreeting = true;
    // A greeting is not a wander: get the animal out of any settled posture so
    // the gesture has somewhere to happen.
    _idlePosture = null;
    _nextIdleAction = 0.4 + _rng.nextDouble() * 0.6;
  }

  /// How long the animal still has to read this place with its nose.
  ///
  /// A dog that has just been sent somewhere new sniffs before it does
  /// anything else, and it is not distractible while it does. That is a real
  /// constraint on a dog's attention, not decoration, so it is a timer that
  /// the idle repertoire has to wait behind.
  double _sniffBoutLeft = 0;

  /// The animal has just arrived somewhere it has not been. Start reading.
  void arriveSomewhereNew() {
    _sniffBoutLeft = _profile.sniffBout.inMilliseconds / 1000.0;
    _nextIdleAction = math.min(_nextIdleAction, 0.15);
  }

  /// Whether a new place is still being read.
  bool get readingThePlace => _sniffBoutLeft > 0;

  /// True while the person's finger is resting close enough to lean on.
  ///
  /// Set from outside because only the screen knows where the finger is. The
  /// brain cannot see the cursor, and inventing a fake one would be a lie
  /// dressed as a feature.
  bool _personNearby = false;
  void notePersonNearby(bool near) => _personNearby = near;

  /// Whether the animal is currently resting its weight against the person.
  bool get leaningOnPerson =>
      _action == DogAction.leanOn && _profile.leansOnPeople;

  /// True while the dog is panting hard enough to be drooling.
  bool get drooling => _profile.droolsWhenExcited && _exertion > 0.7;

  /// Turns left before the dog will lie down.
  ///
  /// Three, and nobody knows why. What matters is that the sleep posture has
  /// to wait for them: a dog that lay down and *then* turned in circles would
  /// be a dog doing it in the wrong order, which is the whole failure mode
  /// this sort of detail exists to avoid.
  ///
  /// Modelled as **one** action containing three sways rather than three
  /// actions. Three separate actions would mean three separate decisions to
  /// turn, with a gap between them in which the dog is doing nothing - and a
  /// ritual with pauses in it is not a ritual.
  static const int turnsBeforeLying = 3;

  /// Whether this sleep already had its turns.
  bool _turnedBeforeSleep = false;

  /// Whether the animal is mid-ritual right now.
  bool get circlingBeforeSleep =>
      _profile.circlesBeforeSleep && _action == DogAction.turnBeforeSleep;

  /// How long an unknown sound has held this animal still.
  ///
  /// A rabbit does not startle and then look, the way a dog does. It stops -
  /// completely, mid-step if necessary - because movement is what gets a prey
  /// animal noticed. The freeze is therefore not an action that plays out; it
  /// is a state the body is held in, and nothing else may start until it ends.
  double _freezeLeft = 0;

  /// Whether the animal is holding still because of a sound.
  bool get frozen => _freezeLeft > 0;

  /// Something was heard and could not be identified. Freeze, if this species
  /// freezes at all.
  void hearSomethingUnknown() {
    final length = _profile.freezeLength.inMilliseconds / 1000.0;
    if (length <= 0) return;
    _freezeLeft = length;
    // Everything stops: the current action is abandoned, not finished.
    _action = DogAction.none;
    _actionTime = 0;
    _idlePosture = null;
  }

  /// True while the rabbit is backed into a corner.
  bool get backedIntoCorner =>
      _profile.retreatsToCorner && _idlePosture == DogPosture.crouch && _afraid;

  bool _afraid = false;

  /// Nose twitches per second, right now.
  ///
  /// A rabbit's nose is a readout of attention, and it is worth modelling
  /// because it is the one channel that keeps running when the animal is doing
  /// nothing: calm, it ticks over; interested, it races; frightened, it nearly
  /// stops. Driving the drawn twitch from this instead of from a fixed
  /// constant is the difference between a nose that means something and a nose
  /// that is decoration.
  double get noseTwitchHz {
    final calm = _profile.noseTwitchCalm;
    if (calm <= 0) return 0;
    if (_freezeLeft > 0 || emotion == PetEmotion.fear) {
      // Terrified: the nose almost stops. This is the detail that makes a
      // freeze read as fear rather than as a pause.
      return calm * 0.4;
    }
    if (_action == DogAction.sniff ||
        _lookTarget != null ||
        emotion == PetEmotion.surprise) {
      return _profile.noseTwitchAlert;
    }
    return calm;
  }

  /// True while a cat is holding its head still and tracking with its eyes.
  bool get tracksWithHeadOnlyNow =>
      _lookTarget != null && _profile.tracksWithHeadOnly;

  double _facing = 1;
  double get facing => _facing;
  final SpringDamper _turn =
      SpringDamper(target: 1, stiffness: 90, dampingRatio: 0.85);

  /// The bed puffs out (a little overshoot) when the pet goes to sleep.
  final SpringDamper _bed =
      SpringDamper(target: 0, stiffness: 70, dampingRatio: 0.6);

  /// How far through a turn the body is: 0 = side on, 1 = facing the viewer.
  double get _turning => (1 - _turn.value.abs()).clamp(0.0, 1.0);

  /// Gait clock (cycles) and how strongly the gait is applied (0..1).
  double _gaitPhase = 0;
  final SpringDamper _gaitAmount =
      SpringDamper(target: 0, stiffness: 40, dampingRatio: 1);

  /// The gait clock, for tests only.
  ///
  /// `stillBody` is a stored setting; without reading the phase there is no
  /// way to tell a setting that moves the animal from one that only gets
  /// written. Tests assert on this, nothing in the app reads it.
  @visibleForTesting
  double get debugGaitPhase => _gaitPhase;

  /// The applied stride amplitude, for tests only. See [debugGaitPhase].
  @visibleForTesting
  double get debugGaitAmount => _gaitAmount.value;

  /// The motion scale after clamping, as the drawing sees it.
  double get debugMotion => _motion;

  /// Whether the animal's own motion is fully stopped, from either input.
  bool get debugFrozen => _frozen;

  SpeciesGait _gait = SpeciesGait.walk;
  final List<bool> _footDown = [true, true, true, true];

  final List<SpringDamper> _post = <SpringDamper>[];

  // Secondary motion.
  final SpringDamper _earNear =
      SpringDamper(target: 0, stiffness: 120, dampingRatio: 0.32);
  final SpringDamper _earFar =
      SpringDamper(target: 0, stiffness: 104, dampingRatio: 0.36);
  late final List<SpringDamper> _tail = List.generate(
    _prop.tailSegments,
    (i) => SpringDamper(
      target: 0,
      // Stiff at the root, loose at the tip, whatever the tail's length (a
      // fixed step per segment went negative on a cat's long tail).
      stiffness: 260 - i * (170 / math.max(1, _prop.tailSegments - 1)),
      dampingRatio: 0.42 + i * 0.03,
    ),
  );
  final SpringDamper _headTurn =
      SpringDamper(target: 0, stiffness: 70, dampingRatio: 0.8);

  /// Signed yaw of the head toward whatever it is looking at, -1..1.
  ///
  /// Slower and softer than [_headTurn], because the two are different
  /// motions: `_headTurn` swings the *drawing* between profile and front, and
  /// this one actually turns the muzzle left or right. An animal that swings
  /// its whole head round in two frames looks like a camera pan.
  final SpringDamper _headYaw =
      SpringDamper(target: 0, stiffness: 34, dampingRatio: 0.85);
  final SpringDamper _lean =
      SpringDamper(target: 0, stiffness: 90, dampingRatio: 0.55);
  final SpringDamper _lift =
      SpringDamper(target: 0, stiffness: 150, dampingRatio: 0.45);
  final SpringDamper _squash =
      SpringDamper(target: 0, stiffness: 320, dampingRatio: 0.85);
  final SpringDamper _brow =
      SpringDamper(target: 0, stiffness: 120, dampingRatio: 0.7);
  final SpringDamper _mouthCurve =
      SpringDamper(target: 0, stiffness: 120, dampingRatio: 0.7);
  final SpringDamper _eyeWide =
      SpringDamper(target: 0, stiffness: 140, dampingRatio: 0.6);
  double _liftPrev = 0;

  // The authored jump: has it left the ground, has it landed yet.
  bool _jumpTookOff = true;
  bool _jumpLanded = true;

  /// How high a jump goes, in design units (a cat springs highest).
  double get _jumpHeight => _profile.jumpHeight;

  /// This species' authored biology. Every per-species decision reads from
  /// here rather than testing `kind` inline, so adding a species is a change to
  /// [SpeciesProfile] and nothing else.
  SpeciesProfile get _profile => SpeciesProfile.of(kind);

  /// This animal's own body and habits, readable from outside.
  ///
  /// The brain already asks itself these questions constantly; a screen that
  /// has to know "does this animal walk to a tap" should ask the same object
  /// rather than re-deriving it from the species name and drifting out of
  /// step with the brain.
  SpeciesProfile get profile => _profile;

  /// Where the user's finger is, in design space relative to the dog's feet,
  /// or null when there is nothing to look at.
  Offset? _lookTarget;
  double _lookHold = 0;

  /// Exertion builds while running and makes the dog pant.
  double _exertion = 0;

  /// The pet's energy, 0..1, as last reported by the caller. Unknown reads as
  /// rested, which is the same rule the rest of the app follows: an absent
  /// number is not a value, so it must not make the animal look exhausted.
  double _energy = 1.0;

  /// The ground speed last frame, for spotting a stop as a change.
  double _lastGroundSpeed = 0;

  /// How many puffs of running dust have been thrown, so successive ones can
  /// alternate between the two hind feet.
  ///
  /// `WD-03`: dust behind a running animal comes off the *stance* foot, once
  /// per stride. Emitting per frame would make a continuous cloud, which is
  /// what a cartoon does; a real animal kicks up puffs in rhythm.
  int _dustPhase = 0;

  /// 0..1 how hard the animal is still sliding after a fast stop.
  double _skid = 0;

  /// 0..1 of a discrete flick of the tail *tip*, 0 when none is happening.
  ///
  /// Not the wag: a wag is a travelling wave along the whole tail, and it says
  /// the animal is pleased. A flick is the last two segments moving once, on
  /// their own, while the rest of the tail stays where it was - which is what
  /// a cat does when it is irritated but not enough to move. Sharing the wag
  /// channel would have made annoyance look like joy.
  double _tailFlick = 0;
  double _tailFlickLeft = 0;
  double _tailFlickDir = 1;

  /// How far a head tilt goes, in radians.
  ///
  /// A tilt is a question, and the size of the question depends on what was
  /// heard: a sound the animal already knows gets a glance, an unknown one
  /// gets the full cant of the head that every dog owner recognises. A single
  /// constant made both into the same shrug.
  double _tiltAmplitude = 0.35;

  bool _panting = false;
  bool _snoring = false;

  DogSkeleton? _skeleton;
  DogSkeleton get skeleton => _skeleton ??= _solve(0);

  /// Sounds requested since the last call.
  List<DogCue> drainCues() {
    if (_cues.isEmpty) return const <DogCue>[];
    final out = List<DogCue>.of(_cues);
    _cues.clear();
    return out;
  }

  // --- Inputs ------------------------------------------------------------------

  void feel(PetEmotion value) {
    // Fear is the one emotion that changes what the body does, not only how it
    // looks. A frightened rabbit backs into the nearest corner and stays
    // there; a frightened dog tucks its tail and looks for a person. Both are
    // real, and neither is a face.
    final wasAfraid = _afraid;
    _afraid = value == PetEmotion.fear;
    if (_afraid && !wasAfraid && _profile.retreatsToCorner) {
      _idlePosture = DogPosture.crouch;
      _idlePostureLeft = 30;
      _action = DogAction.none;
      _actionTime = 0;
    }
    // The settled mood moves through inertia rather than snapping: a pet that
    // was frightened a moment ago still carries it in the face while it
    // recovers, and one that has just become happy arrives there gradually.
    // Fear is the exception, and MoodInertia handles it: dread arrives almost
    // instantly and leaves slowly.
    _moodInertia.want(value);
    // The nasty ones get remembered. Not so the pet holds a grudge - the
    // residue shifts tomorrow's face, it never draws one of its own - but so a
    // bad evening is still faintly visible in the morning.
    //
    // Recorded once per *arrival*, not once per frame. `feel()` is called sixty
    // times a second by the simulation loop, and `remember()` adds weight each
    // call, so an unguarded call here saturated the memory within two frames
    // and every pet in the app would have woken up permanently haunted. The
    // memory is a record of events; an emotion that persists is not an event.
    if (value != _lastFelt) {
      _lastFelt = value;
      _memory.remember(value);
    }
  }

  /// The last emotion handed to `feel`, so a steady mood is not re-recorded
  /// every frame. Distinct from the drawn emotion, which lags through inertia.
  PetEmotion _lastFelt = PetEmotion.calm;

  /// No fidgeting on its own (breathing together, calm corner).
  bool quiet = false;

  /// Whether a sound may fire without the child having asked for it.
  ///
  /// `AT-05`, and distinct from [quiet]: `quiet` stops the pet *deciding* to
  /// wander, which is a motion setting. This is about the two bark sites in
  /// `_chooseIdleAction` that fire on `_rng.nextDouble()` — a noise out of
  /// nowhere, triggered by chance rather than by anything the child did. To a
  /// child with sound sensitivity that is the app causing the incident the app
  /// is meant to prevent, and it is not fixed by any of the sound switches
  /// because those gate *whether* sound plays, not *when* it fires unrequested.
  ///
  /// On by default, because the animal announcing itself is what the app has
  /// always done and it is not a defect in itself. Kids mode turns it off.
  bool spontaneousSounds = true;

  /// Whether the animal may start things by itself.
  ///
  /// The `Work`/`Companion` mode from `PLAN_SCREENSHOTS_AR.md` §2.4, and
  /// deliberately *not* a second [quiet]. The sites it gates are the ones that
  /// begin an interaction the person did not:
  ///
  /// - asking to play (`BH-43`, a pet that brings you something and waits),
  /// - the two chance barks in the idle action draw.
  ///
  /// Everything the person causes still happens, unchanged: a tap, a stroke, a
  /// thrown ball, a spoken word, coming back to the app. A work mode that
  /// stopped the animal answering would be indistinguishable from a broken
  /// app, and the point is a companion that is *quiet*, not one that is *off*.
  /// The greeting on return is deliberately kept: the person did something, and
  /// a pet that ignores you walking in reads as dead rather than as calm.
  ///
  /// Fidgeting is throttled rather than stopped — see [_nextIdleAction] in the
  /// idle tick — because an animal that never moves at all in the corner of a
  /// screen stops reading as alive, and the reason to keep it on screen during
  /// work is that it *is* alive.
  bool initiates = true;

  /// Whether the body may move at all.
  ///
  /// The sensory setting, distinct from [quiet]: `quiet` stops the pet deciding
  /// to wander, and this stops the *drawing* moving — gait, zoomies, the idle
  /// sway, the tail. A person who cannot look past background motion needs the
  /// second one, and a person who wants the pet still but responsive to a tap
  /// needs [quiet] alone.
  ///
  /// Movement the person caused still happens: a tapped pet turns its head and
  /// changes its face. Turning that off too would make the app feel broken
  /// rather than calm.
  ///
  /// `AT-01`: stillness is not only the gait. A stilled animal also stops
  /// fidgeting on its own, breathes at its sleeping rate, and blinks more
  /// slowly — but it does not stop breathing or stop blinking, because an
  /// animal that does neither is a picture, and the premise is that the child
  /// is with something alive.
  bool get stillBody => _stillBody;
  bool _stillBody = false;
  set stillBody(bool value) {
    if (_stillBody == value) return;
    _stillBody = value;
    _rebuildBlink();
  }

  /// Rebuilds the blink table when [stillBody] changes.
  ///
  /// A new schedule rather than a mutated one: [BlinkSchedule] generates its
  /// onsets lazily and caches them, so changing the factor underneath it would
  /// leave already-generated blinks at the old spacing and the change would
  /// only take effect minutes later.
  void _rebuildBlink() {
    _blink = BlinkSchedule(
      period: 3.6 + (_seed % 5) * 0.31,
      duration: 0.12,
      seed: _seed,
      slowFactor: _stillBody ? 2.5 : 1.0,
    );
  }

  /// How much of its own motion the animal is allowed, as a multiplier.
  ///
  /// `AT-03`, and the reason [stillBody] alone is not enough: stillness is not
  /// the only alternative to full motion. Some children tolerate slow movement
  /// and not fast, and a binary switch makes them choose between "too much" and
  /// "none at all" — neither of which is a setting they can live with. The
  /// scale is 0, 0.5 or 1; 0 is the same thing [stillBody] does, expressed as
  /// the bottom of the range rather than as a separate concept.
  ///
  /// Applied where the targets are *set*, not where the springs are stepped:
  /// multiplying a spring's value after the fact would fight the spring, and a
  /// damper that is being corrected every frame rings.
  double motionScale = 1.0;

  /// The scale, floored and clamped so a bad value cannot make the animal
  /// disappear or invert.
  double get _motion => motionScale.clamp(0.0, 1.0);

  /// True when nothing of the animal's own should move.
  bool get _frozen => stillBody || _motion <= 0.0;

  /// The breath rate in Hz used on the last frame, for tests only.
  ///
  /// `AT-01` asserts that a stilled animal keeps breathing; without reading
  /// this there is no way to tell a setting that slows the breath from one that
  /// stops it.
  @visibleForTesting
  double get debugBreathHz => _breathHz;
  double _breathHz = 0.45;

  /// The mean seconds between blinks, for tests only.
  @visibleForTesting
  double get debugBlinkPeriod => _blink.period * _blink.slowFactor;

  /// How open the lids were on the last frame, for tests only.
  @visibleForTesting
  double get debugEyeOpenness => _lastEyeOpen;
  double _lastEyeOpen = 1;

  /// playful, shy, lazy, curious, cheeky, or empty for none.
  String personality = '';

  /// Seconds of dizziness left after the phone was shaken.
  double _dizzy = 0;
  bool get dizzy => _dizzy > 0;

  /// Seconds of dancing left (music in the headphones).
  double _dance = 0;
  bool get dancing => _dance > 0;

  /// The phone was shaken: the dog wobbles, eyes rolling, then shakes it off.
  void makeDizzy({double seconds = 3.5}) {
    _idlePosture = DogPosture.sit;
    _idlePostureLeft = seconds;
    _dizzy = seconds;
    flash(PetEmotion.surprise, seconds: 1.0);
    _cues.add(DogCue.whine);
  }

  /// A rabbit's happy twisting leap.
  void binky() {
    perform(DogAction.jump);
    _binky = 0.6;
    flash(PetEmotion.joy, seconds: 2);
  }

  /// A rabbit thumps a hind foot when something startles it.
  void thump() {
    _idlePosture = DogPosture.crouch;
    _idlePostureLeft = 1.5;
    _cues.add(DogCue.thud);
    flash(PetEmotion.fear, seconds: 1.5);
  }

  /// A happy bark (or two), on command.
  void bark({int times = 2}) {
    for (var i = 0; i < times; i++) {
      _cues.add(DogCue.bark);
    }
    flash(PetEmotion.joy, seconds: 1.5);
  }

  /// Dances on the spot for [seconds] (bobbing, wagging, little hops).
  void dance({double seconds = 8}) {
    _dance = seconds;
    flash(PetEmotion.joy, seconds: seconds);
  }

  /// Settles into [posture] for [seconds] while idle.
  ///
  /// `GR-01`: asking for `DogPosture.lie` gives the *species'* resting shape -
  /// a cat's loaf, a dog's sphinx, a rabbit's flop - because "lie down" means a
  /// different silhouette on each animal. Callers say what they mean (the
  /// animal should settle) and the species decides what that looks like. An
  /// explicit posture is honoured as given.
  void settle(DogPosture posture, {double seconds = 20}) {
    _idlePosture = posture == DogPosture.lie ? _profile.restPosture : posture;
    _idlePostureLeft = seconds;
  }

  /// A burst of running that goes nowhere: the overflow of an animal with more
  /// energy than it knows what to do with.
  ///
  /// Gated on three things, all of them about the animal rather than the
  /// player: a dog (this is a dog thing; a cat's version is a sideways pounce
  /// and a rabbit's is a binky), energy to spare, and a good mood. A tired or
  /// frightened animal does not do this, and offering it a button for it would
  /// make the whole gesture a command.
  ///
  /// Returns whether it started, so a caller can tell "it refused" from "it
  /// did it" instead of assuming.
  bool zoomies({double energy = 1.0}) {
    if (kind != PetKind.dog) return false;
    if (energy < 0.65) return false;
    if (_moodInertia.target == PetEmotion.fear ||
        _moodInertia.target == PetEmotion.sadness) {
      return false;
    }
    if (_pickedUp || _posture == DogPosture.sleep) return false;
    final started = perform(DogAction.zoom);
    if (started) particles.dust(skeleton.hip, count: 5);
    return started;
  }

  void flash(PetEmotion value, {double seconds = 2.0}) {
    _flash = value;
    _flashLeft = seconds;
  }

  /// Starts [action] unless a more important one is running.
  bool perform(DogAction action, {double? seconds}) {
    if (_action != DogAction.none && _priority(action) < _priority(_action)) {
      return false;
    }
    _action = action;
    _actionTime = 0;
    _actionLength = seconds ?? _defaultLength(action);
    switch (action) {
      case DogAction.jump:
        _jumpTookOff = false;
        _jumpLanded = false;
        _cues.add(DogCue.yip);
      case DogAction.shake:
        _cues.add(DogCue.shake);
      case DogAction.yawn:
        _cues.add(DogCue.yawn);
      case DogAction.sniff:
        _cues.add(DogCue.sniff);
      case DogAction.startle:
        _lift.impulse(-120);
        _earNear.impulse(18);
        _earFar.impulse(15);
        flash(PetEmotion.surprise, seconds: 1.2);
      case DogAction.wiggle:
        flash(PetEmotion.joy, seconds: 2.5);
      case DogAction.greet:
        // A cat greets with its tail up and a cheek against whatever is
        // nearest. The cue is the same one it uses for a happy sound.
        _idlePosture = DogPosture.stand;
        _idlePostureLeft = 1.5;
        _cues.add(DogCue.happy);
        flash(PetEmotion.joy, seconds: 2);
      case DogAction.knead:
        // Nothing to hear: kneading is silent, which is part of why it reads
        // as contentment rather than performance.
        _idlePosture = _profile.restPosture;
        _idlePostureLeft = _actionLength + 0.5;
        flash(PetEmotion.calm, seconds: 2);
      case DogAction.stalk:
        // The hunt is silent until the pounce lands.
        _idlePosture = DogPosture.crouch;
        _idlePostureLeft = _actionLength;
      case DogAction.loveBite:
        _cues.add(DogCue.boop);
        flash(PetEmotion.anger, seconds: 0.8);
      case DogAction.watchSomething:
        // Eyes only: the body must not follow, so no posture change at all.
        flash(PetEmotion.calm, seconds: 2);
      case DogAction.boxSit:
      case DogAction.circleSit:
        _idlePosture = DogPosture.sit;
        _idlePostureLeft = _actionLength + 1;
        flash(PetEmotion.calm, seconds: 2);
      case DogAction.runToGreet:
        // The greeting is a bark and a wag, not a posture: the dog stays on
        // its feet because the whole point is that it is moving.
        _cues.add(DogCue.bark);
        flash(PetEmotion.joy, seconds: 3);
      case DogAction.dig:
        // Digging is silent work until the soil starts moving.
        _idlePosture = DogPosture.crouch;
        _idlePostureLeft = _actionLength;
        flash(PetEmotion.joy, seconds: 2);
      case DogAction.carry:
        // Proud, and the tail says so.
        flash(PetEmotion.joy, seconds: 2.5);
      case DogAction.turnBeforeSleep:
        // Nothing to hear: it is a private ritual.
        flash(PetEmotion.calm, seconds: 1.5);
      case DogAction.alarmBark:
        _cues.add(DogCue.bark);
        // The hop backwards: away from whatever it was.
        _lift.impulse(-90);
        _earNear.impulse(16);
        _earFar.impulse(13);
        flash(PetEmotion.surprise, seconds: 1.2);
      case DogAction.leanOn:
        flash(PetEmotion.calm, seconds: 2.5);
      case DogAction.periscope:
        // Silent and still: a rabbit standing up is listening, not announcing.
        _idlePosture = DogPosture.stand;
        _idlePostureLeft = _actionLength;
        flash(PetEmotion.calm, seconds: 1.5);
      case DogAction.washEar:
        _idlePosture = DogPosture.sit;
        _idlePostureLeft = _actionLength;
      case DogAction.gnaw:
        _idlePosture = DogPosture.sit;
        _idlePostureLeft = _actionLength;
      case DogAction.flop:
        // The whole point is that it is sudden and complete: no transition.
        _idlePosture = _profile.restPosture;
        _idlePostureLeft = 25;
        _squash.impulse(1.2);
        _cues.add(DogCue.thud);
        flash(PetEmotion.calm, seconds: 3);
      case DogAction.zoom:
        // A zoomie is a run with no destination, so the posture stays standing
        // and the *body* carries it: the front drops, the spine flattens, and
        // the whole animal is lower than its legs are long. It is not a jump
        // and it is not a walk - it is a dog that cannot contain itself.
        _idlePosture = DogPosture.stand;
        _idlePostureLeft = _actionLength;
        flash(PetEmotion.joy, seconds: _actionLength);
        _cues.add(DogCue.happy);
      default:
        break;
    }
    return true;
  }

  static int _priority(DogAction a) => switch (a) {
        DogAction.eat || DogAction.drink => 3,
        DogAction.startle || DogAction.jump || DogAction.bellyKick => 2,
        DogAction.shake || DogAction.wiggle || DogAction.lick => 2,
        // A warning nip outranks the idle repertoire: it is the answer to
        // something the person just did, not a habit.
        DogAction.loveBite || DogAction.stalk || DogAction.greet => 2,
        // A dog answering a noise, or greeting someone who just arrived,
        // outranks anything it was idly doing.
        DogAction.alarmBark || DogAction.runToGreet => 2,
        // A freeze outranks everything: an animal that has decided not to be
        // seen moving does not finish what it was doing first.
        DogAction.flop => 2,
        // An overflow of energy interrupts a habit but not a reaction: being
        // startled still beats being happy.
        DogAction.zoom => 2,
        _ => 1,
      };

  static double _defaultLength(DogAction a) => switch (a) {
        DogAction.sniff => 2.2,
        DogAction.scratch => 2.4,
        DogAction.yawn => 1.7,
        DogAction.stretch => 2.0,
        DogAction.shake => 1.3,
        DogAction.lookAround => 2.6,
        DogAction.headTilt => 1.4,
        DogAction.chaseTail => 3.2,
        DogAction.eat => 4.0,
        DogAction.drink => 3.2,
        DogAction.jump => 0.8,
        DogAction.wiggle => 1.4,
        DogAction.bellyKick => 1.6,
        DogAction.startle => 0.9,
        DogAction.lick => 1.0,
        DogAction.greet => 2.0,
        DogAction.knead => 3.6,
        DogAction.stalk => 3.4,
        DogAction.loveBite => 0.7,
        DogAction.watchSomething => 4.5,
        DogAction.boxSit => 5.0,
        DogAction.circleSit => 5.0,
        DogAction.runToGreet => 1.6,
        DogAction.dig => 3.0,
        DogAction.carry => 6.0,
        DogAction.turnBeforeSleep => 5.2,
        // Long enough to cross the room and turn twice: a zoomie that ends
        // before the first corner is a stumble.
        DogAction.zoom => 3.5,
        DogAction.alarmBark => 0.8,
        DogAction.leanOn => 5.5,
        DogAction.periscope => 2.8,
        DogAction.washEar => 2.2,
        DogAction.gnaw => 4.5,
        DogAction.flop => 1.4,
        DogAction.none => 0,
      };

  /// The finger is at [local] (design space, feet origin): look at it.
  void lookAt(Offset local, {double hold = 2.5}) {
    _lookTarget = local;
    _lookHold = hold;
  }

  /// A tap on the dog. [local] decides what was touched.
  void tap(Offset local) {
    lookAt(local);
    if (_posture == DogPosture.sleep) {
      // Woken up: grumpy for a second, then a yawn and a stretch.
      flash(PetEmotion.anger, seconds: 1.5);
      perform(DogAction.yawn);
      _idlePosture = null;
      return;
    }
    final head = skeleton.headCenter;
    final onHead = (local - head).distance < 30 * skeleton.headScale;
    _earNear.impulse(-9);
    _earFar.impulse(-7);
    if (onHead) {
      _headTurn.impulse(3);
      _bliss = math.max(_bliss, 1.2);
      perform(DogAction.wiggle);
      particles.hearts(head + const Offset(0, -26), count: 3);
      _cues.add(DogCue.happy);
    } else {
      _lean.impulse(-2.5);
      perform(DogAction.wiggle);
      particles.hearts(local, count: 2);
      _cues.add(DogCue.boop);
    }
  }

  /// A double tap. The animal decides which of three things this one is.
  ///
  /// The plan asked for "three different responses", and the obvious reading -
  /// a rotation through a list - is wrong: a pet that answers tap one with a
  /// jump, tap two with a spin and tap three with a bow is a slot machine, and
  /// the player learns the sequence in ten seconds and stops tapping. What
  /// makes it feel alive is that the *state* picks: a sleepy animal wakes and
  /// jumps, a settled one shows off, a bored one finds something to do. The
  /// response is a readout of how it was feeling, not the next item in a queue.
  void trick() {
    if (_posture == DogPosture.sleep ||
        _moodInertia.target == PetEmotion.sleepy) {
      // Woken by the finger: the trick is that there is no trick.
      tap(skeleton.headCenter);
      return;
    }
    final settled = _moodInertia.target;
    final bored = settled == PetEmotion.boredom ||
        _boredFor > _profile.boredomLimit.inMilliseconds / 1000.0 * 0.6;
    final lively = settled == PetEmotion.joy ||
        settled == PetEmotion.proud ||
        settled == PetEmotion.curious;
    _idlePosture = null;
    if (bored) {
      // Something to do, since nothing was happening. The species' own idea of
      // fun, not a generic jump: a cat gets a box, a dog digs, a rabbit
      // binkies.
      final busy = switch (kind) {
        PetKind.cat => DogAction.boxSit,
        PetKind.dog => DogAction.dig,
        PetKind.bunny => DogAction.dig,
      };
      perform(busy);
      _cues.add(DogCue.happy);
      return;
    }
    if (lively) {
      // Showing off, which is a display rather than an action: sparkles,
      // a jump, and the sound a delighted animal makes.
      perform(DogAction.jump);
      particles.sparkles(skeleton.headCenter, count: 6);
      _cues.add(DogCue.sparkle);
      flash(PetEmotion.proud, seconds: 1.4);
      return;
    }
    // Calm and not bored: a small, polite acknowledgement, because a pet that
    // is doing nothing does not have a trick ready and pretending otherwise
    // is the slot machine again.
    perform(DogAction.headTilt);
    flash(PetEmotion.curious, seconds: 1.2);
    _cues.add(DogCue.happy);
  }

  void strokeStart(Offset local) {
    _stroking = true;
    lookAt(local);
  }

  /// Music started. The bounce is `dance()`; this adds the species' own way of
  /// showing off, which is the difference between a pet that reacts to sound
  /// and a pet that has a favourite song.
  void showOffToMusic() {
    if (_posture == DogPosture.sleep || _action != DogAction.none) return;
    final show = switch (kind) {
      // A cat kneads on whatever it is standing on. Not a dance, exactly, but
      // it is what a cat does when a room feels right.
      PetKind.cat => DogAction.knead,
      // A dog wags from the hips and lets its tongue out.
      PetKind.dog => DogAction.wiggle,
      // A rabbit thumps. It is the only loud thing a rabbit has.
      PetKind.bunny => DogAction.dig,
    };
    // Half the time: an animal that performs on every single song is a music
    // visualiser. The other half it just bounces, which is also a real answer.
    if (_rng.nextDouble() < 0.5) perform(show);
  }

  /// A sound it does not recognise: cant the head further, because the
  /// question is bigger.
  ///
  /// A tilt is the dog's way of asking, and the size of the cant is the size
  /// of the question - that is why every dog owner recognises the full one.
  /// A known sound gets a glance; an unknown one gets this. The two used to be
  /// the same constant, which made curiosity and acknowledgement identical.
  void wonderAboutSomething() {
    _tiltAmplitude = 0.62;
    perform(DogAction.headTilt);
  }

  /// A sound it already knows: a small tilt, because it is only checking.
  void glanceAtSomething() {
    _tiltAmplitude = 0.28;
    perform(DogAction.headTilt);
  }

  /// Flick the tip of the tail once: irritation that does not deserve a whole
  /// gesture.
  ///
  /// A cat's tail-tip flick is its smallest complaint. It is not a wag (which
  /// says the opposite) and not a swish (which is a bigger statement), so it
  /// gets its own channel and its own shape: two segments, once, then nothing.
  /// Returns whether the species has a tail to flick at all.
  bool flickTail() {
    if (!_profile.wagsTail) return false;
    _tailFlickLeft = 0.28;
    _tailFlickDir = -_tailFlickDir;
    return true;
  }

  /// `BH-36`, the honest half of it.
  ///
  /// The plan asked for contagious yawning: the pet yawns because you did.
  /// There is no camera, and a plan item that cannot be measured is a
  /// wish. The measurable version of the same thing is that yawning is
  /// *contagious across the day*: a person checking their phone at one in the
  /// morning is tired, and an animal that shares a room with them yawns too.
  /// The trigger is the hour, not the person, and that is stated plainly
  /// rather than dressed up as empathy detection.
  void lateNightYawn(int hour) {
    if (hour < 22 && hour > 4) return;
    if (_posture == DogPosture.sleep) return;
    perform(DogAction.yawn);
    // A yawn that is not followed by settling is just a face. At this hour the
    // animal means it.
    _idlePosture = _profile.restPosture;
    _idlePostureLeft = 90;
  }

  /// The hand moves along the dog. Belly rubs on a lying dog make it kick.
  void strokeMove(Offset local, Offset delta) {
    _stroking = true;
    // Past the species' patience a hand stops being affection. The animal is
    // not angry - it has simply had enough, which is what makes it read as an
    // animal rather than a machine that accepts input forever.
    if (_touchFor * 1000 < _profile.touchTolerance.inMilliseconds) {
      _bliss = math.min(2.5, _bliss + delta.distance * _profile.strokeGain);
    }
    _lean.impulse(-delta.dx.sign * 0.4);
    _lookHold = 0;
    if ((isResting || _posture == DogPosture.sleep) &&
        local.dy > skeleton.hip.dy - 6 &&
        _rng.nextDouble() < 0.04) {
      perform(DogAction.bellyKick);
    }
    if (_bliss > 0.6 && _rng.nextDouble() < 0.06) {
      particles.hearts(local, count: 1);
    }
  }

  void strokeEnd() {
    _stroking = false;
    // A hand that has just left is the one moment a slow blink is *offered* by
    // the animal rather than merely possible. It is the domestic signal for
    // "I trust you and I am not going to watch you": a dog or cat that has
    // enjoyed being touched blinks slowly at the hand as it withdraws. The
    // brain offers here rather than the screen, because the screen does not
    // know whether the pet actually enjoyed it - `offerSlowBlink` checks.
    //
    // Not after `_hadEnough`: an animal that has just asked to be left alone
    // and then blinks fondly at the departing hand is sending two opposite
    // signals in the same second, which is the one thing this signal is for.
    if (_bliss > 0.4 && !_hadEnough) offerSlowBlink();
    _touchFor = 0;
    _hadEnough = false;
  }

  /// A fast swipe across the dog.
  void flick(double direction) {
    perform(DogAction.startle);
    _lean.impulse(direction * 6);
    _cues.add(DogCue.yip);
  }

  void pickUp() {
    _pickedUp = true;
    _idlePosture = null;
    _action = DogAction.none;
    flash(PetEmotion.surprise, seconds: 0.8);
  }

  /// Let go at [height] design units above the ground; the stage animates the
  /// fall and calls [land].
  void drop() {
    _pickedUp = false;
  }

  void land(double impactSpeed) {
    _squash.impulse((impactSpeed * 0.004).clamp(0.0, 4.0));
    _cues.add(DogCue.thud);
    flash(PetEmotion.joy, seconds: 1.0);
    // `WD-03`: the floor reacts. Only a real drop throws dust - being set down
    // gently is not an impact, and a puff for it would say the animal was
    // dropped when it was placed.
    if (impactSpeed > 260) {
      final feet = _skeleton?.backNear.paw ?? Offset.zero;
      particles.impact(feet, count: (impactSpeed / 180).clamp(4, 10).round());
    }
  }

  /// Something happened to the pet in the simulation; show it.
  void react(String action) {
    _idlePosture = null;
    switch (action) {
      case 'feed':
        perform(DogAction.eat);
      case 'drink':
        perform(DogAction.drink);
      case 'clean':
        perform(DogAction.shake);
        particles.droplets(skeleton.shoulder, count: 14);
      case 'play':
        switch (kind) {
          case PetKind.cat:
            // Crouch, wiggle the rear, pounce.
            _idlePosture = DogPosture.crouch;
            _idlePostureLeft = 0.9;
            perform(DogAction.jump, seconds: 1.2);
          case PetKind.bunny:
            binky();
          case PetKind.dog:
            _idlePosture = DogPosture.bow;
            _idlePostureLeft = 1.2;
            _cues.add(DogCue.bark);
        }
        flash(PetEmotion.joy, seconds: 3);
      case 'pet':
      case 'stroke':
        _bliss = math.max(_bliss, 2);
        particles.hearts(skeleton.headCenter + const Offset(0, -24), count: 4);
        _cues.add(DogCue.happy);
      case 'sleep':
        _idlePosture = _profile.restPosture;
        _idlePostureLeft = 1.5;
      case 'refuse':
        perform(DogAction.headTilt);
        _cues.add(DogCue.whine);
      case 'evolved':
        perform(DogAction.jump);
        particles.sparkles(skeleton.headCenter, count: 16);
        _cues.add(DogCue.sparkle);
    }
  }

  // --- Simulation ----------------------------------------------------------------

  /// Advances the dog by [dt] seconds.
  ///
  /// [speed] is the horizontal ground speed in design units per second
  /// (signed: positive is toward +x of the screen), [depthSpeed] the speed
  /// toward or away from the viewer, used only to keep the legs walking.
  ///
  /// [energy] is the pet's 0..1 energy if the caller has it, null if not. It
  /// only changes how fast the animal breathes: a rested pet breathes slowly
  /// and a spent one visibly harder, which is the cheapest life there is.
  void step(
    double dt, {
    required BehaviorType behavior,
    double speed = 0,
    double depthSpeed = 0,
    double? energy,
  }) {
    if (dt <= 0) return;
    dt = math.min(dt, 0.05);
    _time += dt;
    _behavior = behavior;
    if (energy != null) _energy = energy.clamp(0.0, 1.0);
    final wasOnBed = _bed.target > 0.5;
    _bed.target = _posture == DogPosture.sleep ? 1 : 0;
    _bed.step(dt);
    // Getting onto the bed is a hop, not a slide: the cushion is a raised
    // surface, and an animal does not levitate onto it. Detected as a change
    // of intent rather than of the spring's value, so the impulse fires once
    // on the way up and once on the way down instead of every frame.
    final onBed = _bed.target > 0.5;
    if (onBed != wasOnBed) {
      _lift.impulse(onBed ? -70 : -34);
    }
    // The tail flick is a single stroke: it rises fast and falls away, and it
    // must not loop, or the animal is drumming rather than complaining.
    if (_tailFlickLeft > 0) {
      _tailFlickLeft = math.max(0, _tailFlickLeft - dt);
      final t = 1 - _tailFlickLeft / 0.28;
      _tailFlick = math.sin(t * math.pi);
    } else {
      _tailFlick = 0;
    }
    _flashLeft = math.max(0, _flashLeft - dt);
    _moodInertia.step(dt);
    // Residue fades on simulated time, all the time, not only when the app is
    // away. Without this the memory was write-only: a pet that lived through a
    // fright stayed quietly haunted for the life of the process.
    _memory.decay(dt / 3600);
    _tell.step(dt);
    _slowBlink.step(dt);
    // A slow blink is offered on its own schedule, not on the player's, and
    // only by species that use it. It is checked here so every caller of
    // `step` gets the behaviour without having to remember it.
    if (_profile.slowBlinks &&
        !_slowBlink.active &&
        _posture != DogPosture.sleep &&
        _behavior == BehaviorType.idle &&
        _moodInertia.target != PetEmotion.fear &&
        _moodInertia.target != PetEmotion.anger &&
        _blinkRng.nextDouble() < dt * 0.06) {
      _slowBlink.offer();
    }
    if (_binky > 0) _binky = math.max(0, _binky - dt);
    if (_dizzy > 0) {
      _dizzy = math.max(0, _dizzy - dt);
      if (_dizzy == 0) perform(DogAction.shake);
    }
    if (_dance > 0) {
      _dance = math.max(0, _dance - dt);
      // A little hop on every other beat.
      if (_action == DogAction.none &&
          (_time * 2.2).floor() % 4 == 0 &&
          ((_time - dt) * 2.2).floor() % 4 == 3) {
        perform(DogAction.jump);
      }
    }
    _bliss = math.max(0, _bliss - dt * (_stroking ? 0.2 : 0.8));
    // The sniff bout runs on the brain's own clock, not on the idle tick: a
    // dog reading a new room keeps reading it even while it is walking.
    if (_sniffBoutLeft > 0) _sniffBoutLeft = math.max(0, _sniffBoutLeft - dt);
    // So does a freeze. While it lasts the animal does nothing at all, which
    // is the behaviour - not an animation of stillness on top of the usual
    // fidgeting.
    if (_freezeLeft > 0) _freezeLeft = math.max(0, _freezeLeft - dt);
    _updatePatience(dt);
    _lookHold = math.max(0, _lookHold - dt);
    if (_lookHold == 0) _lookTarget = null;
    particles.step(dt);

    if (speed.abs() > 6) _facing = speed.sign;
    // Turning round is a motion, not a flip: the drawn facing swings through
    // the front while the head looks at the viewer on the way.
    _turn.target = _facing;
    _turn.step(dt);

    _advanceAction(dt);
    _choosePosture(dt);
    _updateGait(dt, speed, depthSpeed);
    _updateSounds(dt, speed);
    // Drool hangs off the jaw while the dog is wound up, whatever it is doing
    // - running, greeting, waiting for food. It is an autonomic response, not
    // an action, so it must not live inside one.
    if (drooling && _cycleCrossed(dt, 1.9)) {
      particles.drool(skeleton.headCenter + const Offset(10, 16));
    }
    _skeleton = _solve(dt);
  }

  /// Runs the two patience clocks: how long a hand has been on the animal, and
  /// how long the animal has had nothing to do.
  ///
  /// Both are one-way in the moment and reset on the event that ends them, and
  /// both fire exactly once, so a long boring afternoon produces one yawn and
  /// one nap rather than a cue every frame.
  void _updatePatience(double dt) {
    // Being touched: only a hand that is actually moving counts, and the clock
    // resets the moment it lifts.
    if (_stroking) {
      _touchFor += dt;
      if (!_hadEnough &&
          _touchFor * 1000 > _profile.touchTolerance.inMilliseconds) {
        _hadEnough = true;
        // It has had enough. Not angry - politely done. How politely is the
        // species' business: a cat turns and puts a soft mouth on your hand,
        // which is a warning and not a bite, and everything after that is the
        // same for all three.
        if (_profile.nipsWhenOverTouched) {
          perform(DogAction.loveBite);
        } else {
          // A dog does not nip, but it is not silent either: the tail tip goes
          // once, which is the smallest complaint available to an animal with
          // no other vocabulary. Same moment, species-appropriate gesture.
          if (!flickTail()) flash(PetEmotion.calm, seconds: 1.5);
        }
      }
      // Having had enough lasts as long as the hand does. Letting the posture
      // time out after six seconds put the animal back where it started while
      // it was still being petted, which reads as a machine that forgot.
      if (_hadEnough) {
        _idlePosture = _profile.overTouchedPosture;
        _idlePostureLeft = math.max(_idlePostureLeft, 1.0);
      }
    }

    // Boredom: only *outside* attention postpones it. The animal's own idle
    // fidgets must not count, or a species whose repertoire happens to flash a
    // mood (a dog's wiggle flashes joy) would reset its own clock every few
    // seconds and never be bored at all - which is exactly what happened here
    // before this was narrowed to external stimulation.
    final stimulated = _stroking ||
        _pickedUp ||
        _behavior != BehaviorType.idle ||
        _dance > 0 ||
        _binky > 0;
    if (stimulated) {
      _boredFor = 0;
      _boredomNoted = false;
      // Something happened, so next time nothing happens it may ask again.
      // This is what keeps it from being a nag: the animal earns a new
      // request by being played with, not by waiting longer.
      _askedToPlay = false;
    } else {
      _boredFor += dt;
      final limit = _profile.boredomLimit.inMilliseconds / 1000.0;
      if (!_boredomNoted && _boredFor >= limit) {
        _boredomNoted = true;
        if (_posture != DogPosture.sleep) {
          // Patience ran out. How an animal gives up is the species' business:
          // a cat lies down and stops caring, a dog sits up and keeps hoping,
          // a rabbit goes still. None of them is put to sleep here - sleep is
          // the behaviour engine's decision, and a brain that hijacked it
          // would fight the engine every frame.
          _idlePosture = _profile.boredPosture;
          _idlePostureLeft = 45;
        }
      }
    }

    // The safety clock. Anything that could be a threat resets it: a hand, a
    // sudden noise, being lifted, being asked to move. What is left is an
    // animal that has had a quiet minute, which is the only state in which a
    // purr means anything.
    //
    // The animal's *own* fidgets must not reset this, exactly as they must not
    // reset boredom: a cat that grooms itself is still safe, and a purr that
    // restarted every eleven seconds would never happen at all.
    // The safety clock reads the *settled* mood rather than the drawn one.
    // Fear now arrives through an inertia window, and during that window the
    // face is still showing the old mood - but the animal is already afraid,
    // and a purr that started because the face had not caught up yet would be
    // the exact failure this whole signal exists to avoid.
    final settled = _moodInertia.target;
    final undisturbed = !_stroking &&
        !_pickedUp &&
        _behavior == BehaviorType.idle &&
        settled != PetEmotion.fear &&
        settled != PetEmotion.surprise;
    _settledFor = undisturbed ? _settledFor + dt : 0;

    final purrAfter = _profile.purrAfterSettling.inMilliseconds / 1000.0;
    final shouldPurr = purrAfter > 0 &&
        _settledFor >= purrAfter &&
        _posture != DogPosture.sleep &&
        !_panting;
    if (shouldPurr != _purring) {
      _purring = shouldPurr;
      _cues.add(shouldPurr ? DogCue.purrOn : DogCue.purrOff);
    }
    // `AU-05`: the purr's *strength*, not just its existence. It rises over the
    // first several seconds of being settled and rises again with stroking, so
    // the sound swells when the animal relaxes instead of switching on at a
    // fixed volume. Capped below 1: a purr at full scale is a motor.
    final target = shouldPurr
        ? (0.35 +
                (0.35 * (_settledFor / (purrAfter + 8.0)).clamp(0.0, 1.0)) +
                (0.30 * (_bliss / 1.2).clamp(0.0, 1.0)))
            .clamp(0.0, 1.0)
        : 0.0;
    // Eased, because a purr does not change volume in a frame.
    _purrLevel += (target - _purrLevel) * (1 - math.exp(-dt * 1.6));
  }

  void _advanceAction(double dt) {
    // A frozen animal does not act. It is the one state in which the whole
    // repertoire is suspended, so it has to be checked before anything else -
    // including before the idle clock, which would otherwise start a fidget
    // in the middle of the freeze.
    if (_freezeLeft > 0) return;
    if (_action != DogAction.none) {
      _actionTime += dt;
      if (_action == DogAction.eat && _cycleCrossed(dt, 2.6)) {
        _cues.add(DogCue.crunch);
        particles.crumbs(skeleton.headCenter + const Offset(14, 14), count: 2);
      }
      if (_action == DogAction.drink && _cycleCrossed(dt, 3.4)) {
        _cues.add(DogCue.lap);
      }
      if (_action == DogAction.shake && _rng.nextDouble() < 0.5) {
        particles.droplets(skeleton.shoulder + const Offset(-20, -10),
            count: 1);
      }
      if (_action == DogAction.dig && _cycleCrossed(dt, 5.0)) {
        // Soil comes out from under the chest, thrown behind the animal.
        particles.dust(
          skeleton.shoulder + const Offset(-6, -2),
          count: 2,
          back: -_facing,
        );
      }
      if (_action == DogAction.carry && _cycleCrossed(dt, 4.0)) {
        _cues.add(DogCue.happy);
      }
      if (_action == DogAction.gnaw && _cycleCrossed(dt, 3.2)) {
        // Small pale flecks: chewed card, not soil.
        particles.crumbs(skeleton.headCenter + const Offset(12, 12), count: 1);
      }
      if (_actionTime >= _actionLength) {
        final finished = _action;
        _action = DogAction.none;
        _actionTime = 0;
        // Grooming is a bout, not a lick: the animal goes straight back to it
        // until the bout is spent. A cat spends up to half its waking life
        // here, which is either five licks in a row or a fact wrongly modelled.
        if (finished == DogAction.lick && _lickLeft > 0) {
          _lickLeft--;
          perform(DogAction.lick, seconds: 0.7 + _rng.nextDouble() * 0.3);
        }
      }
      return;
    }
    // Only an idle dog fidgets on its own.
    //
    // `AT-01`: a stilled animal does not fidget either. Freezing only the gait
    // left the pet sniffing, licking and wriggling on its own timer — which is
    // exactly the "it never stops moving" complaint this setting exists to
    // answer, and it would have shipped as a switch that appeared to work.
    final idle =
        _behavior == BehaviorType.idle && !_pickedUp && !quiet && !_frozen;
    if (!idle) {
      _nextIdleAction = math.max(_nextIdleAction, 2.5);
      return;
    }
    _nextIdleAction -= dt;
    if (_nextIdleAction > 0) return;
    // A dog that has just arrived somewhere sniffs before it does anything
    // else. The bout is not decoration: it is why a dog sent to a new place is
    // not immediately distractible, so it holds the repertoire back.
    if (_sniffBoutLeft > 0) {
      if (_action == DogAction.none) perform(DogAction.sniff, seconds: 1.2);
      _nextIdleAction = 0.1;
      return;
    }
    // Character shows in the little things: how often it fidgets, how often
    // it settles down, and what it does when it is bored. The species decides
    // which actions exist at all; the personality decides how much it reaches
    // for each - so a lazy cat grooms and yawns while a cheeky cat prowls.
    final plan = _profile.idlePlan(personality);
    // Work mode stretches the gap between fidgets to three times its usual
    // length rather than stopping them. Stopping them makes the animal read as
    // a picture, and the reason to keep it on screen while working is that it
    // is alive; three times the gap is the difference between "it keeps moving"
    // and "it is here".
    _nextIdleAction =
        (4 + _rng.nextDouble() * 7) * plan.pace * (initiates ? 1.0 : 3.0);

    final mood = emotion;
    // Coming back to a pet is an event, not a coincidence. Each species says
    // "you're back" in its own language rather than waiting for a random draw
    // to produce something that happens to look like a welcome. Checked before
    // the settle roll, or the animal would often lie down instead of noticing.
    if (_petWantsGreeting) {
      _petWantsGreeting = false;
      // The tell: a pet that was sad, frightened or lonely before you came
      // back does not stop being any of those things because you walked in.
      // It greets you *anyway* - and for four tenths of a second, before the
      // greeting lands, the real feeling shows. That is the whole point of the
      // mask: the animal is not lying, it is being glad to see you on top of
      // being unhappy, and the small face is the honest half.
      final trueState = _moodInertia.target;
      if (trueState == PetEmotion.sadness ||
          trueState == PetEmotion.fear ||
          trueState == PetEmotion.boredom ||
          trueState == PetEmotion.sleepy) {
        _tell.note(trueState);
      }
      switch (kind) {
        case PetKind.cat:
          perform(DogAction.greet);
        case PetKind.dog:
          // A dog does not wag from where it stands: it comes to you. The
          // action is the whole body, and the run is the engine's job - the
          // brain only has to mean it.
          perform(DogAction.runToGreet);
        case PetKind.bunny:
          binky();
      }
      return;
    }
    // Leaning is not a fidget: it is what a dog does when a person is within
    // reach and it has decided that person is safe. Offered before the settle
    // roll, because a dog that leans has already chosen to stay put.
    if (_profile.leansOnPeople &&
        _personNearby &&
        _action == DogAction.none &&
        _idlePosture == null &&
        _rng.nextDouble() < 0.5) {
      perform(DogAction.leanOn);
      return;
    }
    if (_idlePosture == null && _rng.nextDouble() < plan.settleChance) {
      // Settle down for a while.
      _idlePosture = _rng.nextDouble() < plan.lieChance
          ? _profile.restPosture
          : DogPosture.sit;
      _idlePostureLeft = (8 + _rng.nextDouble() * 14) * plan.restLength;
      return;
    }
    // `BH-43`: the animal asks to play. Every other route into play in this app
    // starts with the player - a button, a thrown ball, a double tap. An animal
    // that only ever plays when invited is a toy. The condition is deliberately
    // narrow: it has to already be in a good mood, it has to have had nothing
    // happen for a while, and it has to be the sort of animal that asks. Then
    // it picks the thing it does when it wants you, which is species-specific
    // and unmistakable - a dog brings something, a cat winds around your legs,
    // a rabbit binkies in your direction.
    if (_profile.asksToPlay &&
        initiates &&
        !_askedToPlay &&
        _action == DogAction.none &&
        _idlePosture == null &&
        _boredFor > _profile.boredomLimit.inMilliseconds / 1000.0 * 0.5 &&
        (mood == PetEmotion.content ||
            mood == PetEmotion.calm ||
            mood == PetEmotion.joy) &&
        _rng.nextDouble() < 0.22) {
      // Once per boredom episode. A pet that asked every eleven seconds is
      // nagging, and the one thing this must not become is a notification.
      _askedToPlay = true;
      perform(switch (kind) {
        PetKind.cat => DogAction.greet,
        PetKind.dog => DogAction.carry,
        PetKind.bunny => DogAction.periscope,
      });
      _cues.add(DogCue.happy);
      return;
    }
    // A rabbit thumps when frightened and binkies when it is happy, whatever
    // its personality: those are reflexes, not habits.
    if (kind == PetKind.bunny) {
      final r = _rng.nextDouble();
      if (mood == PetEmotion.fear && r < 0.4) {
        thump();
        return;
      }
      if (mood == PetEmotion.joy && r < 0.25) {
        binky();
        return;
      }
    }
    final choice = plan.pick(_rng.nextDouble());
    if (choice == null) return;
    // A lying animal cannot chase its own tail or stretch its legs out.
    if (isRestingIntent &&
        (choice == DogAction.chaseTail || choice == DogAction.stretch)) {
      return;
    }
    // Kneading only happens on a bed it means to stay on: it is a statement
    // about where the cat is sleeping, so it must not fire while standing in
    // the middle of the room.
    if (choice == DogAction.knead && _idlePosture == null) {
      _idlePosture = _profile.restPosture;
      _idlePostureLeft = 12 + _rng.nextDouble() * 10;
    }
    // A grooming bout: the action is one lick, the bout is several.
    if (choice == DogAction.lick) {
      _lickLeft = _profile.groomBout - 1;
    }
    // Cat and rabbit habits that are not simple idle actions.
    if (kind == PetKind.cat &&
        _idlePosture == null &&
        _rng.nextDouble() < 0.3) {
      _idlePosture =
          _rng.nextDouble() < 0.55 ? _profile.restPosture : DogPosture.sit;
      _idlePostureLeft = 10 + _rng.nextDouble() * 20;
      return;
    }
    if (kind == PetKind.cat && choice == DogAction.chaseTail) {
      // A cat pounces instead of chasing its tail in circles. Not the full
      // hunt - that has its own action - but the crouch is the same shape.
      _idlePosture = DogPosture.crouch;
      _idlePostureLeft = 0.9;
    }
    if (personality == 'cheeky' &&
        choice == DogAction.wiggle &&
        _rng.nextDouble() < 0.5 &&
        // `AT-05`: a bark nobody asked for. Cheeky announcing itself is
        // charming to an adult and is a sudden noise out of nowhere to a child
        // with sound sensitivity — the app causing the incident it is meant to
        // prevent. Gated on `spontaneousSounds` rather than `quiet`, because
        // `quiet` is set by the breathing and story screens and not by the home
        // screen, where this actually fires. Also gated on `initiates`: a work
        // mode that still barked at random would be the same interruption with
        // a different name.
        spontaneousSounds &&
        initiates) {
      // Cheek announces itself.
      _cues.add(DogCue.bark);
    }
    if (kind == PetKind.dog &&
        choice == DogAction.chaseTail &&
        _rng.nextDouble() < 0.2 &&
        // Same gate, same reason.
        spontaneousSounds &&
        initiates) {
      _cues.add(DogCue.bark);
    }
    perform(choice);
  }

  /// True once per [hz] beat while an action runs.
  bool _cycleCrossed(double dt, double hz) {
    final before = ((_actionTime - dt) * hz).floor();
    final after = (_actionTime * hz).floor();
    return after > before;
  }

  void _choosePosture(double dt) {
    if (_idlePosture != null) {
      _idlePostureLeft -= dt;
      final keep = _behavior == BehaviorType.idle ||
          (_idlePosture == DogPosture.bow && _idlePostureLeft > 0);
      if (_idlePostureLeft <= 0 || !keep) _idlePosture = null;
    }
    // Three turns before lying down. The turns are not a flourish to add after
    // the fact: they happen *instead of* the lying down, so the animal must not
    // reach the sleeping posture until they are spent. Doing it the other way
    // round - lie down, then turn - would be a dog doing its own ritual
    // backwards, which is exactly the kind of detail that reads as wrong
    // without anyone being able to say why.
    if (_behavior == BehaviorType.sleeping &&
        _profile.circlesBeforeSleep &&
        !_turnedBeforeSleep) {
      if (_action == DogAction.turnBeforeSleep) {
        // Mid-ritual: still on its feet, and it stays there until the action
        // finishes. One action, three sways - not three actions, which would
        // mean three separate decisions to turn.
        _applyPosture(DogPosture.stand, dt);
        return;
      }
      _turnedBeforeSleep = true;
      perform(DogAction.turnBeforeSleep);
      _applyPosture(DogPosture.stand, dt);
      return;
    }
    if (_behavior != BehaviorType.sleeping) {
      // Up again: the next sleep owes its ritual afresh.
      _turnedBeforeSleep = false;
    }
    final posture = _pickedUp
        ? DogPosture.dangle
        : switch (_behavior) {
            BehaviorType.sleeping => DogPosture.sleep,
            BehaviorType.hiding => DogPosture.crouch,
            BehaviorType.begging => DogPosture.beg,
            BehaviorType.eating => DogPosture.stand,
            _ => _action == DogAction.stretch
                ? DogPosture.bow
                : _action == DogAction.bellyKick
                    ? DogPosture.lie
                    : (_idlePosture ?? DogPosture.stand),
          };
    _applyPosture(posture, dt);
  }

  void _applyPosture(DogPosture posture, double dt) {
    if (posture != _posture) {
      if (posture == DogPosture.sleep) _cues.add(DogCue.snoreOn);
      if (_posture == DogPosture.sleep) _cues.add(DogCue.snoreOff);
      _posture = posture;
    }
    // `GR-01`: a species only carries its *own* resting shape - a cat has no
    // sphinx, a dog has no loaf - so a posture the table does not have falls
    // back to the generic lie rather than throwing. Asking a cat to sphinx is a
    // meaningless request, not a crash.
    final targets = (_table[posture] ?? _table[DogPosture.lie]!)._fields;
    final quick = posture == DogPosture.dangle || _action == DogAction.jump;
    for (var i = 0; i < _post.length; i++) {
      _post[i]
        ..target = targets[i]
        ..stiffness = quick ? 160 : 55;
      _post[i].step(dt);
    }
  }

  void _updateGait(double dt, double speed, double depthSpeed) {
    final ground = math.sqrt(speed * speed + depthSpeed * depthSpeed * 0.5);
    final standing = _posture == DogPosture.stand && !_pickedUp;

    // The sensory setting: with the body stilled, the gait phase stops
    // advancing even if the caller says the animal is moving. Freezing the
    // phase rather than the position is deliberate — a pet whose feet stopped
    // while its body slid forward reads as a bug, so the whole gait (phase,
    // dust, skid) goes quiet together.
    //
    // `_frozen` folds in the motion scale: 0 on the slider is the same thing
    // the binary switch did, so there is one code path rather than two that
    // could disagree about what "no motion" means.
    if (_frozen) {
      _gaitAmount.target = 0;
      _gaitAmount.step(dt);
      _skid = 0;
      _lastGroundSpeed = 0;
      return;
    }

    // A skid is a fast stop, not a fast turn: the animal was running and is
    // now not. Read from the *drop* in speed rather than from any one frame's
    // value, because the same speed means running or stopping depending only
    // on what came before it.
    final slowed = _lastGroundSpeed - ground;
    if (slowed > 90 && _lastGroundSpeed > 110 && standing) {
      _skid = 1.0;
      particles.dust(skeleton.hip, count: 3);
    }
    _lastGroundSpeed = ground;
    _skid = math.max(0, _skid - dt * 2.6);

    _gait = _profile.gaitFor(ground);
    // `AT-03`: the scale is applied to the gait *amount* and the phase rate,
    // not to the animal's position. A half-speed gait is a slower walk; a
    // half-speed position would be a bug that looks like lag. The feet still
    // move in step with the body because both are scaled by the same number.
    _gaitAmount.target = standing ? (ground / 25).clamp(0.0, 1.0) * _motion : 0;
    _gaitAmount.step(dt);
    final phaseBefore = _gaitPhase;
    if (standing && ground > 1) {
      // Planted feet: phase rate = speed * duty / stride, so a stance foot
      // moves back exactly as fast as the body moves forward.
      _gaitPhase += ground * _gait.duty / _gait.stride * _motion * dt;
    }

    // `WD-03`: dust behind a running animal, kicked up once per stride from the
    // planted hind foot. It needs real speed — dust behind a walk would read as
    // a broken floor. One stride is one whole turn of `_gaitPhase`, so the
    // crossing of an integer is the step, and the paws never emit per frame.
    if (standing && ground > 150 && _gaitPhase.floor() != phaseBefore.floor()) {
      _dustPhase++;
      // Alternating hind feet, so the puffs are not in a straight line.
      final side = _dustPhase.isEven ? 1.0 : -1.0;
      particles.dust(
        skeleton.hip + Offset(-16 * _facing, 2),
        count: 2,
        back: -_facing,
        spread: side,
      );
    }
    _exertion = (_exertion +
            dt *
                (ground > 120
                    ? 0.25
                    : ground > 50
                        ? 0.04
                        : -0.08))
        .clamp(0.0, 1.0);
  }

  void _updateSounds(double dt, double speed) {
    // Only a species that pants should ever reach for the pant cue: a cat in
    // the same exertion state is silent, and playing panting audio over a cat
    // was one of the ways the three animals blurred into one.
    final shouldPant = _profile.pants &&
        (_exertion > 0.45 ||
            (_behavior == BehaviorType.playing && _exertion > 0.2));
    if (shouldPant != _panting) {
      _panting = shouldPant;
      _cues.add(shouldPant ? DogCue.pantOn : DogCue.pantOff);
    }
    final shouldSnore = _posture == DogPosture.sleep;
    if (shouldSnore != _snoring) {
      _snoring = shouldSnore;
      if (shouldSnore && _time > 0.5) particles.zzz(skeleton.headCenter);
    }
    if (_snoring && (_time * 0.4).floor() != ((_time - dt) * 0.4).floor()) {
      particles.zzz(skeleton.headCenter + const Offset(8, -18));
    }
  }

  // --- Solve -------------------------------------------------------------------

  double _p(int field) => _post[field].value;

  DogSkeleton _solve(double dt) {
    final mood = emotion;
    // The residue of a bad day shifts the face without changing the mood. It
    // only moves *negative* channels toward the worse version - a pet that had
    // a bad night does not smile less, it smiles the same behind ears that are
    // a little lower. That asymmetry is what makes it read as a memory rather
    // than a mood.
    final residue = _memory.total;
    final residueEmotion = _memory.dominant;
    var face = mood.face;
    if (residue > 0.02 && residueEmotion != null && mood != residueEmotion) {
      final bad = residueEmotion.face;
      face = PetFace(
        brow: face.brow + (bad.brow - face.brow) * residue * 0.4,
        mouthCurve: face.mouthCurve +
            (bad.mouthCurve - face.mouthCurve) * residue * 0.25,
        mouthOpen: face.mouthOpen,
        eyeWide: face.eyeWide + (bad.eyeWide - face.eyeWide) * residue * 0.3,
        tremble: math.max(face.tremble, bad.tremble * residue * 0.5),
        earAngle:
            face.earAngle + (bad.earAngle - face.earAngle) * residue * 0.5,
        earSpread:
            face.earSpread + (bad.earSpread - face.earSpread) * residue * 0.4,
        pupil: face.pupil,
        whisker: face.whisker + (bad.whisker - face.whisker) * residue * 0.3,
      );
    }
    final carriage = mood.carriage;
    final gaitAmp = _gaitAmount.value;
    final g = _gait;

    // Action envelope: 0 at the ends, 1 at the peak.
    final actionProgress =
        _actionLength > 0 ? (_actionTime / _actionLength).clamp(0.0, 1.0) : 0.0;
    final envelope = math.sin(math.pi * actionProgress);
    double act(DogAction a) => _action == a ? envelope : 0.0;

    // Body bob from the gait (twice per cycle for walk/trot). A rabbit rises
    // once per hop: up while the hind feet are off the ground.
    final bobWave = _profile.bobsOncePerStride
        ? math.max(
            0.0, math.sin(math.pi * 2 * ((_gaitPhase - g.duty * 0.5) % 1.0)))
        : math.cos(_gaitPhase * math.pi * 4);
    final bob = gaitAmp * g.bob * bobWave;
    final gallopFlex = _profile.spineFlex(g, _gaitPhase, gaitAmp);

    // Breathing: faster when panting, slow and deep asleep.
    //
    // Energy sets the floor: a rested animal breathes at 0.45 Hz, a spent one
    // at 0.75, because a body that has been running keeps working after it
    // stops. Panting still overrides both - an open mouth is a different
    // mechanism, not a faster nose.
    //
    // `AT-01`: a stilled animal breathes at the same 0.25 Hz it breathes at in
    // its sleep, because that is the one motion stillness must not remove. An
    // animal with no breath at all is a picture, and the whole premise is that
    // the child is with something alive.
    final breathHz = _frozen
        ? 0.25
        : _posture == DogPosture.sleep
            ? 0.25
            : _panting
                ? 2.6
                : 0.45 + (1 - _energy) * 0.30;
    _breathHz = breathHz;
    final breath = math.sin(_time * math.pi * 2 * breathHz);

    // Jump/lift and landing squash.
    _lift.step(dt);
    _squash.step(dt);
    if (_liftPrev < -6 && _lift.value >= -6) {
      _squash.impulse(_lift.velocity.abs() * 0.006);
      _cues.add(DogCue.thud);
    }
    _liftPrev = _lift.value;

    // An authored jump, timed on the action: gather into a crouch, spring
    // up in an arc (nose up rising, nose down falling, front paws tucked,
    // hind legs trailing then drawn in), and land into a squash.
    var jumpH = 0.0;
    var crouch = 0.0;
    var pitch = 0.0;
    var tuck = 0.0;
    var airU = 0.0;
    if (_action == DogAction.jump && _actionLength > 0) {
      const takeoff = 0.22, touchdown = 0.8;
      final t = (_actionTime / _actionLength).clamp(0.0, 1.0);
      if (t < takeoff) {
        crouch = math.sin(t / takeoff * math.pi / 2);
      } else if (t < touchdown) {
        final u = (t - takeoff) / (touchdown - takeoff);
        airU = u;
        jumpH = _jumpHeight * 4 * u * (1 - u);
        pitch = math.cos(math.pi * u);
        tuck = math.sin(math.pi * u);
        crouch = math.max(0.0, 1 - u * 5);
        if (!_jumpTookOff) {
          _jumpTookOff = true;
          // The ears lag behind the spring upward.
          _earNear.impulse(16);
          _earFar.impulse(14);
        }
      } else {
        if (!_jumpLanded) {
          _jumpLanded = true;
          _squash.impulse(1.6);
          _earNear.impulse(-10);
          _earFar.impulse(-9);
          _cues.add(DogCue.thud);
        }
      }
    }
    final lift = math.min(0.0, _lift.value) - jumpH;

    // Shake-off and chase-tail spin are whole-body motions.
    final shake = act(DogAction.shake) * math.sin(_time * 32) * 0.12;
    final spin = _action == DogAction.chaseTail
        ? math.sin(_actionTime * 7) * 0.5 * envelope
        : 0.0;
    // Turning before sleep: three slow sways on the spot, in one action. Not a
    // chase-tail spin - that is fast, playful and front-heavy. This is slow,
    // the body is already heavy, and it happens exactly three times.
    final turnBefore = act(DogAction.turnBeforeSleep) *
        math.sin(actionProgress * math.pi * 2 * turnsBeforeLying);

    _lean.target = carriage.lean +
        (_bliss > 0 ? 0.08 : 0) +
        // Leaning: the body's weight goes onto the person, which tips the
        // whole animal and drops the shoulder. Drawn as a sustained tilt, not
        // a nudge, because a lean is held.
        (act(DogAction.leanOn) * 0.16);
    _lean.step(dt);

    final squashAmt = _squash.value.clamp(0.0, 0.3);
    // A skid leans the whole body against the direction of travel and drops
    // it: the feet have stopped and the mass has not.
    final skidLean = _skid * 0.35 * _facing;
    final drop = carriage.drop * 18;
    // A zoomie is the body going flat and low while the legs keep going: the
    // front drops, the spine straightens out of its arch, and the whole animal
    // gets lower than its legs are long. Drawn on top of the gait rather than
    // as a gait of its own, because the legs are already running - this is the
    // shape the running takes.
    final zoomAmt = act(DogAction.zoom);
    final zoomDrop = zoomAmt * 9;
    final hipH = _p(0) -
        drop -
        squashAmt * 20 +
        bob -
        gallopFlex * 3 -
        crouch * 13 -
        pitch * tuck * 4 -
        zoomDrop -
        _skid * 4;
    final shoulderH = _p(1) -
        drop * 0.7 -
        squashAmt * 16 +
        bob * 0.8 +
        gallopFlex * 3 -
        crouch * 8 +
        pitch * tuck * 7 -
        zoomDrop * 1.4 -
        _skid * 3;
    // The periscope stands the animal up: the hips rise and the shoulders rise
    // further, so the spine goes near-vertical instead of the head simply
    // being drawn higher. Lifting only the head would look like a stretching
    // dog, which is a different animal.
    final periscopeUp = act(DogAction.periscope);
    final hip = Offset(
      _p(2) - gallopFlex * 4 - periscopeUp * 4 + skidLean * 3,
      -hipH - periscopeUp * 10 + lift,
    );
    final shoulder = Offset(
      _p(3) + gallopFlex * 4 + periscopeUp * 2 + skidLean * 5,
      -shoulderH - periscopeUp * 30 + lift,
    );
    final arch = _p(4) +
        act(DogAction.stretch) * _profile.stretchArch +
        gallopFlex * 0.25 -
        zoomAmt * 0.18;

    // --- Head --------------------------------------------------------------
    final look = _lookTarget;
    // A cat holding still to watch something turns its head just far enough
    // and leaves the body alone; everything else commits the whole front half
    // of the animal, which is what a dog does.
    final headOnly = _profile.tracksWithHeadOnly && look != null;
    _headTurn.target = (look != null || _bliss > 0.6 || _stroking)
        ? (headOnly ? 0.35 : 0.75)
        : (_action == DogAction.lookAround
            ? (math.sin(_actionTime * 2.4) * 0.5 + 0.5)
            : 0.0);
    _headTurn.step(dt);
    // Where the head is *pointed*, as opposed to which way it is drawn. The
    // normalisation is by a fixed 70 units rather than by the distance to the
    // target, so a finger twice as far turns the head twice as far - up to the
    // neck's limit. Normalising by the distance would make every look the same
    // size again.
    _headYaw.target = look == null
        ? 0.0
        : (((look.dx - (_skeleton?.headCenter.dx ?? hip.dx)) * _facing) / 70)
            .clamp(-1.0, 1.0);
    _headYaw.step(dt);

    var headPitch = _p(7) + carriage.lean * 0.4;
    var headX = _p(5);
    var headH = _p(6);
    if (_action == DogAction.sniff ||
        _action == DogAction.eat ||
        _action == DogAction.drink) {
      final down = envelope.clamp(0.0, 1.0);
      final k =
          (_action == DogAction.sniff ? 0.8 : 1.0) * math.min(1.0, down * 3);
      headPitch += 0.9 * k;
      headH -= 34 * k;
      headX += 10 * k;
      if (_action == DogAction.eat) {
        headPitch += math.sin(_time * 14) * 0.06 * k;
      }
      if (_action == DogAction.sniff) headX += math.sin(_time * 18) * 1.5 * k;
    }
    // A need lifts and turns the head before it ever reaches the mouth. This
    // is the difference between a hungry animal and a bored one: both have the
    // same slack face, but only the hungry one is scanning the room.
    if (!_needTell.isNeutral) {
      headPitch -= _needTell.headLift * 0.22;
      // Head height is measured as a *drop* from the shoulder line, so lifting
      // it means a larger number here, not a smaller one. Getting this sign
      // wrong made a hungry animal look at the floor, which is the exact
      // opposite of searching.
      headH += _needTell.headLift * 9;
    }
    final tilt = act(DogAction.headTilt) * _tiltAmplitude +
        (look != null ? 0.0 : _drift.at(_time * 0.3) * 0.04);
    if (look != null) {
      final rel = look - (shoulder + Offset(headX, -headH));
      headPitch += (rel.dy / 160).clamp(-0.35, 0.35);
    }
    headPitch += act(DogAction.yawn) * -0.25 + act(DogAction.scratch) * 0.2;

    // A cat watching something small: the head is still, only the eyes move.
    // That stillness is the behaviour - a dog would turn its whole head, which
    // is exactly why this is a cat action and not a shared one.
    if (_action == DogAction.watchSomething) {
      headPitch += math.sin(_actionTime * 0.9) * 0.02;
    }
    // The hunt: flatten and fix on the target, then the head leads the pounce.
    if (_action == DogAction.stalk) {
      final u = actionProgress;
      headPitch += u < 0.75 ? 0.14 : -0.1 * (u - 0.75) * 4;
      headH -= u < 0.75 ? 6 * envelope : 0;
    }
    // A greeting: the head comes up and forward into the cheek rub.
    if (_action == DogAction.greet) {
      headPitch -= 0.12 * envelope;
      headX += 6 * envelope;
    }
    // The nip: a short forward lunge of the head, then back.
    if (_action == DogAction.loveBite) {
      headX += 10 * envelope;
      headPitch += 0.2 * envelope;
    }
    // Crouching it eyes the spot; in the air it looks up, then ahead.
    headPitch += crouch * 0.12 - pitch * tuck * 0.15;
    final headCenter = shoulder +
        Offset(headX + act(DogAction.scratch) * -4, -headH) +
        Offset(0, breath * 0.6 + shake * 30);

    // --- Legs ----------------------------------------------------------------
    final groundY = lift; // a jumping dog's feet leave the ground with it
    final legs = <LegPose>[];
    final order = [0, 1, 2, 3]; // back near, front near, back far, front far
    for (final i in order) {
      final isFront = i == 1 || i == 3;
      final far = i >= 2;
      final socket = isFront
          ? shoulder + Offset(far ? 3 : 0, far ? -2 : 0)
          : hip + Offset(far ? 3 : 0, far ? -2 : 0);
      final neutral = socket.dx + (isFront ? _p(9) : _p(8));
      var paw = Offset(neutral, groundY);

      // Gait offsets.
      if (gaitAmp > 0.001) {
        final phase = (_gaitPhase + g.phases[i]) % 1.0;
        double dx;
        double dy;
        if (phase < g.duty) {
          dx = g.stride * (0.5 - phase / g.duty);
          dy = 0;
        } else {
          final s = (phase - g.duty) / (1 - g.duty);
          final eased = s * s * (3 - 2 * s);
          dx = g.stride * (-0.5 + eased);
          dy = -g.lift * math.sin(math.pi * s);
        }
        paw += Offset(dx * gaitAmp, dy * gaitAmp);
        final down = phase < g.duty;
        if (down && !_footDown[i] && gaitAmp > 0.5) _cues.add(DogCue.footstep);
        _footDown[i] = down;
      }

      // In a jump the front paws tuck under the chest and the hind legs
      // trail back on take-off, then draw forward for the landing.
      if (tuck > 0.01) {
        final tucked = isFront
            ? socket + const Offset(14, 24)
            : socket + Offset(-20 + 18 * airU, 32);
        paw = Offset.lerp(paw, tucked, tuck * (isFront ? 0.85 : 0.7))!;
      }

      // Begging lifts the front paws; dangling lets every leg hang.
      if (isFront && _p(10) > 0.5) {
        // Paws tucked up in front of the chest.
        final up = (_p(10) / 46).clamp(0.0, 1.0);
        final tucked = Offset(socket.dx + 12, socket.dy + 22);
        paw = Offset.lerp(paw, tucked, up)!;
      }

      // Kneading: the front paws press alternately into whatever the cat is
      // lying on. Alternating rather than together is the whole gesture - two
      // paws in phase is a dog paddling.
      if (isFront && _action == DogAction.knead) {
        final beat = math.sin(_actionTime * 5.2 + (far ? math.pi : 0));
        paw += Offset(beat * 5, -math.max(0.0, beat) * 7 * envelope);
      }

      // The hunt's landing. The cat is airborne only in the last quarter of
      // the action, and it comes down on the front paws first.
      if (_action == DogAction.stalk && isFront && actionProgress > 0.75) {
        final u = (actionProgress - 0.75) / 0.25;
        paw += Offset(-6 + 26 * u,
            -_profile.jumpHeight * _profile.pounceRise * 4 * u * (1 - u));
      }
      if (_action == DogAction.stalk && !isFront && actionProgress > 0.75) {
        final u = (actionProgress - 0.75) / 0.25;
        // Hind feet drive and stay behind: a cat lands on its front half.
        paw += Offset(-16 * (1 - u), 0);
      }

      // Digging: the front paws rake alternately, and the near and far paw are
      // deliberately half a beat apart. In phase they paddle; out of phase they
      // dig, which is the difference between a dog and a swimming dog.
      if (_action == DogAction.dig && isFront) {
        final beat = math.sin(_actionTime * 7.5 + (far ? math.pi : 0));
        paw += Offset(
          beat * 9 * envelope,
          -math.max(0.0, beat) * 12 * envelope,
        );
      }

      // Carrying: the head is up and the body is proud, but the paws are
      // ordinary. Nothing to do here - the prop does the work.
      if (_action == DogAction.turnBeforeSleep && !isFront) {
        // The hind feet step round; drawn as a small sideways shift so the
        // feet do not skate while the body sways above them.
        final u = actionProgress;
        paw += Offset(
          math.sin(u * math.pi * 2 * turnsBeforeLying) * 5,
          0,
        );
      }

      // The periscope: both front paws come off the floor and tuck to the
      // chest while the animal stands up on its hind legs. The rear legs do
      // the work, so only the front pair moves here.
      if (_action == DogAction.periscope && isFront) {
        paw = Offset.lerp(
          paw,
          Offset(socket.dx + 4, socket.dy + 16),
          envelope,
        )!;
      }

      // Washing an ear: one hind foot comes up past the head. The *hind* foot,
      // which is what makes it a rabbit rather than a cat wiping with a paw.
      if (_action == DogAction.washEar && !isFront && !far) {
        final reach = envelope * (0.55 + 0.45 * math.sin(_actionTime * 6));
        paw = Offset.lerp(
          paw,
          Offset(socket.dx + 6, socket.dy - 46),
          reach.clamp(0.0, 1.0),
        )!;
      }

      // Gnawing: the front paws hold the thing still while the jaw works.
      if (_action == DogAction.gnaw && isFront) {
        paw = Offset.lerp(
          paw,
          Offset(socket.dx + 10, socket.dy + 6),
          envelope * 0.7,
        )!;
      }
      if (_pickedUp) {
        final swing = math.sin(_time * 5 + i) * 4;
        paw = socket + Offset(2 + swing, isFront ? 50 : 46);
      }
      // Scratch: the near hind leg comes up to the ear and kicks.
      if (!isFront && !far && act(DogAction.scratch) > 0) {
        final kick = math.sin(_actionTime * 26) * 5;
        paw = Offset.lerp(
          paw,
          headCenter + Offset(-22 + kick, 10),
          act(DogAction.scratch).clamp(0.0, 0.85),
        )!;
      }
      // Belly kick: the near hind leg pedals.
      if (!isFront && !far && _action == DogAction.bellyKick) {
        paw +=
            Offset(math.sin(_actionTime * 22) * 10 * envelope, -8 * envelope);
      }

      if (isFront) {
        final r = solveTwoBone(
          root: socket,
          target: paw,
          upper: _prop.frontUpper,
          lower: _prop.frontLower,
          bendSign: -1,
        );
        legs.add(LegPose(root: socket, knee: r.joint, paw: r.end));
      } else {
        // Hind leg: thigh + shin by IK down to the hock, foot to the paw.
        // Exactly one foot length up and back from the paw, so the foot bone
        // lands the paw on the ground instead of just above it.
        // A rabbit's long hind foot lies almost flat on the ground.
        final footAngle = _profile.hindFootAngle;
        final hockTarget = paw + footAngle * _prop.backFoot;
        final r = solveTwoBone(
          root: socket,
          target: hockTarget,
          upper: _prop.backThigh,
          lower: _prop.backShin,
          bendSign: 1,
        );
        final footDir = paw - r.end;
        final footLen = footDir.distance;
        final pawPos = footLen < 1e-3
            ? r.end + Offset(0, _prop.backFoot)
            : r.end + footDir / footLen * _prop.backFoot;
        legs.add(
          LegPose(root: socket, knee: r.joint, hock: r.end, paw: pawPos),
        );
      }
    }

    // A dream twitch: one near front paw, and only that. A whole-body jerk
    // would look like a fit; the point is that a sleeping animal is not a
    // still life, and the smallest possible motion is enough to say so.
    final twitchAmt = _dreamTwitch;
    if (twitchAmt > 0.01 && legs.length >= 2) {
      final near = legs[1];
      final jerk =
          Offset(math.sin(_time * 34) * 4.0 * twitchAmt, -2 * twitchAmt);
      legs[1] = LegPose(
        root: near.root,
        knee: near.knee,
        paw: near.paw + jerk,
      );
    }

    // --- Tail ------------------------------------------------------------------
    // A dog wags; a cat swishes slowly (faster when annoyed) and holds its
    // tail up like a question mark when content; a rabbit's tail barely moves.
    final wag = _profile.tailWag(
      mood: mood,
      asleep: _posture == DogPosture.sleep,
      carriageWag: carriage.wag,
      blissful: _bliss > 0,
      playing: _behavior == BehaviorType.playing,
    );
    final wagHz = wag.hz;
    final wagAmp = wag.amp;
    final base = _p(11) +
        (_profile.wagsTail ? carriage.tail : 0.0) +
        _profile.tailLiftBonus(mood: mood, blissful: _bliss > 0) +
        (_pickedUp ? -0.4 : 0) +
        // A cat's greeting is its tail, held straight up with the tip hooked.
        // Nothing else in the app makes that shape, so the gesture is
        // unmistakable when it happens.
        (_profile.greetsWithTailUp && _action == DogAction.greet
            ? 0.13 * envelope
            : 0);
    final root = hip + Offset(-12, -10 - arch * 4);
    final tailPoints = <Offset>[root];
    // Angles in the maths convention (counter-clockwise, y up), starting from
    // straight back (-x). Lifting the tail turns it clockwise from there, so
    // each lift is subtracted.
    var angle = math.pi;
    // A flick only touches the tip: the last two segments swing while the rest
    // of the tail holds still. Starting at the root would make it a wag.
    final flickFrom = math.max(0, _tail.length - 2);
    for (var i = 0; i < _tail.length; i++) {
      final wave = math.sin(_time * math.pi * 2 * wagHz - i * 0.55) * wagAmp;
      // A happy puppy tail curls up toward the back; asleep it wraps round.
      final curl = _profile.tailCurl(
        asleep: _posture == DogPosture.sleep,
        index: i,
        segments: _tail.length,
        carriageWag: carriage.wag,
      );
      final flick = i >= flickFrom ? _tailFlick * _tailFlickDir * 0.55 : 0.0;
      _tail[i].target = (i == 0 ? base : curl) + wave + spin * 0.3 + flick;
      _tail[i].step(dt);
      angle -= i == 0 ? _tail[i].value : _tail[i].value * 0.6;
      final dir = Offset(math.cos(angle), -math.sin(angle));
      final next = tailPoints.last + dir * _prop.tailSegment;
      // The tail lies on the floor at most; it never sinks into it.
      tailPoints.add(Offset(next.dx, math.min(next.dy, -1.5)));
    }

    // --- Ears ----------------------------------------------------------------
    // The ear angle now has two authors and they must not disagree: the face
    // says what the animal feels (a flattened ear in fear), and the carriage
    // says what its body is doing about it. The face wins where the two
    // conflict, because a frightened animal's ears do not gradually drift back
    // over two seconds - they go.
    final earTarget = _p(12) +
        face.earAngle * 0.6 +
        carriage.ear +
        (_pickedUp ? 0.4 : 0) +
        (look != null ? -0.2 : 0);
    // Ears respond to how the head is moving: a hop flings them.
    _earNear.target = earTarget + _drift.at(_time + 0.4) * 0.06;
    _earFar.target = earTarget + _drift.at(_time + 3.1) * 0.06;
    _earNear.impulse(-_lift.velocity * 0.0008 + shake * 2);
    _earFar.impulse(-_lift.velocity * 0.0007 + shake * 1.6);
    _earNear.step(dt);
    _earFar.step(dt);

    // --- Face ----------------------------------------------------------------
    _brow.target = face.brow;
    _mouthCurve.target = face.mouthCurve + (_bliss > 0 ? 0.5 : 0);
    _eyeWide.target = face.eyeWide;
    _brow.step(dt);
    _mouthCurve.step(dt);
    _eyeWide.step(dt);

    final yawnAmt = act(DogAction.yawn);
    final baseEyes = _p(13);
    var eyeOpen = baseEyes * _blink.opennessAt(_time) * (1 - yawnAmt * 0.9);
    // A slow blink closes the eyes deliberately, on top of the automatic one.
    // It is a separate multiplier rather than a longer blink, because the
    // signal is the *speed*, not the closure.
    if (_slowBlink.active) {
      eyeOpen *= 1 - _slowBlink.closure * 0.95;
    }
    if (_posture == DogPosture.sleep) eyeOpen = 0;
    final happy =
        (_bliss / 1.2).clamp(0.0, 1.0) * (_posture == DogPosture.sleep ? 0 : 1);

    var mouthOpen = math.max(face.mouthOpen * 0.6, yawnAmt);
    var tongue = 0.0;
    if (_panting && _posture != DogPosture.sleep) {
      mouthOpen = math.max(mouthOpen, 0.55 + breath * 0.12);
      tongue = 0.75 + breath * 0.15;
    }
    if (_action == DogAction.eat) {
      mouthOpen = math.max(mouthOpen, (math.sin(_time * 14) * 0.5 + 0.5) * 0.5);
    }
    if (_action == DogAction.drink) {
      tongue = math.max(tongue, (math.sin(_time * 21) * 0.5 + 0.5));
      mouthOpen = math.max(mouthOpen, 0.3);
      // A cat drinks badly: head held high, quick flicks of the tongue, and it
      // keeps its paws out of the bowl. Same need, same bowl, different body -
      // which is the only honest way to show an aversion without refusing
      // water the animal actually needs.
      if (_profile.waterAversion > 0.5) {
        // Faster than a dog's lap, and the tongue barely clears the rim.
        tongue = (math.sin(_time * 34) * 0.5 + 0.5) * 0.7;
        // The shake-off afterwards: water on the chin is unbearable.
        if (actionProgress > 0.82) {
          mouthOpen = 0.05;
        }
      }
    }
    if (_action == DogAction.lick) {
      tongue = math.max(tongue, envelope);
      mouthOpen = math.max(mouthOpen, envelope * 0.5);
    }

    var gaze = look == null
        ? Offset(_drift.at(_time * 0.5 + 9) * 0.25, 0)
        : Offset(
            ((look.dx - headCenter.dx) * _facing / 90).clamp(-1.0, 1.0),
            ((look.dy - headCenter.dy) / 90).clamp(-1.0, 1.0),
          );
    // A hungry animal looks up and around for food wherever its eyes were
    // already going. Drawn as a bias on the gaze rather than a new head
    // movement, because the head is busy living its life - this is the eyes
    // doing something else at the same time.
    if (!_needTell.isNeutral) {
      gaze += Offset(0, (_needTell.gazeBiasY / 90).clamp(-1.0, 1.0));
      gaze = Offset(
        gaze.dx.clamp(-1.0, 1.0),
        gaze.dy.clamp(-1.0, 1.0),
      );
    }
    final prop = switch (_action) {
      DogAction.eat => DogProp.foodBowl,
      DogAction.drink => DogProp.waterBowl,
      DogAction.boxSit => DogProp.box,
      DogAction.circleSit => DogProp.circle,
      DogAction.carry => DogProp.toy,
      _ => DogProp.none,
    };

    _lastEyeOpen = eyeOpen.clamp(0.0, 1.0);

    return DogSkeleton(
      hip: hip,
      shoulder: shoulder,
      arch: arch,
      headCenter: headCenter,
      headPitch: headPitch + tilt * 0.0,
      headTurn: math.max(_headTurn.value, _turning * 1.3).clamp(0.0, 1.0),
      headYaw: _headYaw.value.clamp(-1.0, 1.0),
      headScale: _prop.headScale,
      frontNear: legs[1],
      frontFar: legs[3],
      backNear: legs[0],
      backFar: legs[2],
      tail: tailPoints,
      earNear: _earNear.value.clamp(-0.9, 1.4) + tilt,
      earFar: _earFar.value.clamp(-0.9, 1.4) - tilt * 0.5,
      eyeOpen: eyeOpen.clamp(0.0, 1.0),
      happyEyes: happy,
      gazeX: gaze.dx,
      gazeY: gaze.dy,
      eyeWide: _eyeWide.value.clamp(-1.0, 1.0),
      brow: _brow.value.clamp(-1.0, 1.0) + tilt,
      mouthOpen: mouthOpen.clamp(0.0, 1.0),
      mouthCurve: _mouthCurve.value.clamp(-1.0, 1.0),
      tongue: tongue.clamp(0.0, 1.0),
      blush: (0.25 + _bliss * 0.3 + (mood == PetEmotion.joy ? 0.2 : 0))
          .clamp(0.0, 1.0),
      squash: squashAmt,
      bodyRoll: shake +
          spin * 0.15 +
          // Turning before sleep. The rig has no yaw, so a true revolve is not
          // available; what it can do is a slow pivot-sway on the hind feet
          // with the front paws stepping round, which is what the leg pass
          // above adds. Slow and heavy, never the fast front-heavy spin of a
          // dog chasing its own tail.
          turnBefore * 0.18 +
          (_pickedUp ? math.sin(_time * 3) * 0.05 : 0) +
          // Dizzy: a slow circling wobble; dancing: a bob to the beat.
          (_dizzy > 0
              ? math.sin(_time * 7) * 0.14 * math.min(1.0, _dizzy)
              : 0) +
          (_dance > 0 ? math.sin(_time * 2.2 * math.pi) * 0.09 : 0) +
          // A rabbit's binky: a twist in mid-air.
          (_binky > 0 ? math.sin(_binky * 18) * 0.3 * (_binky / 0.6) : 0),
      // Never paper-thin: the body narrows to 45% at the middle of a turn.
      facing: (_turn.value.abs() < 1e-3 ? _facing : _turn.value.sign) *
          math.max(0.45, _turn.value.abs()),
      prop: prop,
      propAmount: prop == DogProp.none ? 0 : math.min(1.0, actionProgress * 6),
      twitch: switch (kind) {
        PetKind.bunny => _posture == DogPosture.sleep
            ? 0.0
            : (math.sin(_time * math.pi * 2 * noseTwitchHz) * 0.5 + 0.5),
        _ =>
          _action == DogAction.sniff ? (math.sin(_time * 30) * 0.5 + 0.5) : 0.0,
      },
      bed: _bed.value.clamp(0.0, 1.3),
      time: _time,
      dreamTwitch: _dreamTwitch,
      earSpread: face.earSpread, pupil: face.pupil,
      whisker: face.whisker,
      tell: _tell.strength,
      // Fear puffs the tail, and only fear. A cat in a temper holds its tail
      // still and low; the bottle-brush is a startle response, which is why it
      // is read from the settled mood rather than from the drawn face.
      tailPuff: (_moodInertia.target == PetEmotion.fear && _profile.puffsTail)
          ? _moodInertia.progress.clamp(0.0, 1.0)
          : 0.0,
    );
  }
}

extension on PostureTargets {
  List<double> get _fields => [
        hipH, // 0
        shoulderH, // 1
        hipX, // 2
        shoulderX, // 3
        arch, // 4
        headX, // 5
        headH, // 6
        headPitch, // 7
        backPawX, // 8
        frontPawX, // 9
        frontPawH, // 10
        tail, // 11
        ears, // 12
        eyes, // 13
      ];
}

/// Exposed for tests and the stage: the design-space ground speed a planted
/// foot must move at for a given gait clock rate.
double plantedFootSpeed(double phaseRate,
        {required double stride, required double duty}) =>
    phaseRate * stride / duty;
