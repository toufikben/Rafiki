import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:home_widget/home_widget.dart';

import '../core/constants/pet_species.dart';
import '../core/models/behavior_type.dart';
import '../core/models/pet_state.dart';
import '../l10n/app_localizations.dart';
import '../render/dog/dog_brain.dart';
import '../render/dog/dog_rig.dart';
import '../render/dog/dog_painter.dart';
import '../render/dog/pet_look.dart';
import '../render/pet_2d/pet_emotion.dart';

/// The home-screen widget: the pet's picture, its name, how it feels, and a
/// button that opens the app straight into feeding.
///
/// Android draws the widget itself (it is a RemoteViews layout, not Flutter),
/// so the pet is rendered to a PNG here and handed over by file path.
class HomeWidgetService {
  static const String _provider = 'com.animai.rafiq.PetWidgetProvider';
  static DateTime? _lastUpdate;

  /// Opens with `rafiq://feed` when the widget's button was tapped.
  static const String feedHost = 'feed';

  /// Refreshes the widget, at most once a minute unless [force]d.
  static Future<void> update(
    PetState pet,
    AppLocalizations l10n, {
    bool force = false,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    final now = DateTime.now();
    final last = _lastUpdate;
    if (!force &&
        last != null &&
        now.difference(last) < const Duration(minutes: 1)) {
      return;
    }
    _lastUpdate = now;
    try {
      await HomeWidget.saveWidgetData<String>('pet_name', pet.name);
      await HomeWidget.saveWidgetData<String>('pet_status', _status(pet, l10n));
      await HomeWidget.saveWidgetData<int>(
        'pet_food',
        (pet.hunger * 100).round(),
      );
      await HomeWidget.saveWidgetData<String>('feed_label', l10n.feed);
      if (PetSpecies.all.contains(pet.species)) {
        await HomeWidget.renderFlutterWidget(
          _PetPicture(pet: pet),
          key: 'pet_image',
          logicalSize: const Size(160, 140),
        );
      }
      await HomeWidget.updateWidget(qualifiedAndroidName: _provider);
    } catch (error) {
      debugPrint('Home widget update failed: $error');
    }
  }

  static String _status(PetState pet, AppLocalizations l10n) {
    if (pet.asleep) return l10n.behaviorSleeping;
    if (pet.hunger < 0.3) return l10n.notifHungryTitle(pet.name);
    if (pet.hydration < 0.3) return l10n.notifThirstyTitle(pet.name);
    return switch (pet.mood) {
      'excited' => l10n.moodExcited,
      'happy' => l10n.moodHappy,
      'sad' => l10n.moodSad,
      'lonely' => l10n.moodLonely,
      'sleepy' => l10n.moodSleepy,
      'hungry' => l10n.moodHungry,
      _ => l10n.moodNeutral,
    };
  }

  /// Whether the app was opened (cold or warm) from the widget's feed button.
  static Future<bool> launchedToFeed() async {
    try {
      final uri = await HomeWidget.initiallyLaunchedFromHomeWidget();
      return uri?.host == feedHost;
    } catch (_) {
      return false;
    }
  }

  /// Feed taps while the app is already running.
  static Stream<Uri?> get clicks {
    try {
      return HomeWidget.widgetClicked;
    } catch (_) {
      return const Stream<Uri?>.empty();
    }
  }
}

/// One still frame of the dog in its current mood, for the widget.
class _PetPicture extends StatelessWidget {
  const _PetPicture({required this.pet});

  final PetState pet;

  @override
  Widget build(BuildContext context) {
    final brain = DogBrain(
        seed: pet.name.hashCode.abs() % 4096, kind: PetKind.of(pet.species))
      ..feel(emotionFor(mood: pet.mood, stress: pet.stress));
    final behavior = pet.asleep ? BehaviorType.sleeping : BehaviorType.idle;
    // Let the springs settle into the pose before taking the picture, and
    // turn the head toward the viewer: a widget is a portrait.
    brain.lookAt(const Offset(60, -120), hold: 10);
    for (var i = 0; i < 90; i++) {
      brain.step(1 / 60, behavior: behavior);
    }
    brain.particles.clear();
    return SizedBox(
      width: 160,
      height: 140,
      child: CustomPaint(
        painter: DogPainter(
          skeleton: brain.skeleton,
          particles: const [],
          look: pet.look,
        ),
      ),
    );
  }
}
