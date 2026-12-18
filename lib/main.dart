import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma_litertlm/flutter_gemma_litertlm.dart';
import 'app.dart';
import 'ai/embedding_engine.dart';
import 'ai/embedding_runtime.dart';
import 'ai/local_model_manager.dart';
import 'core/utils/app_locale.dart';
import 'core/utils/crash_guard.dart';
import 'core/utils/diag_log.dart';
import 'core/utils/error_log.dart';
import 'data/database.dart';
import 'features/floating/overlay_pet_app.dart';
import 'providers/pet_provider.dart';
import 'services/ad_service.dart';
import 'services/audio_service.dart';
import 'services/purchase_service.dart';
import 'services/voice_service.dart';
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
  // The container is created here so what finishes after the first frame can
  // still tell the UI about itself. The plugin restores the chosen brain
  // asynchronously, and a chat screen opened meanwhile reads `activeModelSpec`
  // while it is still null and keeps advertising the basic brain; bumping this
  // service's revision is the existing signal those screens already listen to.
  final container = ProviderContainer();
  runApp(UncontrolledProviderScope(
    container: container,
    child: const RafiqApp(),
  ));
  // The engine registration is awaited by the plugin's model-manager restore
  // (~2.4 s measured on the Realme) and nothing in the first frame needs it.
  // Chat, install and model screens are all interaction-time and degrade to
  // the local fallback if they arrive before this finishes.
  unawaited(_initializeAiEngine().then((_) {
    // Bumped even when the restore found nothing: the screens re-stat the
    // brain file either way, and a stale "basic brain" banner is worse than a
    // second read.
    try {
      container.read(petProvider.notifier).ai.localChat.revision.value++;
    } catch (_) {}
  }));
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
    // The plugin's restore only finds a brain in its managed download folder.
    // A model the person installed from a file or a vault copy lives elsewhere,
    // so the choice is re-applied here from the identity the plugin persisted;
    // without this a restart silently went back to the basic brain.
    final restored = await LocalModelManager().restoreChosen();
    if (restored != null) {
      DiagLog.event('engine-init: re-activated chosen brain ($restored)');
    }
    // The embedding engine is built lazily on first use, so the plugin is
    // registered above but no 171 MB graph is touched until semantic recall is
    // actually asked for something. Binding the factory here is what lets
    // `SemanticMemory` stay plugin-free and testable.
    defaultEmbeddingEngineFactory = buildDefaultEmbeddingEngine;
    DiagLog.event('engine-init: LiteRT-LM + embedding registered');
    // Load the natural voice's model in its worker isolate now, in the
    // background: the first spoken line otherwise pays the whole load
    // (~15 s on the test phone) before its first word. No-op when the
    // natural voice is off or not installed; failures are swallowed
    // inside warmUpNatural and recorded, never surfaced at startup.
    //
    // The fast (Piper) voices are deliberately NOT warmed here. Loading
    // them next to the natural voice and the language model took the test
    // phone (6 GB, ~200 MB free) into full swap and the system answered
    // with an input-dispatch ANR: the app froze and its screen with it.
    // Piper is single-pass, so loading one voice on first use costs about a
    // second in its worker isolate, and only the voice being spoken is kept
    // in memory.
    var uiArabic =
        WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ar';
    try {
      if (Database.isReady) {
        final mode = (await Database.getSettings()).languageMode;
        if (mode == kLanguageArabic) uiArabic = true;
        if (mode == kLanguageEnglish) uiArabic = false;
      }
    } catch (_) {}
    unawaited(VoiceService.instance.warmUpNatural(uiArabic: uiArabic));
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
