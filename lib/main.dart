import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_gemma_litertlm/flutter_gemma_litertlm.dart';
import 'app.dart';
import 'core/utils/diag_log.dart';
import 'core/utils/error_log.dart';
import 'core/utils/frame_stats.dart';
import 'data/database.dart';
import 'features/floating/overlay_pet_app.dart';
import 'services/audio_service.dart';
import 'services/purchase_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(recordFrameworkError(details));
  };
  // The one frame meter that works on this phone: the engine pushes timings
  // to any listener, in release builds too.
  WidgetsBinding.instance.addTimingsCallback(frameStats.observe);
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
    } catch (error) {
      debugPrint('Settings load failed: $error');
    }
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
    );
    DiagLog.event('engine-init: LiteRT-LM registered');
  } catch (error) {
    // The conversational fallback remains available if native LLM loading
    // is unavailable on an older or low-memory Android device.
    DiagLog.event('engine-init: failed ($error)');
  }
}

Future<void> _initializeCommerceServices() async {
  try {
    await MobileAds.instance.initialize();
  } catch (error) {
    debugPrint('Ads init failed: $error');
  }
  try {
    await PurchaseService.init();
  } catch (error) {
    debugPrint('Purchases init failed: $error');
  }
}

@pragma('vm:entry-point')
void overlayMain() {
  WidgetsFlutterBinding.ensureInitialized();
  // The plugin posts lifecycle calls to this isolate; answering that it has no
  // opinion is enough to keep the window alive.
  const MethodChannel('rafiq/overlay')
      .setMethodCallHandler((call) async => null);
  // Every Database accessor opens the store on first use, so the stamp gets
  // its pet and its language the same way — after the window is already up.
  runApp(
    OverlayPetApp(
      loadPet: Database.getPet,
      loadLanguageMode: () async => (await Database.getSettings()).languageMode,
    ),
  );
}
