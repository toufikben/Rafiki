import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/ai/learning_profile.dart';
import 'package:rafiq/core/models/pet_state.dart';

/// The learning profile now stores two kinds of key: the plain action
/// ("play") and a contextual one ("play|evening|happy"). The point of the
/// pair is that the specific key sharpens fast while the general one carries
/// over on day one, so neither can be allowed to swallow the other.
void main() {
  PetState pet() => PetState()
    ..name = 'Rafiq'
    ..species = 'dog'
    ..birthDate = DateTime(2026, 1, 1)
    ..lastInteraction = DateTime(2026, 1, 1)
    ..lastFed = DateTime(2026, 1, 1)
    ..lastPlayed = DateTime(2026, 1, 1)
    ..lastUpdated = DateTime(2026, 1, 1);

  group('slotFor', () {
    test('maps the day into four coarse buckets', () {
      expect(LearningProfile.slotFor(DateTime(2026, 1, 1, 3)), 'night');
      expect(LearningProfile.slotFor(DateTime(2026, 1, 1, 8)), 'morning');
      expect(LearningProfile.slotFor(DateTime(2026, 1, 1, 14)), 'afternoon');
      expect(LearningProfile.slotFor(DateTime(2026, 1, 1, 19)), 'evening');
      expect(LearningProfile.slotFor(DateTime(2026, 1, 1, 23)), 'night');
    });

    test('covers every hour of the day', () {
      for (var h = 0; h < 24; h++) {
        final slot = LearningProfile.slotFor(DateTime(2026, 1, 1, h));
        expect(
          const {'morning', 'afternoon', 'evening', 'night'},
          contains(slot),
          reason: 'hour $h produced "$slot"',
        );
      }
    });
  });

  group('contextKey', () {
    test('is action, slot and mood joined by pipes', () {
      expect(
        LearningProfile.contextKey('play', 'evening', 'happy'),
        'play|evening|happy',
      );
    });

    test('differs when any part differs', () {
      expect(
        LearningProfile.contextKey('play', 'evening', 'happy'),
        isNot(LearningProfile.contextKey('play', 'morning', 'happy')),
      );
      expect(
        LearningProfile.contextKey('play', 'evening', 'happy'),
        isNot(LearningProfile.contextKey('feed', 'evening', 'happy')),
      );
    });
  });

  group('learnInContext', () {
    test('writes both the general and the contextual key', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      profile.learnInContext(
        action: 'play',
        reward: 1.0,
        at: DateTime(2026, 1, 1, 19),
        mood: 'happy',
      );
      expect(profile.rewardFor('play'), greaterThan(0));
      expect(profile.rewardFor('play|evening|happy'), greaterThan(0));
    });

    test('a fresh context does not overwrite a settled preference', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      // Twenty consistent evenings.
      for (var i = 0; i < 20; i++) {
        profile.learnInContext(
          action: 'play',
          reward: 1.0,
          at: DateTime(2026, 1, 1, 19),
          mood: 'happy',
        );
      }
      final settled = profile.rewardFor('play');
      // One odd morning the opposite way.
      profile.learnInContext(
        action: 'play',
        reward: -1.0,
        at: DateTime(2026, 1, 1, 8),
        mood: 'sad',
      );
      final after = profile.rewardFor('play');
      expect(after, lessThan(settled));
      // One contrary sample must not flip the sign of a settled preference.
      expect(after, greaterThan(0));
    });

    test('stays inside the -1..1 bound however many times it is called', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      for (var i = 0; i < 200; i++) {
        profile.learnInContext(
          action: 'feed',
          reward: 1.0,
          at: DateTime(2026, 1, 1, 8),
          mood: 'hungry',
        );
      }
      expect(profile.rewardFor('feed'), lessThanOrEqualTo(1.0));
      expect(profile.rewardFor('feed|morning|hungry'), lessThanOrEqualTo(1.0));
    });
  });

  group('contextualRewardFor', () {
    test('falls back to the general key when the context is new', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      profile.learn('play', 0.8);
      // learn() moves the stored value toward the reward by a decaying rate,
      // it does not set it to the reward. Compare against what was stored.
      final general = profile.rewardFor('play');
      expect(general, greaterThan(0));
      final value = profile.contextualRewardFor(
        'play',
        at: DateTime(2026, 1, 1, 19),
        mood: 'happy',
      );
      expect(value, closeTo(general, 1e-9));
    });

    test('a context that agrees barely moves the answer', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      profile.learn('play', 0.8);
      profile.learnInContext(
        action: 'play',
        reward: 0.8,
        at: DateTime(2026, 1, 1, 19),
        mood: 'happy',
      );
      final general = profile.rewardFor('play');
      final specific = profile.rewardFor('play|evening|happy');
      final blended = profile.contextualRewardFor(
        'play',
        at: DateTime(2026, 1, 1, 19),
        mood: 'happy',
      );
      // Same direction in both keys: the blend must land between them, not
      // outside, and the divergence that weights it is small.
      final low = general < specific ? general : specific;
      final high = general < specific ? specific : general;
      expect(blended, greaterThanOrEqualTo(low - 1e-9));
      expect(blended, lessThanOrEqualTo(high + 1e-9));
    });

    test('a disagreeing context pulls the answer toward itself', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      profile.learn('play', 1.0);
      // Learn the opposite in one specific context, many times.
      for (var i = 0; i < 10; i++) {
        profile.learnInContext(
          action: 'play',
          reward: -1.0,
          at: DateTime(2026, 1, 1, 8),
          mood: 'sad',
        );
      }
      final inContext = profile.contextualRewardFor(
        'play',
        at: DateTime(2026, 1, 1, 8),
        mood: 'sad',
      );
      final elsewhere = profile.contextualRewardFor(
        'play',
        at: DateTime(2026, 1, 1, 19),
        mood: 'happy',
      );
      // The specific context learned the opposite; other contexts did not.
      expect(inContext, lessThan(elsewhere));
    });

    test('never leaves the -1..1 range', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      profile.learn('play', 1.0);
      for (var i = 0; i < 50; i++) {
        profile.learnInContext(
          action: 'play',
          reward: -1.0,
          at: DateTime(2026, 1, 1, 8),
          mood: 'sad',
        );
      }
      final v = profile.contextualRewardFor(
        'play',
        at: DateTime(2026, 1, 1, 8),
        mood: 'sad',
      );
      expect(v, greaterThanOrEqualTo(-1.0));
      expect(v, lessThanOrEqualTo(1.0));
    });
  });

  group('persistence', () {
    test('contextual keys survive a write and read round trip', () {
      final p = pet();
      final profile = LearningProfile.fromPet(p);
      profile.learnInContext(
        action: 'play',
        reward: 1.0,
        at: DateTime(2026, 1, 1, 19),
        mood: 'happy',
      );
      profile.writeTo(p);

      final restored = LearningProfile.fromPet(p);
      expect(restored.rewardFor('play'), greaterThan(0));
      expect(restored.rewardFor('play|evening|happy'), greaterThan(0));
    });

    test('a corrupt profile reads as a pet that learned nothing', () {
      final p = pet()..learningProfileJson = 'not json at all';
      final profile = LearningProfile.fromPet(p);
      expect(profile.rewardFor('play'), 0.0);
      expect(profile.values, isEmpty);
    });
  });
}
