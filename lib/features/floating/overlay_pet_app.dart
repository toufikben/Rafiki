import 'dart:async';

import 'package:flutter/material.dart';

import '../../ai/pet_remarks.dart';
import '../../core/models/pet_state.dart';
import '../../core/utils/app_locale.dart';
import '../../l10n/app_localizations.dart';
import '../../render/pet_2d/floating_pet_view.dart';
import '../../render/pet_2d/pet_speech_bubble.dart';
import '../../services/remark_ticker.dart';

/// The whole of the floating window: the pet, its words, and the language the
/// user chose. It lives here rather than in main.dart because the overlay runs
/// in its own isolate and has to be pumpable in a test the way it pumps on a
/// phone.
class OverlayPetApp extends StatefulWidget {
  const OverlayPetApp({
    super.key,
    required this.loadPet,
    this.languageMode = kLanguageSystem,
    this.loadLanguageMode,
    this.refreshInterval = const Duration(seconds: 60),
  });

  /// The saved companion, read from storage.
  final Future<PetState?> Function() loadPet;

  /// How often the window re-reads the companion while it stays up.
  final Duration refreshInterval;

  /// `AppSettings.languageMode`, so the stamp speaks the same language as the
  /// app it came from.
  final String languageMode;

  /// Same, read from storage once the window is already up. The overlay runs
  /// in its own isolate and opening the store there is what stood between
  /// `runApp` and the first painted frame.
  final Future<String> Function()? loadLanguageMode;

  @override
  State<OverlayPetApp> createState() => _OverlayPetAppState();
}

class _OverlayPetAppState extends State<OverlayPetApp> {
  PetState? _pet;
  late String _languageMode = widget.languageMode;
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    _load();
    _loadLanguage();
    // A stamp can sit on the home screen for a whole day, so the needs it
    // speaks about cannot be the ones it happened to read when it opened.
    _refresh = Timer.periodic(widget.refreshInterval, (_) => _load());
  }

  @override
  void dispose() {
    _refresh?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final pet = await widget.loadPet();
      if (mounted) setState(() => _pet = pet);
    } catch (error) {
      debugPrint('Overlay pet load failed: $error');
    }
  }

  Future<void> _loadLanguage() async {
    final loader = widget.loadLanguageMode;
    if (loader == null) return;
    try {
      final mode = await loader();
      if (mounted) setState(() => _languageMode = mode);
    } catch (error) {
      debugPrint('Overlay language load failed: $error');
    }
  }

  @override
  Widget build(BuildContext context) {
    final pet = _pet;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      locale: resolveAppLocale(_languageMode),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: pet == null ? const SizedBox.shrink() : _SpeakingPet(pet: pet),
    );
  }
}

/// The stamp's own life: the bubble it speaks through and the schedule that
/// decides when to use it.
class _SpeakingPet extends StatefulWidget {
  const _SpeakingPet({required this.pet});

  final PetState pet;

  @override
  State<_SpeakingPet> createState() => _SpeakingPetState();
}

class _SpeakingPetState extends State<_SpeakingPet> {
  final SpeechBubble _speech = SpeechBubble();
  late final RemarkTicker _remarks = RemarkTicker(
    speech: _speech,
    nextLine: _lineForTheMoment,
  );

  @override
  void initState() {
    super.initState();
    _remarks.start();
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
    _remarks.stop();
    _speech.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FloatingPetView(pet: widget.pet, speech: _speech),
    );
  }
}
