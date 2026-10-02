import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../ai/local_model_manager.dart';
import '../../ai/model_install_preflight.dart';
import '../../ai/recommended_models.dart';
import '../../core/utils/app_locale.dart';
import '../../core/utils/diag_log.dart';
import '../../core/utils/keyboard_settle.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_language.dart';
import '../../providers/pet_provider.dart';
import '../../services/audio_service.dart';
import '../../services/floating_service.dart';
import '../../services/model_vault_service.dart';
import '../diagnostics/diagnostics_screen.dart';
import 'legal_information_screen.dart';

/// CI build identifier shown in Settings > Version. Injected with
/// `--dart-define=RAFIQ_BUILD_TAG=<short-sha>` by the debug workflow so a
/// screenshot proves exactly which commit is installed on a device.
const _buildTag = String.fromEnvironment('RAFIQ_BUILD_TAG', defaultValue: 'dev');



String _formatBytes(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

class _DownloadDetail extends StatelessWidget {
  const _DownloadDetail({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon),
      title: Text(label),
      subtitle: Text(value),
    );
  }
}

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _soundEnabled = true;
  bool _soundTouched = false;
  bool _floatingEnabled = false;
  final LocalModelManager _modelManager = LocalModelManager();

  /// Dialog text controllers live as long as this screen, NOT the dialog:
  /// disposing them in the dialog's `finally` runs while the dialog route
  /// is still mounted (exit animation), which corrupts teardown. State
  /// disposal is guaranteed post-unmount.
  final TextEditingController _pathController = TextEditingController();
  final TextEditingController _urlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFloatingStatus();
    _loadSoundSetting();
  }

  Future<void> _loadSoundSetting() async {
    try {
      final settings = await Database.getSettings();
      // A toggle tapped while the row was loading wins over the stale
      // snapshot arriving late.
      if (mounted && !_soundTouched) {
        setState(() => _soundEnabled = settings.soundEnabled);
      }
    } catch (error) {
      debugPrint('Sound setting load failed: $error');
    }
  }

  Future<void> _saveSoundSetting(bool value) async {
    try {
      final settings = await Database.getSettings();
      settings.soundEnabled = value;
      await Database.saveSettings(settings);
    } catch (error) {
      debugPrint('Sound setting save failed: $error');
    }
  }

  @override
  void dispose() {
    _pathController.dispose();
    _urlController.dispose();
    super.dispose();
  }

  Future<void> _loadFloatingStatus() async {
    if (!Platform.isAndroid) return;
    final active = await FloatingService.isActive();
    if (mounted) setState(() => _floatingEnabled = active);
  }

  /// The three choices are shown in the language they name, so switching to
  /// a language the user cannot read in the current UI is still possible.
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final languageMode = ref.watch(appLanguageModeProvider);
    final languageLabels = _languageLabels(l10n);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settings)),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.translate),
            title: Text(l10n.language),
            subtitle: Text(languageLabels[languageMode]!),
            onTap: () => _chooseLanguage(l10n),
          ),
          const Divider(),
          SwitchListTile(
            title: Text(l10n.soundEffects),
            subtitle: Text(l10n.soundEffectsDesc),
            value: _soundEnabled,
            onChanged: (v) {
              setState(() => _soundEnabled = v);
              _soundTouched = true;
              AudioService.setEnabled(v);
              _saveSoundSetting(v);
            },
          ),
          if (Platform.isAndroid)
            SwitchListTile(
              title: Text(l10n.floatingPet),
              subtitle: Text(l10n.floatingPetDesc),
              value: _floatingEnabled,
              onChanged: _toggleFloating,
            ),
          _GpuChatTile(
            onChanged: (value) =>
                ref.read(petProvider.notifier).setPreferGpuChat(value),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.smart_toy_outlined),
            title: Text(l10n.localAiModel),
            subtitle: Text(l10n.localAiModelDesc),
            onTap: _showModelManager,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.delete_forever, color: Colors.red),
            title: Text(l10n.deleteAllData),
            subtitle: Text(l10n.deleteWarning),
            onTap: () => _confirmDelete(context),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.privacy_tip),
            title: Text(l10n.privacyPolicy),
            subtitle: Text(l10n.privacyDescription),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LegalInformationScreen(),
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: Text(l10n.version),
            // Build tag identifies the exact CI commit on-device so a
            // screenshot proves which build is installed. Injected via
            // --dart-define=RAFIQ_BUILD_TAG in CI; 'dev' for local builds.
            subtitle: const Text('1.0.0 ($_buildTag)'),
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

  Future<void> _showModelManager() async {
    DiagLog.event('model-dialog: opening');
    // Dialog text is cleared on every open; controllers themselves stay
    // alive with this State (see field docs) and are never disposed here.
    _pathController.clear();
    _urlController.clear();
    var installed = <String>[];
    PlatformFile? selectedFile;
    ModelStorageReport? storage;
    var vaultEntries = <VaultEntry>[];
    Future<void> Function()? retryAction;
    try {
      installed = await _modelManager.listInstalled();
    } catch (_) {}
    try {
      storage = await _modelManager.storageReport();
    } catch (_) {}
    // Shared vault survives uninstall; best effort (Android 10+ only).
    vaultEntries = await ModelVaultService.listVault();
    if (!mounted) {
      return;
    }
    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final l10n = AppLocalizations.of(dialogContext)!;
          var busy = false;
          var progress = 0;
          String? error;
          // Re-entry guards: every dialog button below awaits async gaps
          // (preflight, keyboard settle) while staying enabled-looking, so
          // a second tap would stack duplicate routes/pops and corrupt the
          // overlay (duplicate GlobalKeys) or tear down mid-animation
          // (InheritedElement._dependents). Flags are set synchronously.
          var dialogClosing = false;

          return StatefulBuilder(
            builder: (context, setDialogState) {
              Future<void> refresh() async {
                try {
                  final models = await _modelManager.listInstalled();
                  final info = await _modelManager.storageReport();
                  if (context.mounted) {
                    setDialogState(() {
                      installed = models;
                      storage = info;
                    });
                  }
                } catch (e) {
                  if (context.mounted) setDialogState(() => error = '$e');
                }
              }

              Future<void> install(Future<void> Function() action) async {
                retryAction = action;
                setDialogState(() {
                  busy = true;
                  progress = 0;
                  error = null;
                });
                try {
                  await action();
                  DiagLog.event('model-install: finished');
                  await refresh();
                } catch (e) {
                  DiagLog.event('model-install: failed');
                  if (context.mounted) setDialogState(() => error = '$e');
                } finally {
                  if (context.mounted) setDialogState(() => busy = false);
                }
              }

              Future<void> refreshVault() async {
                final entries = await ModelVaultService.listVault();
                if (context.mounted) {
                  setDialogState(() => vaultEntries = entries);
                }
              }

              /// Copies an installed model into shared storage
              /// (`Download/RafiqModels`) so it survives app uninstall.
              /// Streams content natively; no multi-hundred-MB Dart buffer.
              Future<void> exportToVault(String fileName) async {
                if (busy) return;
                setDialogState(() {
                  busy = true;
                  error = null;
                  retryAction = null;
                });
                try {
                  final path =
                      await _modelManager.installedFilePath(fileName);
                  await ModelVaultService.exportInstalledModel(
                    sourcePath: path,
                    fileName: fileName,
                    sourceUrl: sourceUrlForFileName(fileName),
                  );
                  DiagLog.event('model-vault: exported $fileName');
                  await refreshVault();
                } catch (e) {
                  DiagLog.event('model-vault: export failed');
                  if (context.mounted) setDialogState(() => error = '$e');
                } finally {
                  if (context.mounted) setDialogState(() => busy = false);
                }
              }

              /// Links a vault file back into the app without downloading:
              /// tries the shared path directly, falls back to the system
              /// file picker (which grants read) when direct access fails.
              Future<void> linkVaultFile(VaultEntry entry) async {
                if (busy) return;
                const base = '/storage/emulated/0/Download/RafiqModels';
                final direct = File('$base/${entry.name}');
                try {
                  if (await direct.exists()) {
                    final probe = await direct.open();
                    await probe.close();
                    DiagLog.event('model-vault: linking ${entry.name}');
                    await install(
                      () => _modelManager.installFromFile(
                        path: direct.path,
                        onProgress: (value) => setDialogState(
                          () => progress = value,
                        ),
                      ),
                    );
                    return;
                  }
                } catch (_) {
                  // Fall through to the system picker below.
                }
                if (!context.mounted) return;
                FocusScope.of(context).unfocus();
                final files = await FilePicker.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: const ['litertlm'],
                );
                final file = files.isEmpty ? null : files.single;
                if (file?.path != null && context.mounted) {
                  DiagLog.event('model-vault: linking picked file');
                  await install(
                    () => _modelManager.installFromFile(
                      path: file!.path!,
                      onProgress: (value) => setDialogState(
                        () => progress = value,
                      ),
                    ),
                  );
                }
              }

              /// Preflight + confirmation + install for any model URL: the
              /// custom URL field and the verified one-tap catalog buttons
              /// share this flow so the Wi-Fi/size warning and cancel path
              /// cannot drift apart.
              Future<void> runUrlInstall(
                String url, {
                ModelType modelType = ModelType.general,
              }) async {
                // Block double-taps during the preflight gap: a stacked
                // second confirmation dialog corrupts the overlay.
                if (busy) return;
                DiagLog.event('model-install: start $url');
                var confirmClosing = false;
                setDialogState(() {
                  busy = true;
                  error = null;
                  // Only install() re-wires Retry; a preflight rejection must
                  // not leave the previous flow's action behind.
                  retryAction = null;
                });
                final preflight =
                    await ModelInstallPreflight.networkUrl(url);
                if (!context.mounted) return;
                if (!preflight.valid) {
                  setDialogState(
                    () {
                      error = preflight.reason;
                      busy = false;
                    },
                  );
                  return;
                }
                final confirmed = await showDialog<bool>(
                  context: context,
                  builder: (confirmationContext) {
                    final size = preflight.sizeBytes == null
                        ? l10n.unknownDownloadSize
                        : _formatBytes(preflight.sizeBytes!);
                    final fileName =
                        Uri.parse(url).pathSegments.last;
                    return AlertDialog(
                      title: Text(l10n.confirmModelDownload),
                      content: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Icon(
                              Icons.download_for_offline_outlined,
                              size: 42,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              fileName.isEmpty
                                  ? l10n.defaultModelFile
                                  : fileName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 12),
                            _DownloadDetail(
                              icon: Icons.data_usage,
                              label: l10n.estimatedDownloadSize,
                              value: size,
                            ),
                            _DownloadDetail(
                              icon: Icons.storage_outlined,
                              label: l10n.modelStorageUsed,
                              value: storage == null
                                  ? l10n.unavailable
                                  : l10n.storageSummary(
                                      storage!.fileCount,
                                      storage!.megabytes,
                                    ),
                            ),
                            _DownloadDetail(
                              icon: Icons.smart_toy_outlined,
                              label: l10n.activeModel,
                              value: _modelManager.activeModelName ?? l10n.none,
                            ),
                            const SizedBox(height: 12),
                            Text(l10n.confirmDownloadBody),
                            if (preflight.warning != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                preflight.warning!,
                                style: const TextStyle(
                                  color: Colors.orange,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      actions: [
                        TextButton(
                          onPressed: () async {
                            if (confirmClosing) return;
                            confirmClosing = true;
                            if (await settleKeyboardForPop(
                                        confirmationContext) &&
                                confirmationContext.mounted) {
                              Navigator.pop(confirmationContext, false);
                            }
                          },
                          child: Text(l10n.cancel),
                        ),
                        FilledButton.icon(
                          onPressed: () async {
                            if (confirmClosing) return;
                            confirmClosing = true;
                            if (await settleKeyboardForPop(
                                        confirmationContext) &&
                                confirmationContext.mounted) {
                              Navigator.pop(confirmationContext, true);
                            }
                          },
                          icon: const Icon(Icons.download),
                          label: Text(l10n.download),
                        ),
                      ],
                    );
                  },
                );
                if (confirmed == true && context.mounted) {
                  await install(
                    () => _modelManager.installFromNetwork(
                      url: url,
                      modelType: modelType,
                      onProgress: (value) => setDialogState(
                        () => progress = value,
                      ),
                    ),
                  );
                } else if (context.mounted) {
                  // Confirmation dismissed without downloading: release
                  // the busy guard set at preflight start.
                  setDialogState(() => busy = false);
                }
              }

              return AlertDialog(
                title: Text(l10n.localAiModel),
                content: SizedBox(
                  width: 420,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(l10n.modelDialogIntro),
                        if (storage != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            l10n.storageLine(
                              l10n.storageSummary(
                                storage!.fileCount,
                                storage!.megabytes,
                              ),
                            ),
                          ),
                        ],
                        Text(
                          l10n.activeModelLine(
                            _modelManager.activeModelName ?? l10n.none,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.recommendedDefault(
                            defaultRecommendedModel.label,
                            defaultRecommendedModel.approxSizeMB,
                          ),
                        ),
                        const SizedBox(height: 4),
                        for (final model in recommendedModels)
                          Text(
                            '• ${model.label} — ~${model.approxSizeMB} MB. ${model.notes}',
                          ),
                        const SizedBox(height: 4),
                        Text(modelStorageGuidance()),
                        const SizedBox(height: 12),
                        Text(
                          l10n.oneTapDownloadsNote,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        for (final model in recommendedModels)
                          if (model.installUrl != null)
                            ListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                '${model.label} (~${model.approxSizeMB} MB)',
                              ),
                              subtitle: Text(model.license),
                              trailing: TextButton(
                                onPressed: busy
                                    ? null
                                    : () async {
                                        FocusScope.of(context).unfocus();
                                        await runUrlInstall(
                                          model.installUrl!,
                                          modelType: model.modelType,
                                        );
                                      },
                                child: Text(l10n.download),
                              ),
                            )
                          else
                            Text(
                              '${model.label}: ${model.notes}',
                              style: const TextStyle(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: busy
                              ? null
                              : () async {
                                  // Close the keyboard before opening system
                                  // UI so focus teardown cannot race the
                                  // dialog route.
                                  FocusScope.of(context).unfocus();
                                  final files = await FilePicker.pickFiles(
                                    type: FileType.custom,
                                    allowedExtensions: const ['litertlm'],
                                  );
                                  final file = files.isEmpty ? null : files.single;
                                  if (file?.path != null && context.mounted) {
                                    setDialogState(() {
                                      selectedFile = file;
                                      _pathController.text = file!.path!;
                                    });
                                  }
                                },
                          icon: const Icon(Icons.folder_open),
                          label: Text(
                            selectedFile == null
                                ? l10n.chooseLocalModel
                                : selectedFile!.name,
                          ),
                        ),
                        ElevatedButton(
                          onPressed: busy || _pathController.text.trim().isEmpty
                              ? null
                              : () {
                                  FocusScope.of(context).unfocus();
                                  install(
                                    () => _modelManager.installFromFile(
                                      path: _pathController.text.trim(),
                                      onProgress: (value) => setDialogState(
                                        () => progress = value,
                                      ),
                                    ),
                                  );
                                },
                          child: Text(l10n.installLocalFile),
                        ),
                        TextField(
                          controller: _urlController,
                          onChanged: (_) => setDialogState(() {}),
                          decoration: InputDecoration(
                            labelText: l10n.modelUrl,
                          ),
                          keyboardType: TextInputType.url,
                        ),
                        ElevatedButton(
                          onPressed: busy || _urlController.text.trim().isEmpty
                              ? null
                              : () async {
                                  // Dismiss the keyboard before the async
                                  // preflight + nested confirmation dialog so
                                  // no focused field survives a route pop.
                                  // Custom URLs install as general type; the
                                  // verified catalog entries below pass their
                                  // own family type.
                                  FocusScope.of(context).unfocus();
                                  await runUrlInstall(
                                      _urlController.text.trim());
                                },
                          child: Text(l10n.downloadAndInstall),
                        ),
                        if (_urlController.text.trim().isNotEmpty)
                          Text(l10n.modelDiskWarning),
                        if (busy) ...[
                          LinearProgressIndicator(value: progress / 100),
                          Text(l10n.progressPercent(progress)),
                          TextButton(
                            onPressed: _modelManager.cancelInstall,
                            child: Text(l10n.cancelInstallation),
                          ),
                        ],
                        if (error != null)
                          ...[
                            Text(error!, style: const TextStyle(color: Colors.red)),
                            if (retryAction != null)
                              TextButton(
                                onPressed: busy ? null : () => install(retryAction!),
                                child: Text(l10n.retry),
                              ),
                          ],
                        const SizedBox(height: 8),
                        Text(l10n.installedModels),
                        if (installed.isEmpty)
                          Text(l10n.noModelInstalled),
                        for (final model in installed)
                          ListTile(
                            dense: true,
                            title: Text(model),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: l10n.saveSharedCopy,
                                  icon: const Icon(Icons.save_alt_outlined),
                                  onPressed: busy
                                      ? null
                                      : () => exportToVault(model),
                                ),
                                IconButton(
                                  tooltip: l10n.deleteModel,
                                  icon: const Icon(Icons.delete_outline),
                                  onPressed: busy
                                      ? null
                                      : () async {
                                          await _modelManager
                                              .uninstall(model);
                                          await refresh();
                                        },
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.sharedModelVault,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text('${l10n.vaultExportNote} ${l10n.vaultReinstallHint}'),
                        if (vaultEntries.isEmpty) Text(l10n.vaultEmpty),
                        for (final entry in vaultEntries)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              formatVaultEntryLabel(
                                entry.name,
                                entry.sizeBytes,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  onPressed: busy
                                      ? null
                                      : () => linkVaultFile(entry),
                                  child: Text(l10n.linkModel),
                                ),
                                IconButton(
                                  tooltip: l10n.deleteVaultCopy,
                                  icon:
                                      const Icon(Icons.delete_outline),
                                  onPressed: busy
                                      ? null
                                      : () async {
                                          await ModelVaultService
                                              .deleteVaultFile(entry.name);
                                          DiagLog.event(
                                              'model-vault: deleted ${entry.name}');
                                          await refreshVault();
                                        },
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () async {
                      // A second tap during the settle gap would pop the
                      // same route twice and corrupt the overlay.
                      if (dialogClosing) return;
                      dialogClosing = true;
                      DiagLog.event('model-dialog: Close tapped');
                      if (await settleKeyboardForPop(dialogContext) &&
                          dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                      }
                    },
                    child: Text(l10n.close),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      // Controllers stay alive with this State (disposed in dispose(),
      // guaranteed post-unmount); only the breadcrumb is logged here.
      DiagLog.event('model-dialog: closed');
    }
  }

  Future<void> _toggleFloating(bool value) async {
    if (value) {
      final granted = await FloatingService.requestPermission();
      if (!granted) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                AppLocalizations.of(context)!.floatingPetPermission,
              ),
            ),
          );
        }
        return;
      }
      await FloatingService.showPet();
      setState(() => _floatingEnabled = true);
    } else {
      await FloatingService.hidePet();
      setState(() => _floatingEnabled = false);
    }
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
    if (confirmed == true) {
      await ref.read(petProvider.notifier).deleteAllData();
      if (context.mounted) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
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
    final pet = ref.watch(petProvider);
    return SwitchListTile(
      title: Text(l10n.fastGpuInference),
      subtitle: Text(l10n.fastGpuInferenceDesc),
      value: pet?.preferGpuChat ?? false,
      onChanged: pet == null ? null : onChanged,
    );
  }
}
