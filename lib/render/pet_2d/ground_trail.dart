import 'dart:math' as math;
import 'dart:ui';

/// The marks a pet leaves on the floor and how long they last.
///
/// Two separate things live here because they answer the same question — "what
/// does the floor remember?" — and both are pure state with no canvas:
///
/// * [Footprint]s: the pet walks, the floor keeps the last few steps and they
///   fade. This is the cheapest sense of presence an animal can have, because
///   it is the *floor* that says the pet is real and not a sticker.
/// * The [sleepSpot]: where the body last lay down. A warm patch is not visible
///   light, it is the difference between a floor that has been slept on and one
///   that has not, and it outlives the footprints by minutes.
///
/// Nothing here reads the clock directly: [step] is fed seconds, so a test can
/// run ten minutes of floor in a loop and a widget can run it per frame.
class GroundTrail {
  GroundTrail({this.maxPrints = 14, this.printLife = 11.0});

  /// How many prints are kept. Beyond this the oldest is dropped rather than
  /// faded, because a floor with forty ghost prints reads as a dirty floor.
  final int maxPrints;

  /// Seconds a print takes to vanish.
  final double printLife;

  final List<Footprint> _prints = <Footprint>[];

  /// Newest last.
  List<Footprint> get prints => List<Footprint>.unmodifiable(_prints);

  /// Where the pet last settled to sleep, or null if it has not.
  SleepSpot? _spot;
  SleepSpot? get sleepSpot => _spot;

  /// The last paw position, so a print is only laid when a *step* happens and
  /// not every frame the animal stands still.
  Offset? _lastPaw;

  /// Distance between prints, in design units.
  ///
  /// A paw every few pixels would be a smear; one every stride is a track. The
  /// number is per-species because a rabbit's stride is not a dog's.
  static double strideFor(double bodyScale) => 26.0 * bodyScale;

  /// Lay a print if the paw has moved a full stride since the last one.
  ///
  /// Returns true when a print was actually laid, which is what a test asserts:
  /// standing still must not fill the floor.
  bool stepPaw(Offset paw, {double bodyScale = 1.0, double facing = 1}) {
    final last = _lastPaw;
    final stride = strideFor(bodyScale);
    if (last != null && (paw - last).distance < stride) return false;
    _lastPaw = paw;
    _prints.add(Footprint(paw: paw, age: 0, facing: facing));
    while (_prints.length > maxPrints) {
      _prints.removeAt(0);
    }
    return true;
  }

  /// Advance time. Prints older than [printLife] are removed.
  ///
  /// The sleep spot decays more slowly than the prints and then stops existing
  /// entirely: a warm patch that fades to nothing is a patch, a warm patch that
  /// lingers all day is a stain.
  void step(double dt) {
    if (dt <= 0) return;
    for (final p in _prints) {
      p.age += dt;
    }
    _prints.removeWhere((p) => p.age >= printLife);
    final spot = _spot;
    if (spot != null) {
      spot.age += dt;
      if (spot.age >= spot.life) _spot = null;
    }
  }

  /// The pet lay down here. Replaces any previous spot: an animal has one
  /// sleeping place at a time, and two patches would say it slept in two.
  void settleToSleep(Offset at, {double bodyScale = 1.0}) {
    _spot = SleepSpot(at: at, age: 0, size: 46 * bodyScale);
    // Lying down is not a step, so the next print must not be measured from
    // where the animal stood up again.
    _lastPaw = null;
  }

  /// The pet got up: the patch stays, and starts to cool.
  void wokeUp() => _lastPaw = null;

  /// 0..1, how visible a print still is.
  double opacityOf(Footprint p) {
    final t = (p.age / printLife).clamp(0.0, 1.0);
    // Eased: a print is crisp for most of its life and then goes quickly, which
    // is how dust settles over a track. A linear fade looks like a dissolve.
    return (1 - t) * (1 - t);
  }

  /// 0..1, how warm the patch still is.
  double warmthOf(SleepSpot spot) {
    final t = (spot.age / spot.life).clamp(0.0, 1.0);
    return (1 - t) * (1 - t * 0.5);
  }

  void clear() {
    _prints.clear();
    _spot = null;
    _lastPaw = null;
  }
}

/// One paw print on the floor.
class Footprint {
  Footprint({required this.paw, required this.age, required this.facing});

  /// Where the paw was, in the same space the floor is painted in.
  final Offset paw;

  /// Seconds since it was laid.
  double age;

  /// Which way the animal was heading, -1 or 1, so the print points the same
  /// way the animal did. A print that always faces right says the pet is
  /// walking backwards half the time.
  final double facing;
}

/// The warm patch left where the pet slept.
class SleepSpot {
  SleepSpot({required this.at, required this.age, required this.size});

  final Offset at;
  double age;

  /// How long the patch lasts. Long enough to be found after a nap, short
  /// enough that it is gone before the next one.
  final double size;

  /// Seconds the patch survives.
  double get life => 240;

  /// The patch is an oval, not a circle: a sleeping animal is longer than it is
  /// wide, and a round patch reads as a puddle.
  Rect get rect => Rect.fromCenter(
        center: at,
        width: size * 1.7,
        height: size * 0.9,
      );

  /// A slow drift, so the patch is not perfectly still while it cools.
  double driftAt(double t) => math.sin(t * 0.35) * 1.6;
}
