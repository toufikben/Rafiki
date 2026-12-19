import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/kids_mode.dart';
import '../../core/models/app_settings.dart';
import '../../core/services/file_archive_service.dart';
import '../kids/parent_pin.dart';
import '../kids/routine_editor_screen.dart';
import '../play/show_tell_store.dart';
import '../learn/learn_screen.dart';
import '../social/play_date_screens.dart';
import '../../ai/letter_store.dart';
import '../../core/utils/app_locale.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_language.dart';
import '../../providers/pet_provider.dart';
import '../../services/audio_service.dart';
import '../../services/floating_service.dart';
import '../../services/notification_service.dart';
import '../../services/purchase_service.dart';
import '../../services/sensory_service.dart';
import '../../services/voice_service.dart';
import '../../services/entitlement_store.dart';
import '../../services/trial_store.dart';
import '../../ai/chat_free_mode.dart';
import '../../ai/natural_voice_installer.dart';
import '../../ai/natural_voice_manifest.dart';
import '../../ai/piper_voice_installer.dart';
import '../../ai/piper_voice_manifest.dart';
import '../../ai/voice_language_store.dart';
import 'spoken_language_picker.dart';
import '../../providers/habits_provider.dart';
import '../brain/brain_screen.dart';
import '../diagnostics/diagnostics_screen.dart';
import '../premium/premium_screen.dart';
import '../onboarding/intro_screen.dart';
import 'legal_information_screen.dart';
import 'sensory_profile_screen.dart';
import 'store_link_card.dart';
import '../wellbeing/weekly_summary_screen.dart';
import '../../wellbeing/medicine_store.dart';

/// CI build identifier shown in Settings > Version.
const _buildTag =
    String.fromEnvironment('RAFIQ_BUILD_TAG', defaultValue: 'dev');

/// App version, injected by CI from pubspec.yaml (`--dart-define=RAFIQ_APP_VERSION`).
const _appVersion =
    String.fromEnvironment('RAFIQ_APP_VERSION', defaultValue: '3.0.0');

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({
    super.key,
    this.openBrain = false,
    this.voiceLanguageStore,
  });

  /// Opens the Pet brain page straight away (from the chat banner).
  final bool openBrain;

  /// Test seam: an in-memory spoken-language store, so a widget test never
  /// reads or writes the real documents directory.
  final VoiceLanguageStore? voiceLanguageStore;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen>
    with WidgetsBindingObserver {
  bool _soundEnabled = true;
  bool _soundTouched = false;
  bool _floatingEnabled = false;
  bool _ramadan = false;
  bool _rain = false;
  double _motionScale = 1.0;
  bool _dimFlashing = false;
  bool _haptics = true;
  int _touchDelayMs = 0;
  bool _cuesEnabled = true;
  bool _bodyLoopEnabled = true;
  bool _spontaneousSounds = true;
  bool _adultRow = false;
  String _companionMode = 'companion';
  int? _roomHour;

  @override
  void initState() {
    super.initState();
    _injectedVoiceStore = widget.voiceLanguageStore;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_loadFloatingStatus());
    unawaited(_loadSettings());
    if (widget.openBrain) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openBrain());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Coming back from the system "display over other apps" page, or from the
  /// all-files page.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_loadFloatingStatus());
      unawaited(_refreshAllFiles());
    }
  }

  Future<void> _loadSettings() async {
    try {
      unawaited(_refreshAllFiles());
      final settings = await Database.getSettings();
      if (!mounted) return;
      setState(() {
        if (!_soundTouched) _soundEnabled = settings.soundEnabled;
        _jokeLevel = settings.jokeLevel;
        unawaited(ChatFreeMode.isEnabled().then((value) {
          if (mounted) setState(() => _freeAnswers = value);
        }));
        _voiceLanguage =
            settings.voiceLanguage.isEmpty ? 'auto' : settings.voiceLanguage;
        unawaited(_voiceLanguageStore.read().then((value) {
          if (mounted) setState(() => _speakLanguage = value);
        }));
        getApplicationDocumentsDirectory().then((docs) {
          if (!mounted) return;
          final dir = NaturalVoiceManifest.directory(docs);
          final piperRoot = PiperVoiceManifest.rootDirectory(docs);
          setState(() {
            _voiceInstalled = NaturalVoiceManifest.isInstalled(dir);
            _voiceOn = NaturalVoiceManifest.isEnabled(dir);
            _piperOn = PiperVoiceManifest.isEnabled(piperRoot);
            for (final voice in PiperVoiceManifest.voices) {
              final installed = PiperVoiceManifest.isInstalled(
                PiperVoiceManifest.voiceDirectory(docs, voice),
                voice,
              );
              if (voice.id == 'ar') {
                _piperArInstalled = installed;
              } else {
                _piperEnInstalled = installed;
              }
            }
          });
        }).catchError((_) {});
        _ramadan = settings.ramadanMode;
        _rain = settings.windowRain;
        // `AT-03`: the slider is the control now, so the row's `motionScale` is
        // what the UI shows — but a row saved by the previous build has
        // `motionScale` at its 1.0 default and the old switch at whatever it
        // was set to. Showing "Full" for someone whose animal is frozen would
        // be the switch lying about the state, so the smaller of the two wins
        // here exactly as it does in the home screen.
        _motionScale = settings.reduceMotion ? 0.0 : settings.motionScale;
        _dimFlashing = settings.dimFlashing;
        _haptics = settings.haptics;
        // A row written before `zTouchDelayMs` existed reads back as Isar's
        // minimum int. Clamp it to the same range SensoryService accepts so
        // the settings screen never shows "-9223372036854776.0s".
        _touchDelayMs = settings.touchDelayMs.clamp(0, 2000);
        _cuesEnabled = settings.cuesEnabled;
        _bodyLoopEnabled = settings.bodyLoopEnabled;
        _spontaneousSounds = settings.spontaneousSounds;
        _companionMode = settings.companionMode;
        _adultRow = settings.adultRow;
        _roomHour = settings.roomHour >= 0 ? settings.roomHour : null;
      });
    } catch (error) {
      debugPrint('Settings load failed: $error');
    }
  }

  Future<void> _update(void Function(AppSettings s) change) async {
    try {
      final settings = await Database.getSettings();
      change(settings);
      await Database.saveSettings(settings);
      // Applied here rather than left to the next launch: a switch that only
      // takes effect after a restart is a switch the person will toggle four
      // times trying to make it work. `main.dart` applies the same values at
      // startup, so the two paths cannot disagree.
      SensoryService.apply(
        haptics: settings.haptics,
        dimFlashing: settings.dimFlashing,
        touchDelayMs: settings.touchDelayMs,
      );
      // The master switch was already applied above by the caller; these two
      // are the channels it no longer separates. Applied after it so the
      // specific choice wins over the blanket one.
      AudioService.setCuesEnabled(settings.cuesEnabled);
      AudioService.setBodyEnabled(settings.bodyLoopEnabled);
    } catch (error) {
      debugPrint('Settings save failed: $error');
    }
  }

  Future<void> _loadFloatingStatus() async {
    if (!Platform.isAndroid) return;
    try {
      final active = await FloatingService.isEnabled();
      if (mounted) setState(() => _floatingEnabled = active);
    } catch (_) {}
  }

  void _openBrain() {
    if (!mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const BrainScreen()),
    );
  }

  Map<String, String> _languageLabels(AppLocalizations l10n) => {
        kLanguageSystem: l10n.languageSystem,
        kLanguageArabic: 'العربية',
        kLanguageEnglish: 'English',
      };

  Future<void> _chooseLanguage(AppLocalizations l10n) async {
    final labels = _languageLabels(l10n);
    final picked = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(l10n.language),
        children: [
          for (final option in kLanguageModes)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialogContext).pop(option),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(labels[option]!),
              ),
            ),
        ],
      ),
    );
    if (picked != null) {
      await ref.read(appLanguageModeProvider.notifier).setMode(picked);
    }
  }

  Future<void> _rename(AppLocalizations l10n) async {
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final controller = TextEditingController(text: pet.name);
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.renamePet),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 20,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (name != null) await ref.read(petProvider.notifier).rename(name);
  }

  Future<void> _toggleFloating(bool value) async {
    // The overlay plugin is the one platform surface with no Dart fallback:
    // when it throws the switch used to stay where it was with nothing said.
    try {
      await _toggleFloatingInner(value);
    } catch (error) {
      debugPrint('Floating pet toggle failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context)!.actionFailed)),
      );
      unawaited(_loadFloatingStatus());
    }
  }

  Future<void> _toggleFloatingInner(bool value) async {
    if (value) {
      final granted = await FloatingService.requestPermission();
      if (!mounted) return;
      if (!granted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppLocalizations.of(context)!.floatingPetPermission),
          ),
        );
        return;
      }
      await ref.read(petProvider.notifier).saveNow();
      await FloatingService.setEnabled(true);
      if (!mounted) return;
      setState(() => _floatingEnabled = true);
      // It appears as soon as the user leaves the app.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(AppLocalizations.of(context)!.floatingPetOnLeave),
      ));
    } else {
      await FloatingService.setEnabled(false);
      if (mounted) setState(() => _floatingEnabled = false);
    }
  }

  String _jokeLevel = 'kids';

  String _jokeLabel(AppLocalizations l10n, String level) => switch (level) {
        'sarcastic' => l10n.jokeSarcastic,
        'witty' => l10n.jokeWitty,
        _ => l10n.jokeKids,
      };

  Future<void> _chooseJokeLevel() async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.jokeStyle),
        children: [
          for (final level in const ['kids', 'witty', 'sarcastic'])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, level),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      level == _jokeLevel
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_jokeLabel(l10n, level))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (picked == null) return;
    setState(() => _jokeLevel = picked);
    await _update((s) => s.jokeLevel = picked);
  }

  bool _freeAnswers = false;

  Future<void> _setFreeAnswers(bool value) async {
    setState(() => _freeAnswers = value);
    await ChatFreeMode.setEnabled(value);
  }

  /// Full storage access. Reads Android's own answer rather than a saved flag.
  bool _allFiles = false;
  static const FileArchiveService _archive = FileArchiveService();

  /// Opens the system page for full access. The switch only moves if the
  /// person grants it there, so the screen cannot show "on" for a permission
  /// that was refused; the check happens again on resume in
  /// [didChangeAppLifecycleState].
  Future<void> _setAllFiles(bool value) async {
    final l10n = AppLocalizations.of(context)!;
    if (!value) {
      // Revoking is the system page too: Android has no API to drop this
      // permission, and a switch that silently did nothing while claiming to
      // turn it off would be worse than saying where it lives. The page is
      // opened for this app when the OS has one; below Android 11 the request
      // would *grant* the permission instead, which is the opposite of what the
      // person just asked for, so that path is refused on the platform side.
      final messenger = ScaffoldMessenger.of(context);
      messenger.showSnackBar(
        SnackBar(content: Text(l10n.archiveAllFilesNeedSettings)),
      );
      // The page is the only way off, but it can be missing (an OEM without
      // the settings activity, or a build where the channel is absent). A
      // throw here used to escape the toggle with the switch still reading
      // "on" and no explanation past the snackbar.
      try {
        await _archive.openAllFilesSettings();
      } catch (error) {
        debugPrint('All-files settings page failed: $error');
      }
      return;
    }
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.archiveAllFilesExplainTitle),
        content: Text(l10n.archiveAllFilesExplainBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.archiveAllFilesExplainCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.archiveAllFilesExplainAllow),
          ),
        ],
      ),
    );
    if (proceed != true) return;
    bool opened;
    try {
      opened = await _archive.requestAllFilesAccess();
    } catch (error) {
      debugPrint('All-files request failed: $error');
      opened = false;
    }
    if (!mounted) return;
    if (!opened) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.archiveAllFilesNeedSettings)),
      );
      return;
    }
    // Page opened. The answer is not in yet: Android grants this on its own
    // screen, so `didChangeAppLifecycleState` re-reads it when the person
    // comes back. Below Android 11 that call is a runtime dialog instead, and
    // the grant already landed by the time it returns.
    await _refreshAllFiles();
  }

  Future<void> _refreshAllFiles() async {
    // Called from `initState`, from resume and from the toggle: a channel that
    // answers with an exception would otherwise leave an unhandled async error
    // on every one of those paths.
    bool granted;
    try {
      granted = await _archive.hasAllFilesAccess();
    } catch (error) {
      debugPrint('All-files read failed: $error');
      return;
    }
    if (!mounted) return;
    setState(() => _allFiles = granted);
  }

  String _voiceLanguage = 'auto';
  bool _voiceBusy = false;
  bool _voiceOn = false;
  bool _voiceInstalled = false;

  /// Fast (Piper) voice state, per language plus the shared on/off flag.
  bool _piperOn = false;
  bool _piperArInstalled = false;
  bool _piperEnInstalled = false;
  bool _piperBusy = false;
  String? _piperBusyId;
  int _piperProgress = -1;

  /// 0-100 while the voice archive downloads, -1 when the server sent no
  /// length (the row then shows the plain "Installing…" line).
  int _voiceProgress = -1;

  /// Which language the pet actually speaks, as a BCP-47 tag, or
  /// `VoiceLanguageStore.automatic`.
  ///
  /// Separate from [_voiceLanguage], which is the *command recognition*
  /// language (what the phone listens for). They answer different questions:
  /// one is what goes into the microphone, the other is what comes out of the
  /// speaker, and a person may well want Arabic recognition with an English
  /// pet.
  String _speakLanguage = VoiceLanguageStore.automatic;

  /// Reads and writes the spoken-language preference. Constructed lazily on
  /// first use so a widget test that never opens the picker does not touch the
  /// documents directory.
  VoiceLanguageStore get _voiceLanguageStore =>
      _voiceStore ??= _injectedVoiceStore ?? VoiceLanguageStore();

  VoiceLanguageStore? _voiceStore;

  /// Test seam: lets a widget test supply an in-memory store.
  VoiceLanguageStore? _injectedVoiceStore;

  String _voiceLanguageLabel(AppLocalizations l10n, String code) =>
      switch (code) {
        'ar' => l10n.voiceLangAr,
        'en' => l10n.voiceLangEn,
        _ => l10n.voiceLangAuto,
      };

  String _speakLanguageLabel(AppLocalizations l10n) {
    if (_speakLanguage == VoiceLanguageStore.automatic) {
      return l10n.speakLanguageAuto;
    }
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    for (final option in kSpokenLanguageOptions) {
      if (option.code == _speakLanguage) {
        return option.label(arabic);
      }
    }
    return _speakLanguage;
  }

  Future<void> _chooseSpeakLanguage() async {
    final picked = await showSpokenLanguageDialog(
      context,
      selected: _speakLanguage,
      showFallbackNote: _voiceInstalled,
    );
    if (picked == null || !mounted) return;
    // Applied at once so the pet's next line already uses the new voice
    // without waiting for a restart or another settings save.
    VoiceService.instance.speakLanguage = picked;
    setState(() => _speakLanguage = picked);
    try {
      await _voiceLanguageStore.write(picked);
    } catch (error) {
      debugPrint('Speak language save failed: $error');
    }
  }

  Future<void> _chooseVoiceLanguage() async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.voiceLanguage),
        children: [
          for (final code in const ['auto', 'ar', 'en'])
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, code),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      code == _voiceLanguage
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Text(_voiceLanguageLabel(l10n, code))),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
    if (picked == null) return;
    setState(() => _voiceLanguage = picked);
    VoiceService.instance.voiceLanguage = picked;
    await _update((s) => s.voiceLanguage = picked);
  }

  /// Install or switch the optional natural voice.
  ///
  /// The first tap asks before downloading 123 MB, because someone on mobile
  /// data should not discover that from their bill. The second tap only flips
  /// a one-byte flag; the system voice remains the fallback either way.
  Future<void> _configureNaturalVoice() async {
    final l10n = AppLocalizations.of(context)!;
    if (_voiceBusy) return;
    final Directory docs;
    try {
      docs = await getApplicationDocumentsDirectory();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.naturalVoiceFailed)));
      }
      return;
    }
    // The directory lookup is async; the screen may have been popped while it
    // ran, and using `context` then would be a live-context error.
    if (!mounted) return;
    final dir = NaturalVoiceManifest.directory(docs);

    if (!_voiceInstalled) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(l10n.naturalVoiceTitle),
          content: Text(l10n.naturalVoiceDesc),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text(l10n.documentScanCancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(l10n.naturalVoiceInstall),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
      // `showDialog` is an async gap; capture the messenger only after the
      // guard so the analyzer can see the context is still live.
      final messenger = ScaffoldMessenger.of(context);
      setState(() {
        _voiceBusy = true;
        _voiceProgress = -1;
      });
      try {
        await NaturalVoiceInstaller().install(
          dir,
          onProgress: (received, total) {
            if (!mounted || total <= 0) return;
            final percent = (received * 100 ~/ total).clamp(0, 100);
            if (percent != _voiceProgress) {
              setState(() => _voiceProgress = percent);
            }
          },
        );
        await NaturalVoiceManifest.setEnabled(dir, true);
        if (!mounted) return;
        setState(() {
          _voiceInstalled = true;
          _voiceOn = true;
          _voiceBusy = false;
          _voiceProgress = -1;
        });
      } catch (error) {
        if (!mounted) return;
        setState(() {
          _voiceBusy = false;
          _voiceProgress = -1;
        });
        messenger
            .showSnackBar(SnackBar(content: Text(l10n.naturalVoiceFailed)));
      }
      return;
    }

    final next = !_voiceOn;
    try {
      await NaturalVoiceManifest.setEnabled(dir, next);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.naturalVoiceFailed)));
      }
      return;
    }
    if (!next) await VoiceService.instance.releaseNaturalVoice();
    if (mounted) setState(() => _voiceOn = next);
  }

  /// Installs, enables or removes one fast (Piper) voice. Installing
  /// asks first (67 MB), and offers a device file as well as the
  /// download — on a weak connection, a file pushed over USB is the
  /// difference between minutes and an evening. Installed: the tap
  /// only flips the shared on/off flag.
  Future<void> _configurePiperVoice(PiperVoice voice) async {
    final l10n = AppLocalizations.of(context)!;
    if (_piperBusy) return;
    final Directory docs;
    try {
      docs = await getApplicationDocumentsDirectory();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.piperVoiceFailed)));
      }
      return;
    }
    if (!mounted) return;
    final root = PiperVoiceManifest.rootDirectory(docs);
    final voiceDir = PiperVoiceManifest.voiceDirectory(docs, voice);
    final installed = PiperVoiceManifest.isInstalled(voiceDir, voice);

    if (installed) {
      final next = !_piperOn;
      try {
        await PiperVoiceManifest.setEnabled(root, next);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(l10n.piperVoiceFailed)));
        }
        return;
      }
      if (!next) await VoiceService.instance.releasePiperVoice();
      if (mounted) setState(() => _piperOn = next);
      return;
    }

    final title =
        voice.id == 'ar' ? l10n.piperVoiceArTitle : l10n.piperVoiceEnTitle;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(l10n.piperVoiceDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.documentScanCancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'file'),
            child: Text(l10n.piperVoiceFromFile),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, 'download'),
            child: Text(l10n.naturalVoiceInstall),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _piperBusy = true;
      _piperBusyId = voice.id;
      _piperProgress = -1;
    });
    try {
      final installer = PiperVoiceInstaller();
      if (choice == 'file') {
        final picked = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const ['bz2', 'tar'],
        );
        final path = picked.isEmpty ? null : picked.single.path;
        if (path == null) {
          if (mounted) {
            setState(() {
              _piperBusy = false;
              _piperBusyId = null;
            });
          }
          return;
        }
        await installer.installFromFile(voice, root, File(path));
      } else {
        await installer.install(
          voice,
          root,
          onProgress: (received, total) {
            if (!mounted || total <= 0) return;
            final percent = (received * 100 ~/ total).clamp(0, 100);
            if (percent != _piperProgress) {
              setState(() => _piperProgress = percent);
            }
          },
        );
      }
      await PiperVoiceManifest.setEnabled(root, true);
      if (!mounted) return;
      setState(() {
        _piperBusy = false;
        _piperBusyId = null;
        _piperProgress = -1;
        _piperOn = true;
        if (voice.id == 'ar') {
          _piperArInstalled = true;
        } else {
          _piperEnInstalled = true;
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _piperBusy = false;
        _piperBusyId = null;
        _piperProgress = -1;
      });
      messenger.showSnackBar(SnackBar(content: Text(l10n.piperVoiceFailed)));
    }
  }

  Future<void> _removePiperVoice(PiperVoice voice) async {
    if (_piperBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _piperBusy = true;
      _piperBusyId = voice.id;
      _piperProgress = -1;
    });
    try {
      // The worker isolate keeps the loaded model in memory, and loading is
      // cached by folder path: free it before the folder disappears so a
      // reinstall really reloads and the RAM is returned.
      await VoiceService.instance.releasePiperVoice();
      final docs = await getApplicationDocumentsDirectory();
      final dir = PiperVoiceManifest.voiceDirectory(docs, voice);
      final removed = await PiperVoiceInstaller().remove(dir);
      if (!removed) throw StateError('piper voice folder still exists');
      final root = PiperVoiceManifest.rootDirectory(docs);
      final anyLeft = PiperVoiceManifest.voices.any((v) =>
          PiperVoiceManifest.isInstalled(
              PiperVoiceManifest.voiceDirectory(docs, v), v));
      if (!anyLeft && PiperVoiceManifest.isEnabled(root)) {
        await PiperVoiceManifest.setEnabled(root, false);
      }
      if (!mounted) return;
      setState(() {
        _piperBusy = false;
        _piperBusyId = null;
        if (voice.id == 'ar') {
          _piperArInstalled = false;
        } else {
          _piperEnInstalled = false;
        }
        if (!anyLeft) _piperOn = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _piperBusy = false;
        _piperBusyId = null;
      });
      messenger.showSnackBar(SnackBar(content: Text(l10n.piperVoiceFailed)));
    }
  }

  /// One fast-voice row: install state tap-to-configure, with a remove
  /// button once installed so the space is always recoverable.
  Widget _piperTile(AppLocalizations l10n, PiperVoice voice) {
    final installed = voice.id == 'ar' ? _piperArInstalled : _piperEnInstalled;
    final busy = _piperBusy && _piperBusyId == voice.id;
    return ListTile(
      leading: const Icon(Icons.speed_rounded, color: Color(0xFFFFB74D)),
      title: Text(
          voice.id == 'ar' ? l10n.piperVoiceArTitle : l10n.piperVoiceEnTitle),
      subtitle: Text(busy
          ? (_piperProgress >= 0
              ? l10n.piperVoiceInstallingPercent(_piperProgress)
              : l10n.piperVoiceInstalling)
          : installed
              ? (_piperOn ? l10n.piperVoiceOn : l10n.piperVoiceOff)
              : l10n.piperVoiceDesc),
      trailing: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : installed
              ? IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: l10n.piperVoiceRemove,
                  onPressed: () => _removePiperVoice(voice),
                )
              : const Icon(Icons.download_outlined),
      onTap: _piperBusy ? null : () => _configurePiperVoice(voice),
    );
  }

  /// Saves the installed voice files as one ZIP the person keeps, so a
  /// factory reset (which wipes app data, voice included) restores in a
  /// minute from a file instead of a 123 MB re-download.
  Future<void> _exportVoiceBackup() async {
    if (_voiceBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _voiceBusy = true);
    try {
      final docs = await getApplicationDocumentsDirectory();
      if (!mounted) return;
      final dir = NaturalVoiceManifest.directory(docs);
      final bytes = NaturalVoiceInstaller().exportBackup(dir);
      final saved = await FilePicker.saveFile(
        fileName: 'animai-voice-backup.zip',
        bytes: Uint8List.fromList(bytes),
        mimeType: 'application/zip',
        dialogTitle: l10n.voiceBackupExport,
      );
      if (!mounted) return;
      setState(() => _voiceBusy = false);
      if (saved != null) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.voiceBackupSaved)));
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _voiceBusy = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.voiceBackupFailed)));
    }
  }

  /// Restores the voice from a backup ZIP made by [_exportVoiceBackup]:
  /// only allow-listed file names are written, and a backup missing any
  /// required file is refused whole instead of half-restored.
  Future<void> _importVoiceBackup() async {
    if (_voiceBusy) return;
    final l10n = AppLocalizations.of(context)!;
    final messenger = ScaffoldMessenger.of(context);
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['zip'],
    );
    final path = picked.isEmpty ? null : picked.single.path;
    if (path == null || !mounted) return;
    setState(() => _voiceBusy = true);
    try {
      final file = File(path);
      final length = await file.length();
      if (length > NaturalVoiceInstaller.maxBackupBytes) {
        throw StateError('voice backup is too large ($length bytes)');
      }
      final bytes = await file.readAsBytes();
      final docs = await getApplicationDocumentsDirectory();
      if (!mounted) return;
      final dir = NaturalVoiceManifest.directory(docs);
      await NaturalVoiceInstaller().importBackup(dir, bytes);
      await NaturalVoiceManifest.setEnabled(dir, true);
      if (!mounted) return;
      setState(() {
        _voiceInstalled = true;
        _voiceOn = true;
        _voiceBusy = false;
      });
      messenger.showSnackBar(SnackBar(content: Text(l10n.voiceBackupRestored)));
    } catch (_) {
      if (!mounted) return;
      setState(() => _voiceBusy = false);
      messenger.showSnackBar(SnackBar(content: Text(l10n.voiceBackupFailed)));
    }
  }

  Future<void> _toggleKids(bool on) async {
    final l10n = AppLocalizations.of(context)!;
    final kids = ref.read(kidsModeProvider);
    if (on) {
      final pin =
          await askParentPin(context, title: l10n.pinCreate, confirm: true);
      if (pin == null || !mounted) return;
      final limit = await showDialog<int>(
        context: context,
        builder: (ctx) => SimpleDialog(
          title: Text(l10n.kidsLimitTitle),
          children: [
            for (final m in const [0, 30, 60, 90, 120])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, m),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text(m == 0 ? l10n.kidsNoLimit : l10n.kidsMinutes(m)),
                ),
              ),
          ],
        ),
      );
      if (limit == null) return;
      // `KidsMode._save` swallows a failed write, so the switch would flip to
      // "on" and be off again after a restart. `saveFailed` says so rather
      // than leaving the parent believing a PIN was stored.
      await kids.enable(pin: pin, limitMinutes: limit);
      if (mounted && kids.saveFailed) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      }
    } else {
      final pin = await askParentPin(context, title: l10n.pinForParents);
      if (pin == null || !mounted) return;
      if (!await kids.disable(pin) && mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.pinWrong)));
      } else if (mounted && kids.saveFailed) {
        // The switch just turned off on screen; if the row did not land, the
        // next launch puts the parent right back in kids mode.
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.actionFailed)));
      }
    }
  }

  /// Lets the person choose how long the pet waits before reacting to a tap.
  ///
  /// A four-option list rather than a free slider: the question "how many
  /// milliseconds feels right" is not one anybody can answer, and the useful
  /// range is short. Zero is kept as an explicit option because immediate is
  /// what the app did before this existed, and changing that silently for
  /// everyone would be worse than the problem.
  Future<void> _pickTouchDelay() async {
    final l10n = AppLocalizations.of(context)!;
    const options = <int>[0, 400, 800, 1500];
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.touchDelay),
        children: [
          for (final ms in options)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, ms),
              child: Row(
                children: [
                  Icon(
                    ms == _touchDelayMs
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: 20,
                  ),
                  const SizedBox(width: 12),
                  Text(
                    ms == 0
                        ? l10n.touchDelayNone
                        : '${(ms / 1000).toStringAsFixed(1)}s',
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => _touchDelayMs = chosen);
    await _update((s) => s.touchDelayMs = chosen);
  }

  Future<void> _privacyChoices() async {
    // Forget the stored consent so the form appears on next launch.
    try {
      await ConsentInformation.instance.reset();
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.privacyChoices)),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.confirmDelete),
        content: Text(l10n.deleteAllDataDesc),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // A wipe that fails half-way used to return silently: the screen stayed on
    // Settings with the data still there and nothing said. The work is done in
    // one place so every failure lands on the same words.
    try {
      await _deleteEverything();
    } catch (error) {
      debugPrint('Delete all data failed: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.actionFailed)),
      );
      return;
    }
    if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _deleteEverything() async {
    final notifier = ref.read(petProvider.notifier);
    await notifier.ai.memory.clear();
    // N-09: letters are a separate file, so they need their own wipe. A
    // "delete all data" that leaves a month of the child's words behind is
    // not a delete.
    await LetterStore().clear();
    await ShowTellStore().clear();
    await ref.read(habitsProvider).clear();
    await ref.read(plannerProvider).clear();
    await ref.read(trickProvider).clear();
    await ref.read(diaryProvider).clear();
    await ref.read(learnGameProvider).clear();
    await ref.read(friendsProvider).clear();
    await notifier.ai.jokes.clear();
    // The meaning index lived in its own file and was never wiped here,
    // although `SemanticMemory.clear` has always said it is called by this
    // button. A recall index left behind remembers what the chat does not.
    await notifier.ai.semantic.clear();
    // Medicines are a file, not a row. A reminder that survives a wipe keeps
    // a notification arriving for a person who asked to be forgotten.
    await MedicineStore().clear();
    // Commerce state lives beside the chat files, not inside the pet row.
    // A real wipe removes both the cached store answer and the trial clock.
    await TrialStore.clear();
    await EntitlementStore.clear();
    // Imported documents and the settings row are cleared inside
    // `deleteEverything`, in one transaction with the pet, so there is no
    // window where half the wipe has landed.
    await notifier.deleteAllData();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageMode = ref.watch(appLanguageModeProvider);
    final arabic = Localizations.localeOf(context).languageCode == 'ar';
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.workspace_premium_rounded,
                color: Color(0xFFFFC94A)),
            title: Text(l10n.premiumTitle),
            subtitle: Text(PurchaseService.isPremium
                ? l10n.premiumActive
                : l10n.premiumSubtitle),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const PremiumScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.psychology_rounded),
            title: Text(l10n.brainTitle),
            subtitle: Text(l10n.localAiModelDesc),
            onTap: _openBrain,
          ),
          ListTile(
            leading: const Icon(Icons.theater_comedy_rounded,
                color: Color(0xFFFFC94A)),
            title: Text(l10n.jokeStyle),
            subtitle: Text(ref.read(kidsModeProvider).enabled
                ? l10n.jokeKidsForced
                : _jokeLabel(l10n, _jokeLevel)),
            onTap: ref.read(kidsModeProvider).enabled ? null : _chooseJokeLevel,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.lock_open_rounded),
            title: Text(l10n.freeAnswersTitle),
            subtitle: Text(l10n.freeAnswersDesc),
            value: _freeAnswers,
            onChanged: ref.read(kidsModeProvider).enabled
                ? null
                : (v) => _setFreeAnswers(v),
          ),
          // The value shown is Android's answer, not a stored flag: the person
          // can revoke this in the system settings while the app is closed, and
          // a switch that kept saying "on" after that would be lying about what
          // the app can actually read.
          SwitchListTile(
            secondary: const Icon(Icons.folder_shared_rounded),
            title: Text(l10n.archiveAllFilesTitle),
            subtitle: Text(
              _allFiles ? l10n.archiveAllFilesOn : l10n.archiveAllFilesOff,
            ),
            value: _allFiles,
            onChanged: _setAllFiles,
          ),
          ListTile(
            leading: const Icon(Icons.record_voice_over_rounded,
                color: Color(0xFF7FB2F0)),
            title: Text(l10n.voiceLanguage),
            subtitle: Text(_voiceLanguageLabel(l10n, _voiceLanguage)),
            onTap: _chooseVoiceLanguage,
          ),
          ListTile(
            leading:
                const Icon(Icons.translate_rounded, color: Color(0xFF80CBC4)),
            title: Text(l10n.speakLanguageTitle),
            subtitle: Text(_speakLanguageLabel(l10n)),
            onTap: _chooseSpeakLanguage,
          ),
          ListTile(
            leading:
                const Icon(Icons.graphic_eq_rounded, color: Color(0xFFB39DDB)),
            title: Text(l10n.naturalVoiceTitle),
            subtitle: Text(_voiceBusy
                ? (_voiceProgress >= 0
                    ? l10n.naturalVoiceInstallingPercent(_voiceProgress)
                    : l10n.naturalVoiceInstalling)
                : !_voiceInstalled
                    ? l10n.naturalVoiceDesc
                    : _voiceOn
                        ? l10n.naturalVoiceOn
                        : l10n.naturalVoiceOff),
            trailing: _voiceBusy
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(_voiceOn && _voiceInstalled
                    ? Icons.check_circle_rounded
                    : Icons.download_outlined),
            onTap: _voiceBusy ? null : _configureNaturalVoice,
          ),
          for (final voice in PiperVoiceManifest.voices)
            _piperTile(l10n, voice),
          if (_voiceInstalled)
            ListTile(
              leading:
                  const Icon(Icons.backup_outlined, color: Color(0xFF80CBC4)),
              title: Text(l10n.voiceBackupExport),
              subtitle: Text(l10n.voiceBackupExportDesc),
              onTap: _voiceBusy ? null : _exportVoiceBackup,
            ),
          ListTile(
            leading:
                const Icon(Icons.restore_outlined, color: Color(0xFF80CBC4)),
            title: Text(l10n.voiceBackupImport),
            subtitle: Text(l10n.voiceBackupImportDesc),
            onTap: _voiceBusy ? null : _importVoiceBackup,
          ),
          Consumer(builder: (context, ref, _) {
            final kids = ref.watch(kidsModeProvider);
            return SwitchListTile(
              secondary: const Icon(Icons.child_care_rounded,
                  color: Color(0xFF9BE15D)),
              title: Text(l10n.kidsMode),
              subtitle: Text(!kids.enabled
                  ? l10n.kidsModeDesc
                  : kids.limitMinutes == 0
                      ? l10n.kidsModeOnNoLimit
                      : l10n.kidsModeOn(kids.limitMinutes, kids.minutesToday)),
              value: kids.enabled,
              onChanged: _toggleKids,
            );
          }),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(l10n.renamePet),
            subtitle: Text(ref.watch(petProvider.select((p) => p?.name)) ?? ''),
            onTap: () => _rename(l10n),
          ),
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(l10n.language),
            subtitle: Text(_languageLabels(l10n)[languageMode]!),
            onTap: () => _chooseLanguage(l10n),
          ),
          SwitchListTile(
            secondary: const Icon(Icons.volume_up_outlined),
            title: Text(l10n.soundEffects),
            subtitle: Text(l10n.soundEffectsDesc),
            value: _soundEnabled,
            onChanged: (v) {
              setState(() {
                _soundEnabled = v;
                _soundTouched = true;
                // Turning master on while every sub-channel is off leaves the
                // pet silent and looks like "no sound at all". Re-enable cues.
                if (v && !_cuesEnabled && !_bodyLoopEnabled) {
                  _cuesEnabled = true;
                }
              });
              AudioService.setEnabled(v);
              if (_cuesEnabled) AudioService.setCuesEnabled(true);
              unawaited(_update((s) {
                s.soundEnabled = v;
                if (v && !s.cuesEnabled && !s.bodyLoopEnabled) {
                  s.cuesEnabled = true;
                }
              }));
            },
          ),
          ListTile(
            leading: const Icon(Icons.notifications_active_outlined),
            title: Text(l10n.notifications),
            subtitle: Text(l10n.notificationsDesc),
            onTap: () => NotificationService.requestPermission(),
          ),
          if (Platform.isAndroid)
            SwitchListTile(
              secondary: const Icon(Icons.picture_in_picture_alt_outlined),
              title: Text(l10n.floatingPet),
              subtitle: Text(l10n.floatingPetDesc),
              value: _floatingEnabled,
              onChanged: _toggleFloating,
            ),
          // Ramadan mode is offered only to people reading the app in Arabic.
          if (arabic)
            SwitchListTile(
              secondary: const Icon(Icons.nightlight_round),
              title: Text(l10n.ramadanMode),
              subtitle: Text(l10n.ramadanModeDesc),
              value: _ramadan,
              onChanged: (v) {
                setState(() => _ramadan = v);
                unawaited(_update((s) => s.ramadanMode = v));
              },
            ),
          SwitchListTile(
            secondary: const Icon(Icons.water_drop_outlined),
            title: Text(l10n.windowRain),
            subtitle: Text(l10n.windowRainDesc),
            value: _rain,
            onChanged: (v) {
              setState(() => _rain = v);
              unawaited(_update((s) => s.windowRain = v));
            },
          ),
          const Divider(),
          // `PLAN_SCREENSHOTS_AR.md` §2.4. Above the sensory block on purpose:
          // this is a choice about how the animal behaves, not a comfort
          // setting, and putting it among the accessibility switches would
          // suggest the person needs an accommodation to want quiet.
          ListTile(
            leading: const Icon(Icons.work_outline_rounded),
            title: Text(l10n.companionMode),
            subtitle: Text(_companionMode == 'work'
                ? l10n.companionModeWorkDesc
                : l10n.companionModeCompanionDesc),
            trailing: SegmentedButton<String>(
              segments: [
                ButtonSegment(
                  value: 'companion',
                  label: Text(l10n.companionModeCompanion),
                ),
                ButtonSegment(
                  value: 'work',
                  label: Text(l10n.companionModeWork),
                ),
              ],
              selected: {_companionMode == 'work' ? 'work' : 'companion'},
              showSelectedIcon: false,
              onSelectionChanged: (choice) {
                final value = choice.first;
                setState(() => _companionMode = value);
                unawaited(_update((s) => s.companionMode = value));
              },
            ),
          ),
          const Divider(),
          // The grown-up row. Separate from the companion/work switch above
          // because the two answer different questions: that one is what the
          // animal does unasked, this is what the person sees when they open
          // the app. Tying them together would mean a parent who wants a quiet
          // pet could not get the file-and-diary row, and an adult who wants
          // the row would lose the pet's own greetings.
          SwitchListTile(
            secondary: const Icon(Icons.person_outline_rounded),
            title: Text(l10n.companionModeAdult),
            subtitle: Text(l10n.companionModeAdultDesc),
            value: _adultRow,
            onChanged: (on) {
              setState(() => _adultRow = on);
              unawaited(_update((s) => s.adultRow = on));
            },
          ),
          const Divider(),
          // The sensory block, in one place and phrased as comfort rather than
          // as an accessibility accommodation: a person who needs less motion
          // should not have to identify themselves as needing help to get it.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            child: Text(
              l10n.sensorySettings,
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              l10n.sensorySettingsDesc,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          // `AT-03`: three steps instead of two.
          //
          // The switch this replaces offered "all of it" or "none of it", and
          // for a child who can tolerate slow movement but not fast, neither is
          // a setting they can live with. `reduceMotion` is still written — it
          // is the field older rows already have, and the value 0 here means
          // exactly what that switch meant — but the slider is the control.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const Icon(Icons.animation_outlined),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.motionAmount,
                          style: Theme.of(context).textTheme.bodyLarge),
                      Text(
                        switch (_motionScale) {
                          <= 0.0 => l10n.motionNone,
                          <= 0.5 => l10n.motionHalf,
                          _ => l10n.motionFull,
                        },
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<int>(
              segments: [
                ButtonSegment(value: 0, label: Text(l10n.motionNone)),
                ButtonSegment(value: 1, label: Text(l10n.motionHalf)),
                ButtonSegment(value: 2, label: Text(l10n.motionFull)),
              ],
              selected: {
                _motionScale <= 0.0
                    ? 0
                    : _motionScale <= 0.5
                        ? 1
                        : 2,
              },
              onSelectionChanged: (picked) {
                final value = switch (picked.first) {
                  0 => 0.0,
                  1 => 0.5,
                  _ => 1.0,
                };
                setState(() => _motionScale = value);
                unawaited(_update((s) {
                  s.motionScale = value;
                  // `reduceMotion` is still written: it is the field older rows
                  // already carry, and 0 here means exactly what the binary
                  // switch meant. Writing both keeps anything still reading the
                  // old field from seeing a contradiction.
                  s.reduceMotion = value <= 0.0;
                }));
              },
            ),
          ),
          const SizedBox(height: 8),
          // `AT-04`: pin the room's light instead of letting the sun move it.
          //
          // The window brightening at dusk is a real, unrequested change in the
          // child's environment — the pool of light travels across the floor,
          // the wall colour shifts, and nothing the child did caused it. A
          // switch is the honest control here rather than a slider: the
          // question is "may the room change while I am in it", and the answer
          // is yes or no.
          SwitchListTile(
            secondary: const Icon(Icons.wb_twilight_rounded),
            title: Text(l10n.fixedRoomLight),
            subtitle: Text(l10n.fixedRoomLightDesc),
            value: _roomHour != null,
            onChanged: (v) {
              setState(() => _roomHour = v ? 10 : null);
              unawaited(_update((s) => s.roomHour = v ? 10 : -1));
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.flash_off_outlined),
            title: Text(l10n.dimFlashing),
            subtitle: Text(l10n.dimFlashingDesc),
            value: _dimFlashing,
            onChanged: (v) {
              setState(() => _dimFlashing = v);
              unawaited(_update((s) => s.dimFlashing = v));
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration_outlined),
            title: Text(l10n.hapticsLabel),
            subtitle: Text(l10n.hapticsDesc),
            value: _haptics,
            onChanged: (v) {
              setState(() => _haptics = v);
              unawaited(_update((s) => s.haptics = v));
            },
          ),
          // The two halves of sound, split. A purr is a continuous loop that
          // sits under everything; a bark is a single event. A parent turning
          // the drone off to escape it should not also lose the bark they
          // wanted, and the master switch above still silences both.
          SwitchListTile(
            secondary: const Icon(Icons.record_voice_over_outlined),
            title: Text(l10n.soundCues),
            subtitle: Text(l10n.soundCuesDesc),
            value: _cuesEnabled,
            onChanged: _soundEnabled
                ? (v) {
                    setState(() => _cuesEnabled = v);
                    AudioService.setCuesEnabled(v);
                    unawaited(_update((s) => s.cuesEnabled = v));
                  }
                : null,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.graphic_eq_rounded),
            title: Text(l10n.soundBodyLoop),
            subtitle: Text(l10n.soundBodyLoopDesc),
            value: _bodyLoopEnabled,
            onChanged: _soundEnabled
                ? (v) {
                    setState(() => _bodyLoopEnabled = v);
                    AudioService.setBodyEnabled(v);
                    unawaited(_update((s) => s.bodyLoopEnabled = v));
                  }
                : null,
          ),
          // `AT-05`: the question the two switches above cannot ask. Those
          // decide whether sound is allowed; this decides whether it may
          // arrive unannounced. A child can want the animal to bark on the
          // trick button and still be unable to tolerate it barking at random.
          SwitchListTile(
            secondary: const Icon(Icons.notifications_off_outlined),
            title: Text(l10n.soundSpontaneous),
            subtitle: Text(l10n.soundSpontaneousDesc),
            value: _spontaneousSounds,
            onChanged: _soundEnabled
                ? (v) {
                    setState(() => _spontaneousSounds = v);
                    unawaited(_update((s) => s.spontaneousSounds = v));
                  }
                : null,
          ),
          ListTile(
            leading: const Icon(Icons.touch_app_outlined),
            title: Text(l10n.touchDelay),
            subtitle: Text(l10n.touchDelayDesc),
            trailing: Text(
              _touchDelayMs == 0
                  ? l10n.touchDelayNone
                  : '${(_touchDelayMs / 1000).toStringAsFixed(1)}s',
            ),
            onTap: _pickTouchDelay,
          ),
          _GpuChatTile(
            onChanged: (value) async {
              await ref.read(petProvider.notifier).setPreferGpuChat(value);
              await ref.read(petProvider.notifier).ai.modelChanged();
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.help_outline),
            title: Text(l10n.introReopen),
            subtitle: Text(l10n.introTitle),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const IntroScreen(),
              ),
            ),
          ),
          const StoreLinkCard(),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: Text(l10n.privacyPolicy),
            subtitle: Text(l10n.privacyDescription),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LegalInformationScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.shield_outlined),
            title: Text(l10n.privacyChoices),
            onTap: _privacyChoices,
          ),
          // `AT-16`: the sensory settings are the accessibility configuration,
          // so they are worth a file the parent can keep. Placed beside the
          // privacy row because it is the same promise from the other side:
          // this app's settings leave only if you carry them out yourself.
          ListTile(
            leading: const Icon(Icons.tune_rounded),
            title: Text(l10n.profileTitle),
            subtitle: Text(l10n.profileExplain, maxLines: 2),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const SensoryProfileScreen(),
              ),
            ),
          ),
          // `AT-15`: the week, as numbers, for the parent. Deliberately in
          // settings and not in the calm corner: this is not a tool for the
          // child, and putting it where the child goes would be handing a
          // parent's report to the person it is about.
          ListTile(
            leading: const Icon(Icons.insights_rounded),
            title: Text(l10n.weeklyTitle),
            subtitle: Text(l10n.weeklyDaysRecorded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const WeeklySummaryScreen(),
              ),
            ),
          ),
          // `AT-09`, parent-editability half. The editor is also reachable from
          // the strip's own screen in Calm, but a parent setting the day up does
          // not necessarily start from the child's screen, and a setting that
          // exists in only one place is a setting half the parents never find.
          ListTile(
            leading: const Icon(Icons.event_note_rounded),
            title: Text(l10n.routineEdit),
            subtitle: Text(l10n.routineEditExplain, maxLines: 2),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const RoutineEditorScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: Text(l10n.deleteAllData),
            subtitle: Text(l10n.deleteWarning),
            onTap: () => _confirmDelete(context),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.version),
            subtitle: const Text('$_appVersion ($_buildTag)'),
          ),
          ListTile(
            leading: const Icon(Icons.bug_report_outlined),
            title: Text(l10n.diagnostics),
            subtitle: Text(l10n.diagnosticsDesc),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DiagnosticsScreen(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// GPU preference row: isolates the pet watch to this tile so the rest of
/// Settings never rebuilds when vitals tick every second.
class _GpuChatTile extends ConsumerWidget {
  const _GpuChatTile({required this.onChanged});

  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final prefer = ref.watch(petProvider.select((p) => p?.preferGpuChat));
    return SwitchListTile(
      secondary: const Icon(Icons.speed_outlined),
      title: Text(l10n.fastGpuInference),
      subtitle: Text(l10n.fastGpuInferenceDesc),
      value: prefer ?? false,
      onChanged: prefer == null ? null : onChanged,
    );
  }
}
