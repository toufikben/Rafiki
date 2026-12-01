import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma_litertlm/flutter_gemma_litertlm.dart';
import 'app.dart';
import 'ai/embedding_engine.dart';
import 'ai/embedding_runtime.dart';
import 'core/utils/crash_guard.dart';
import 'core/utils/diag_log.dart';
import 'core/utils/error_log.dart';
import 'data/database.dart';
import 'features/floating/overlay_pet_app.dart';
import 'services/ad_service.dart';
import 'services/audio_service.dart';
import 'services/purchase_service.dart';
import 'services/sensory_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(recordFrameworkError(details));
  };
  // Errors that are not thrown inside a frame never reach FlutterError.onError:
  // an unawaited future that completes with an error goes straight to the
  // engine's unhandled-exception path and takes the process with it. On a real
  // phone that is a screen that freezes and a log line nobody will read. This
  // keeps the app alive and writes the reason to a file the diagnostics screen
  // can show, because the alternative is a bug report that says "it stopped
  // working".
  installCrashHooks();
  try {
    await Database.init();
  } catch (error) {
    debugPrint('Database init failed: $error');
  }
  AudioService.init();
  // The persisted sound preference must be applied before the first
  // interaction; a read failure falls back to the enabled default.
  if (Database.isReady) {
    try {
      final settings = await Database.getSettings();
      AudioService.setEnabled(settings.soundEnabled);
      // The two channels the master switch no longer separates. Applied from
      // the same row: a person who turned the purr off and kept the bark must
      // not be given the purr back on every launch.
      var cuesEnabled = settings.cuesEnabled;
      final bodyEnabled = settings.bodyLoopEnabled;
      // A persisted "master on, every sub-channel off" state leaves the pet
      // completely silent and reads like "no sound at all". This can survive
      // upgrades/imports. Re-enable cues so sound returns, but only when the
      // master is on and neither channel is active.
      if (settings.soundEnabled && !cuesEnabled && !bodyEnabled) {
        cuesEnabled = true;
        settings.cuesEnabled = true;
        try {
          await Database.saveSettings(settings);
        } catch (_) {}
      }
      AudioService.setCuesEnabled(cuesEnabled);
      AudioService.setBodyEnabled(bodyEnabled);
      // The sensory preferences are applied from the same read as the sound
      // one: three more fields off a row that is already in memory, rather
      // than a second query for the same thing. Until this runs the defaults
      // are all-on, which is what the app did before these settings existed.
      SensoryService.apply(
        haptics: settings.haptics,
        dimFlashing: settings.dimFlashing,
        touchDelayMs: settings.touchDelayMs,
      );
    } catch (error) {
      debugPrint('Settings load failed: $error');
    }
  }
  // The 21-day trial is a local file: read it before the first frame so the
  // wardrobe and the golden treat never flash as locked for a person who is
  // still inside the trial. Billing itself stays in the background.
  try {
    await PurchaseService.initTrial();
  } catch (error) {
    debugPrint('Trial init failed: $error');
  }
  runApp(const ProviderScope(child: RafiqApp()));
  // The engine registration is awaited by the plugin's model-manager restore
  // (~2.4 s measured on the Realme) and nothing in the first frame needs it.
  // Chat, install and model screens are all interaction-time and degrade to
  // the local fallback if they arrive before this finishes.
  unawaited(_initializeAiEngine());
  // Ads and billing are not needed for the first frame; a failure in either
  // SDK must not blank or delay the core pet experience.
  unawaited(_initializeCommerceServices());
}

Future<void> _initializeAiEngine() async {
  try {
    await FlutterGemma.initialize(
      inferenceEngines: [const LiteRtLmEngine()],
      embeddingBackends: [const LiteRtEmbeddingBackend()],
    );
    // The embedding engine is built lazily on first use, so the plugin is
    // registered above but no 171 MB graph is touched until semantic recall is
    // actually asked for something. Binding the factory here is what lets
    // `SemanticMemory` stay plugin-free and testable.
    defaultEmbeddingEngineFactory = buildDefaultEmbeddingEngine;
    DiagLog.event('engine-init: LiteRT-LM + embedding registered');
  } catch (error) {
    // The conversational fallback remains available if native LLM loading
    // is unavailable on an older or low-memory Android device.
    DiagLog.event('engine-init: failed ($error)');
  }
}

Future<void> _initializeCommerceServices() async {
  try {
    await PurchaseService.init();
  } catch (error) {
    debugPrint('Purchases init failed: $error');
  }
  try {
    // Consent (UMP) runs inside, before the SDK makes any request.
    if (!PurchaseService.hasAccess) await AdService.init();
  } catch (error) {
    debugPrint('Ads init failed: $error');
  }
}

/// Entry point of the floating companion's own isolate.
///
/// `flutter_overlay_window` builds this engine whenever the activity attaches,
/// even if the stamp is never shown. Nothing heavy may run here before the
/// window is actually on screen. The overlay never opens the database: it
/// reads the small snapshot file the main app writes (`PetSnapshot`).
@pragma('vm:entry-point')
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  // The overlay is a second isolate with the same plugins. A failure here
  // leaves a pet stamp that never appears, which looks to the person like the
  // feature is broken rather than like a crash, so record it the same way.
  installCrashHooks();
  runApp(const OverlayPetApp());
}
