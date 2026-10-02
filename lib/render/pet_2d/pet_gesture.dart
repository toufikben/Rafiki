/// The small self-initiated things a dog does when nothing else is happening.
///
/// These are not behaviours: the behaviour engine will still say `idle` while
/// the dog yawns. A gesture is a short body event that rides on top of whatever
/// the pet is doing, which is most of what separates a living pet from a
/// looping animation.
enum PetGesture {
  none,
  yawn,
  scratch,
  stretch,
  shakeOff,
}

extension PetGestureLength on PetGesture {
  /// How long the gesture takes, in seconds.
  double get duration => switch (this) {
        PetGesture.none => 0,
        PetGesture.yawn => 1.5,
        PetGesture.scratch => 2.4,
        PetGesture.stretch => 1.8,
        PetGesture.shakeOff => 1.3,
      };
}
