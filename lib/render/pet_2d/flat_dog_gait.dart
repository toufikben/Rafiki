/// The stride, timed by the ground instead of by the clock.
///
/// A leg is one segment hinged at the hip, so its paw sweeps sideways at a
/// rate set by the gait wave while the body travels at a rate set by the
/// behaviour engine. Nothing connected the two: the paw could slide against
/// its own step. Matching them means choosing the cycle rate so the ground the
/// paw covers per cycle equals the ground the body covers per second.
library;

/// Design-space length of the leg the painter draws.
const double legLengthPx = 44.0;

/// Radians the hip turns per unit of `pose.legLift`...
const double legSwingPerLift = 0.035;

/// ...the lift the gait wave reaches, and their product: the widest angle the
/// leg ever swings to.
const double legLiftAmplitude = 6.0;

const double maxLegSwingRad = legSwingPerLift * legLiftAmplitude;

/// A step this fast is a teleport, not a walk; the legs would blur.
const double maxGaitHz = 6.0;

/// Ground pixels the paw covers in one full cycle: forward across half of it,
/// back across the other half, at the leg's full reach.
double pawGroundTravelPx({required double scale}) =>
    4 * maxLegSwingRad * legLengthPx * scale;

/// Stride cycles per second that keep the planted paw from sliding, for a body
/// crossing the screen at [pxPerSecond] with the pet drawn at [scale].
double gaitFrequencyHz(double pxPerSecond, {required double scale}) =>
    (pxPerSecond.abs() / pawGroundTravelPx(scale: scale)).clamp(
      0.0,
      maxGaitHz,
    );
