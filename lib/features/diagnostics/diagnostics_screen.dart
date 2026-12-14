import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/chat_fast_path.dart';
import '../../ai/hybrid_recall.dart';
import '../../ai/local_model_manager.dart';
import '../../core/utils/crash_guard.dart';
import '../../core/utils/diag_log.dart';
import '../../core/utils/error_log.dart';
import '../../core/services/ocr_language_detector.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../services/voice_service.dart';

/// CI build identifier, same source as Settings > Version.
const _buildTag =
    String.fromEnvironment('RAFIQ_BUILD_TAG', defaultValue: 'dev');
const _appVersion =
    String.fromEnvironment('RAFIQ_APP_VERSION', defaultValue: '3.0.0');

/// On-device diagnostics: shows the recorded framework error (if any),
/// a breadcrumb timeline of suspicious spots, and model/storage state,
/// with one-tap copy so the report can be pasted straight to the developer.
///
/// Reach it from Settings > Diagnostics. The error file survives red
/// screens (only uninstall wipes it), so reproduce a crash, relaunch,
/// open this screen, copy, paste.
class DiagnosticsScreen extends ConsumerStatefulWidget {
  const DiagnosticsScreen({super.key});

  @override
  ConsumerState<DiagnosticsScreen> createState() => _DiagnosticsScreenState();
}

class _DiagnosticsScreenState extends ConsumerState<DiagnosticsScreen> {
  final LocalModelManager _modelManager = LocalModelManager();
  String? _errorReport;
  String? _asyncReport;
  String _modelSummary = 'Loading…';
  String _recallSummary = 'Loading…';
  String _voiceSummary = 'Loading…';
  bool _loading = true;

  /// The UI language, read in [didChangeDependencies] (localeOf is not
  /// allowed in initState). The listening-language line used to hard-code
  /// `uiArabic: true`, so it reported "listening for: ar" on every phone,
  /// including English ones — the line existed to explain the mic, and it
  /// misled instead.
  bool _uiArabic = false;
  bool _uiArabicRead = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_uiArabicRead) return;
    _uiArabicRead = true;
    _uiArabic = Localizations.localeOf(context).languageCode == 'ar';
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final error = await readLastFrameworkError();
    final asyncError = await readLastAsyncError();
    // The semantic memory is the half of recall that is not a scorer, so it is
    // read from the live service rather than guessed. Reading it here also
    // triggers its lazy load, which is what makes the line say "active" only
    // once a vector actually exists.
    final recall = describeRecall(
      semantic: ref.read(petProvider.notifier).ai.semantic,
    );
    // The listening language is the other half of "why does the mic not hear
    // me": it is a policy decision, not a setting the person can see, so the
    // diagnostics screen is where it becomes visible.
    final voice = VoiceService.instance;
    final language = voice.plannedListeningLanguage(uiArabic: _uiArabic);
    // The brain actually answering chat: the GGUF catalog id when the
    // llamadart engine is selected, else the plugin spec name. Reading
    // the plugin spec alone reported the old LiteRT model as active
    // while chat ran on llama.cpp.
    final effectiveModel =
        ref.read(petProvider.notifier).ai.localChat.activeModelId ??
            _modelManager.activeModelName ??
            'none';
    var modelSummary = 'Active model: $effectiveModel';
    try {
      final installed = await _modelManager.listInstalled();
      final storage = await _modelManager.storageInfo();
      modelSummary = 'Active model: $effectiveModel\n'
          'Installed: ${installed.isEmpty ? 'none' : installed.join(', ')}\n'
          'Storage: ${storage.totalSizeMB.toStringAsFixed(1)} MB in ${storage.totalFiles} file(s)';
    } catch (_) {
      modelSummary += '\nInstalled/storage: unavailable';
    }
    if (!mounted) return;
    setState(() {
      _errorReport = error;
      _asyncReport = asyncError;
      _modelSummary = modelSummary;
      _recallSummary = recall;
      _voiceSummary = 'listening for: $language\n'
          'spoken command language: ${voice.voiceLanguage}\n'
          'speech gate last turn: ${voice.lastSpeechGate.value.toStringAsFixed(3)} '
          '(room ${voice.lastNoiseFloor.value.toStringAsFixed(3)})\n'
          'page reading: ${OcrLanguageStats.describe()}';
      _loading = false;
    });
  }

  String _buildReport() {
    final buffer = StringBuffer()
      ..writeln('AnimAi diagnostics — $_appVersion ($_buildTag)')
      ..writeln('Captured: ${DateTime.now().toIso8601String()}')
      ..writeln()
      ..writeln('--- model ---')
      ..writeln(_modelSummary)
      ..writeln()
      ..writeln('--- fast path ---')
      ..writeln(
          'answered without inference: ${ChatFastPath.answered} of ${ChatFastPath.seen} message(s)')
      ..writeln()
      ..writeln('--- recall ---')
      ..writeln(_recallSummary)
      ..writeln()
      ..writeln('--- voice ---')
      ..writeln(_voiceSummary)
      ..writeln()
      ..writeln('--- events (oldest first) ---');
    final events = DiagLog.snapshot();
    if (events.isEmpty) {
      buffer.writeln('(no events recorded this session)');
    } else {
      for (final event in events) {
        buffer.writeln('[${event.time.toIso8601String()}] ${event.message}');
      }
    }
    buffer
      ..writeln()
      ..writeln('--- last framework error ---')
      ..writeln(_errorReport ?? '(none recorded)')
      ..writeln()
      ..writeln('--- last uncaught async error ---')
      ..writeln(_asyncReport ?? '(none recorded)');
    return buffer.toString();
  }

  Future<void> _copyReport() async {
    final report = _buildReport();
    await Clipboard.setData(ClipboardData(text: report));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(AppLocalizations.of(context)!.diagnosticsCopied),
      ),
    );
  }

  Future<void> _clearAll() async {
    await clearLastFrameworkError();
    await clearLastAsyncError();
    DiagLog.clear();
    if (!mounted) return;
    setState(() {
      _errorReport = null;
      _asyncReport = null;
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context)!.diagnosticsCleared)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final events = DiagLog.snapshot();
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.diagnostics),
        actions: [
          IconButton(
            tooltip: l10n.copyReport,
            icon: const Icon(Icons.copy),
            onPressed: _loading ? null : _copyReport,
          ),
          IconButton(
            tooltip: l10n.clear,
            icon: const Icon(Icons.delete_outline),
            onPressed: _loading ? null : _clearAll,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  l10n.diagnosticsIntro,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                Text(l10n.diagnosticsBuild,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                SelectableText('${l10n.version} $_appVersion ($_buildTag)'),
                const SizedBox(height: 12),
                Text(l10n.diagnosticsModel,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(_modelSummary),
                const SizedBox(height: 12),
                const Text('Recall',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(_recallSummary),
                const SizedBox(height: 12),
                const Text('Voice',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(_voiceSummary),
                const SizedBox(height: 12),
                Text(l10n.diagnosticsEvents(events.length),
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                if (events.isEmpty)
                  const SelectableText('(no events recorded this session)')
                else
                  SelectableText(
                    events
                        .map(
                            (e) => '[${e.time.toIso8601String()}] ${e.message}')
                        .join('\n'),
                    style:
                        const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  ),
                const SizedBox(height: 12),
                Text(l10n.lastFrameworkError,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(
                  _errorReport ?? '(none recorded)',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                const SizedBox(height: 12),
                Text(l10n.lastAsyncError,
                    style: const TextStyle(fontWeight: FontWeight.bold)),
                SelectableText(
                  _asyncReport ?? '(none recorded)',
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _copyReport,
                  icon: const Icon(Icons.copy),
                  label: Text(l10n.copyFullReport),
                ),
              ],
            ),
    );
  }
}
