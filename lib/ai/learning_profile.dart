import 'dart:convert';
import 'dart:math' as math;

import '../core/models/behavior_type.dart';
import '../core/models/pet_state.dart';

/// Small, deterministic on-device contextual bandit.
///
/// Each action stores an exponentially smoothed reward and sample count. The
/// policy uses needs and mood as context, then adds a bounded learned bonus.
/// It is not a black box and never sends pet data outside the device.
class LearningProfile {
  LearningProfile._(this.values, this.samples);

  factory LearningProfile.fromPet(PetState pet) {
    return LearningProfile._(
        decodeValues(pet.learningProfileJson), pet.learningSamples);
  }

  final Map<String, double> values;
  int samples;

  /// The stored text read as the preferences it holds. Text that cannot be
  /// read, or that holds nothing usable, is a pet that has learned nothing,
  /// which is what a fresh install already reports.
  static Map<String, double> decodeValues(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return <String, double>{};
      final values = <String, double>{};
      final rawValues = decoded['values'];
      if (rawValues is Map) {
        rawValues.forEach((key, value) {
          final parsed =
              value is num ? value.toDouble() : double.tryParse('$value');
          if (parsed != null && parsed.isFinite) {
            values['$key'] = parsed.clamp(-1.0, 1.0);
          }
        });
      }
      return values;
    } catch (_) {
      return <String, double>{};
    }
  }

  double rewardFor(String action) => values[action] ?? 0.0;

  /// Updates a preference using a decaying learning rate. Positive rewards
  /// represent actions followed by engagement; negative rewards represent
  /// avoidance, repeated interruption, or an unmet need.
  void learn(String action, double reward) {
    final normalized = reward.clamp(-1.0, 1.0);
    final previous = rewardFor(action);
    final learningRate = 1.0 / math.min(samples + 3, 18);
    values[action] =
        (previous + learningRate * (normalized - previous)).clamp(-1.0, 1.0);
    samples++;
  }

  void writeTo(PetState pet) {
    pet.learningProfileJson = jsonEncode(<String, dynamic>{
      'version': 1,
      'values': values,
      'samples': samples,
    });
    pet.learningSamples = samples;
  }

  /// Converts learned preferences into a bounded behavior bonus. Needs still
  /// dominate, so learning can shape personality but cannot override hunger or
  /// exhaustion safety rules.
  double behaviorBonus(BehaviorType behavior) {
    // A behaviour can be rewarded directly (keyed by its own name) or through
    // the interactions that express it: a pet that is played with a lot
    // learns to offer play, one that is stroked a lot learns to seek the hand.
    var learned = rewardFor(behavior.name);
    for (final entry in actionToBehavior.entries) {
      final weight = entry.value[behavior];
      if (weight != null) learned += weight * rewardFor(entry.key);
    }
    final scale = 0.18 + math.min(samples, 30) / 150.0;
    return (learned.clamp(-1.0, 1.0) * scale).toDouble();
  }

  /// Which behaviours each interaction teaches, and how strongly.
  static const Map<String, Map<BehaviorType, double>> actionToBehavior = {
    'play': {
      BehaviorType.playing: 1.0,
      BehaviorType.running: 0.5,
      BehaviorType.celebrating: 0.3,
    },
    'pet': {BehaviorType.followingCursor: 0.8, BehaviorType.idle: 0.3},
    'stroke': {BehaviorType.followingCursor: 1.0, BehaviorType.idle: 0.4},
    'feed': {BehaviorType.celebrating: 0.4, BehaviorType.followingCursor: 0.2},
    'drink': {BehaviorType.walking: 0.2},
    'clean': {BehaviorType.walking: 0.2, BehaviorType.idle: 0.1},
    'chat': {BehaviorType.followingCursor: 0.5, BehaviorType.idle: 0.3},
    'walk': {BehaviorType.walking: 1.0, BehaviorType.running: 0.3},
  };

  String preferredInteraction() {
    if (values.isEmpty) return 'play';
    return values.entries.reduce((a, b) => a.value >= b.value ? a : b).key;
  }
}

/// Reads a pet's learned preferences for a screen that keeps asking.
///
/// The profile is a JSON string carried on the pet, and the behaviour timer asks
/// for it ten times a second to nudge one decision that only happens once every
/// few seconds. This reader remembers the last text it parsed, so the parse is
/// paid for once per change instead of once per read.
///
/// It hands out a copy. A caller that learns something writes the new text back
/// to the pet, and until it does, an unwritten lesson must not become what the
/// next read answers with.
class LearningProfileReader {
  LearningProfileReader({this.decode = LearningProfile.decodeValues});

  /// How the stored text becomes values. Tests count the calls; production uses
  /// the decoder above.
  final Map<String, double> Function(String raw) decode;

  String? _raw;
  int? _samples;
  Map<String, double> _values = <String, double>{};

  LearningProfile forPet(PetState pet) {
    final raw = pet.learningProfileJson;
    final samples = pet.learningSamples;
    if (raw != _raw || samples != _samples) {
      _values = decode(raw);
      _raw = raw;
      _samples = samples;
    }
    return LearningProfile._(Map<String, double>.of(_values), samples);
  }
}
