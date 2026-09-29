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
}

/// The face an emotion puts on the pet, in the same normalised units the
/// painter consumes: negative brow lowers the inner end, positive lifts it;
/// mouth curve is a smile sign; eye width and tremble are amounts, not angles.
class PetFace {
  const PetFace({
    required this.brow,
    required this.mouthCurve,
    required this.mouthOpen,
    required this.eyeWide,
    required this.tremble,
  });

  final double brow;
  final double mouthCurve;
  final double mouthOpen;
  final double eyeWide;
  final double tremble;

  @override
  bool operator ==(Object other) =>
      other is PetFace &&
      other.brow == brow &&
      other.mouthCurve == mouthCurve &&
      other.mouthOpen == mouthOpen &&
      other.eyeWide == eyeWide &&
      other.tremble == tremble;

  @override
  int get hashCode =>
      Object.hash(brow, mouthCurve, mouthOpen, eyeWide, tremble);
}

extension PetEmotionFace on PetEmotion {
  /// The face this emotion asks the painter to draw.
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
          ),
        PetEmotion.anger => const PetFace(
            brow: -0.85,
            mouthCurve: -0.5,
            mouthOpen: 0.1,
            eyeWide: -0.25,
            tremble: 0.15,
          ),
        PetEmotion.sadness => const PetFace(
            brow: 0.6,
            mouthCurve: -0.6,
            mouthOpen: 0.15,
            eyeWide: -0.35,
            tremble: 0.05,
          ),
        PetEmotion.fear => const PetFace(
            brow: 0.35,
            mouthCurve: -0.4,
            mouthOpen: 0.7,
            eyeWide: 0.9,
            tremble: 0.8,
          ),
        PetEmotion.surprise => const PetFace(
            brow: 0.7,
            mouthCurve: 0,
            mouthOpen: 0.45,
            eyeWide: 0.75,
            tremble: 0.1,
          ),
        PetEmotion.boredom => const PetFace(
            brow: -0.15,
            mouthCurve: -0.2,
            mouthOpen: 0.25,
            eyeWide: -0.45,
            tremble: 0,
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
        PetEmotion.joy =>
          const PetCarriage(tail: 0.5, ear: -0.25, drop: 0, lean: 0.03, wag: 2.2),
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
        PetEmotion.calm => PetVocalization.none,
        PetEmotion.boredom => PetVocalization.none,
      };
}

/// Turns the mood string the needs system writes into an emotion.
///
/// Total on purpose: an unknown or half-written mood must still land on a
/// face, never on an exception. Strain outranks the label, because a pet the
/// simulation is pushing hard is frightened whatever word was stored for it.
PetEmotion emotionFor({required String mood, required double stress}) {
  if (stress >= 0.85) return PetEmotion.fear;
  return switch (mood) {
    'excited' || 'happy' => PetEmotion.joy,
    'sad' || 'lonely' => PetEmotion.sadness,
    'stressed' => PetEmotion.anger,
    'hungry' => PetEmotion.boredom,
    _ => PetEmotion.calm,
  };
}
