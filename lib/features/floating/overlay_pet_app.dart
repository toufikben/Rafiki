import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_overlay_window/flutter_overlay_window.dart';

import '../../ai/pet_remarks.dart';
import '../../core/models/pet_state.dart';
import '../../core/utils/app_locale.dart';
import '../../l10n/app_localizations.dart';
import '../../render/pet_2d/floating_pet_view.dart';
import '../../render/pet_2d/pet_speech_bubble.dart';
import '../../services/pet_snapshot.dart';
import '../../services/remark_ticker.dart';
import '../../wellbeing/screen_session.dart';

/// The whole of the floating window: the pet, its words, and the language the
/// user chose. It lives here rather than in main.dart because the overlay runs
/// in its own isolate and has to be pumpable in a test the way it pumps on a
/// phone.
///
/// Nothing is loaded until this widget is mounted, and the pet is re-read
/// every [refreshEvery] (and whenever the main app shares fresh state), so a
/// stamp that lives for hours speaks about how the pet feels now.
class OverlayPetApp extends StatefulWidget {
  const OverlayPetApp({
    super.key,
    this.loadPet,
    this.loadLanguage,
    this.refreshEvery = const Duration(minutes: 1),
    this.listenToHost = true,
  });

  /// The saved companion. Defaults to the snapshot the main app writes.
  final Future<PetState?> Function()? loadPet;

  /// `AppSettings.languageMode`. Defaults to the snapshot.
  final Future<String> Function()? loadLanguage;

  final Duration refreshEvery;

  /// Listen to `FlutterOverlayWindow.overlayListener`; off in widget tests.
  final bool listenToHost;

  @override
  State<OverlayPetApp> createState() => _OverlayPetAppState();
}

class _OverlayPetAppState extends State<OverlayPetApp> {
  PetState? _pet;
  String _languageMode = kLanguageSystem;
  Size? _screen;
  Timer? _refresh;
  StreamSubscription<dynamic>? _host;

  @override
  void initState() {
    super.initState();
    // The plugin posts lifecycle calls to this isolate; answering that it has
    // no opinion is enough to keep the window alive.
    const MethodChannel('rafiq/overlay')
        .setMethodCallHandler((call) async => null);
    _load();
    _refresh = Timer.periodic(widget.refreshEvery, (_) => _load());
    if (widget.listenToHost) {
      try {
        _host = FlutterOverlayWindow.overlayListener.listen((message) {
          // The main app sends the pet itself as JSON; a bare 'refresh'
          // means "re-read the snapshot file".
          if (message is String && message.startsWith('{')) {
            try {
              _apply(PetSnapshot.decode(jsonDecode(message)));
            } catch (_) {}
          } else if (message == 'refresh') {
            _load();
          }
        });
      } catch (_) {}
    }
  }

  int _retries = 0;

  void _apply(PetSnapshotData? data) {
    if (!mounted) return;
    if (data == null) {
      // The window can open a moment before the main app has written the
      // snapshot: try again shortly instead of staying empty for a minute.
      if (_pet == null && _retries++ < 30) {
        Timer(const Duration(seconds: 2), _load);
      }
      return;
    }
    setState(() {
      _pet = data.pet;
      _languageMode = data.languageMode;
      _screen = data.screen ?? _screen;
    });
  }

  Future<void> _load() async {
    try {
      if (widget.loadPet == null) {
        _apply(await PetSnapshot.read());
        return;
      }
      final pet = await widget.loadPet!();
      final language =
          await (widget.loadLanguage ?? () async => kLanguageSystem)();
      if (!mounted) return;
      setState(() {
        _pet = pet;
        _languageMode = language;
      });
    } catch (error) {
      debugPrint('Overlay pet load failed: $error');
    }
  }

  @override
  void dispose() {
    _refresh?.cancel();
    _host?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pet = _pet;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: resolveAppLocale(_languageMode),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: pet == null
          ? const SizedBox.shrink()
          : _SpeakingPet(pet: pet, screen: _screen),
    );
  }
}

/// The stamp's own life: the bubble it speaks through and the schedule that
/// decides when to use it.
class _SpeakingPet extends StatefulWidget {
  const _SpeakingPet({required this.pet, this.screen});

  final PetState pet;
  final Size? screen;

  @override
  State<_SpeakingPet> createState() => _SpeakingPetState();
}

class _SpeakingPetState extends State<_SpeakingPet> {
  final SpeechBubble _speech = SpeechBubble();
  late final RemarkTicker _remarks = RemarkTicker(
    speech: _speech,
    nextLine: _lineForTheMoment,
    interval: const Duration(seconds: 45),
  );

  final ScreenSession _session = ScreenSession();
  Timer? _sessionTimer;

  @override
  void initState() {
    super.initState();
    _remarks.start();
    // A long stretch on the phone: the pet suggests resting the eyes.
    _sessionTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final now = DateTime.now();
      if (!_session.tick(now) || !mounted) return;
      final l10n = AppLocalizations.of(context);
      if (l10n == null) return;
      _speech.say(
        l10n.screenBreak(widget.pet.name, _session.minutesAt(now)),
        seconds: 7,
      );
    });
  }

  /// The stamp has no settings screen of its own, so the words come from the
  /// language the app was left in.
  String? _lineForTheMoment(double roll) {
    if (!mounted) return null;
    final l10n = AppLocalizations.of(context);
    if (l10n == null) return null;
    return spontaneousRemark(
      pet: widget.pet,
      l10n: l10n,
      now: DateTime.now(),
      roll: roll,
    );
  }

  @override
  void dispose() {
    _sessionTimer?.cancel();
    _remarks.stop();
    _speech.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FloatingPetView(
        pet: widget.pet,
        speech: _speech,
        screen: widget.screen,
      ),
    );
  }
}
