import 'dart:async';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../ai/embedding_catalog.dart';
import '../../ai/embedding_runtime.dart';
import '../../ai/local_model_manager.dart';
import '../../ai/recommended_models.dart';
import '../../core/utils/diag_log.dart';
import '../../data/database.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../services/model_vault_service.dart';
import '../../services/purchase_service.dart';
import '../premium/limit_sheet.dart';

/// "Pet brain": the friendly face of local model management. One card per
/// curated model, one button each; file/URL/vault tools live under
/// "Advanced" for people who want them.
class BrainScreen extends ConsumerStatefulWidget {
  const BrainScreen({super.key});

  @override
  ConsumerState<BrainScreen> createState() => _BrainScreenState();
}

class _BrainScreenState extends ConsumerState<BrainScreen> {
  final LocalModelManager _manager = LocalModelManager();
  final TextEditingController _url = TextEditingController();
  List<String> _installed = <String>[];

  /// Catalog id of the chosen GGUF brain, when one is selected. The
  /// plugin spec alone cannot represent it (llama.cpp brains never
  /// enter the plugin registry), so active-state derives from here
  /// first and the plugin spec only when no GGUF is chosen.
  String? _activeGgufId;
  List<VaultEntry> _vault = <VaultEntry>[];
  String? _busyId;
  int _progress = 0;
  bool _verifying = false;
  bool _swapModels = true;
  String? _error;
  bool _memoryInstalled = false;
  int _memoryLines = 0;
  int _memoryProgress = 0;
  bool _memoryBusy = false;
  String? _memoryError;

  /// Bumped when the active brain changes, including the plugin's async
  /// restore after a cold start. This screen used to read
  /// `activeModelFileName` only when something else happened to rebuild it,
  /// so opening it early after launch could show "Basic (built in)" while a
  /// real brain was about to become active a second later.
  ValueNotifier<int>? _modelRevision;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _modelRevision = ref.read(petProvider.notifier).ai.localChat.revision
      ..addListener(_onModelRevision);
  }

  void _onModelRevision() {
    if (mounted) unawaited(_refresh());
  }

  @override
  void dispose() {
    _modelRevision?.removeListener(_onModelRevision);
    _url.dispose();
    super.dispose();
  }

  Future<void> _setSwapModels(bool value) async {
    try {
      final settings = await Database.getSettings();
      settings.swapModels = value;
      await Database.saveSettings(settings);
    } catch (error) {
      debugPrint('swap preference save failed: $error');
    }
  }

  Future<void> _refresh() async {
    try {
      final settings = await Database.getSettings();
      if (mounted) setState(() => _swapModels = settings.swapModels);

      // Prune before listing: an entry whose bytes are gone (the plugin's
      // registry outlives the file when a picker install's cache is cleared)
      // would otherwise show "Installed" forever, and `listInstalled` alone
      // hides it without ever removing it. Doing it here means opening this
      // screen once heals the registry.
      await _manager.pruneStale();
      final installed = await _manager.listInstalled();
      final vault = await ModelVaultService.listVault();
      final activeGguf = await _manager.activeGguf();
      if (!mounted) return;
      setState(() {
        _activeGgufId = activeGguf?.id;
        _installed = installed;
        _vault = vault;
        _memoryInstalled = hasInstalledEmbeddingModel();
        _memoryLines = ref.read(petProvider.notifier).ai.semantic.length;
      });
    } catch (_) {}
  }

  String _friendlyError(Object e, AppLocalizations l10n) {
    if (e is SocketException) return l10n.errNoInternet;
    if (e is ModelIntegrityException) return l10n.errIntegrity;
    if (e is FormatException) return e.message;
    final text = '$e'.toLowerCase();
    if (text.contains('socket') ||
        text.contains('host') ||
        text.contains('network')) {
      return l10n.errNoInternet;
    }
    if (text.contains('cancel')) return '';
    return l10n.errGeneric;
  }

  Future<void> _run(String id, Future<void> Function() action) async {
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busyId = id;
      _progress = 0;
      _verifying = false;
      _error = null;
    });
    try {
      await action();
      DiagLog.event('brain: $id installed');
      await ref.read(petProvider.notifier).ai.modelChanged();
    } catch (e) {
      DiagLog.event('brain: $id failed');
      final message = _friendlyError(e, l10n);
      if (mounted) setState(() => _error = message.isEmpty ? null : message);
    } finally {
      if (mounted) {
        setState(() {
          _busyId = null;
          _verifying = false;
        });
      }
      await _refresh();
    }
  }

  Future<void> _install(ModelRecommendation model) async {
    final l10n = AppLocalizations.of(context)!;
    // P-02: the downloaded brain is AnimAi+. The screen stays fully readable
    // and the free app keeps answering from the phone, so this gate is checked
    // at the moment of download rather than at the door - hiding the page would
    // take away the explanation of what the brain does.
    if (!PurchaseService.hasAccess) {
      await offerPremium(context, feature: l10n.premiumLimitBrain);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.download_for_offline_outlined, size: 40),
        title: Text(l10n.brainConfirmTitle(model.label)),
        content: Text(
          '${l10n.brainConfirmBody(model.approxSizeMB)}\n\n${model.license}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.download),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // The dialog is async, so another card's operation may have started while
    // it was open. Checking the lock only when the button was tapped is a
    // time-of-check hole; re-check after every await.
    if (_busyId != null) return;
    if (model.isGguf) {
      // GGUF brains install through our own downloader (hash-pinned),
      // then become active on the llamadart engine immediately.
      await _run(model.id, () async {
        await _manager.installGgufFromNetwork(
          url: model.installUrl!,
          fileName: model.fileName,
          expectedSha256: model.sha256,
          expectedBytes: model.sizeBytes,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
          onVerifying: () {
            if (mounted) setState(() => _verifying = true);
          },
        );
        await _manager.activateGguf(model.fileName);
        await ref.read(petProvider.notifier).ai.refreshEngineFromActiveModel();
      });
      return;
    }
    await _run(
      model.id,
      () => _manager.installFromNetwork(
        url: model.installUrl!,
        modelType: model.modelType,
        expectedSha256: model.sha256,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onVerifying: () {
          if (mounted) setState(() => _verifying = true);
        },
      ),
    );
  }

  /// Makes an installed model the active brain, without deleting anything.
  Future<void> _activate(String fileName) async {
    // Two model operations at once is how the native engine gets swapped under
    // a running download or delete. The card stays enabled-looking, so the guard
    // has to live here rather than only at the button.
    if (_busyId != null) return;
    setState(() => _busyId = 'activate');

    // Close any open chat session before switching the native model. Switching
    // while generation/session holds the engine can crash on some devices.
    await ref.read(petProvider.notifier).ai.modelChanged();
    await _run('activate', () async {
      if (fileName.toLowerCase().endsWith('.gguf')) {
        await _manager.activateGguf(fileName);
        await ref.read(petProvider.notifier).ai.refreshEngineFromActiveModel();
        return;
      }
      final present = await _manager.isPresent(fileName);
      if (!present) {
        throw StateError('Model file not found on device: $fileName');
      }
      await _manager.activate(fileName);
    });
    await ref.read(petProvider.notifier).ai.modelChanged();
  }

  Future<void> _delete(String fileName) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await _confirm(l10n.brainDeleteConfirm);
    if (!ok) return;
    // Close the chat session first so the engine is not holding the file.
    await ref.read(petProvider.notifier).ai.modelChanged();
    try {
      await _manager.uninstall(fileName);
    } catch (_) {}
    // Deleting the active GGUF brain falls back to the plugin engine.
    await ref.read(petProvider.notifier).ai.refreshEngineFromActiveModel();
    await ref.read(petProvider.notifier).ai.modelChanged();
    await _refresh();
  }

  Future<bool> _confirm(String message) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(l10n.delete),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _installMemory() async {
    final l10n = AppLocalizations.of(context)!;
    final model = defaultEmbeddingModel;
    final tokenController = TextEditingController();
    final token = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.vpn_key_outlined, size: 40),
        title: Text(l10n.brainMemoryTokenTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.brainMemoryTokenBody),
            const SizedBox(height: 12),
            TextField(
              controller: tokenController,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: l10n.brainMemoryTokenField,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, tokenController.text.trim()),
            child: Text(l10n.brainMemoryUse),
          ),
        ],
      ),
    );
    tokenController.dispose();
    if (token == null || token.isEmpty) return;
    if (!mounted) return;

    setState(() {
      _memoryBusy = true;
      _memoryProgress = 0;
      _memoryError = null;
    });
    try {
      await installEmbeddingModel(
        model: model,
        hfToken: token,
        onModelProgress: (p) {
          if (mounted) setState(() => _memoryProgress = p);
        },
      );
      // The pet's semantic memory caches "no model" on first use; without this
      // a 171 MB download would leave it inert until the app restarted.
      ref.read(petProvider.notifier).ai.semantic.invalidate();
      DiagLog.event('brain: memory brain installed');
    } catch (error) {
      final message = _friendlyError(error, l10n);
      if (mounted) {
        setState(() => _memoryError = message.isEmpty ? null : message);
      }
    } finally {
      if (mounted) setState(() => _memoryBusy = false);
      await _refresh();
    }
  }

  Future<void> _deleteMemory() async {
    final l10n = AppLocalizations.of(context)!;
    if (!await _confirm(l10n.brainMemoryDeleteConfirm)) return;
    setState(() => _memoryBusy = true);
    try {
      await uninstallEmbeddingModel();
      ref.read(petProvider.notifier).ai.semantic.invalidate();
    } catch (_) {
    } finally {
      if (mounted) setState(() => _memoryBusy = false);
      await _refresh();
    }
  }

  Future<void> _pickFile() async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['litertlm', 'gguf'],
    );
    final path = files.isEmpty ? null : files.single.path;
    if (path == null || !mounted) return;
    if (path.toLowerCase().endsWith('.gguf')) {
      final name = path.split(Platform.pathSeparator).last;
      final known = recommendationForFileName(name);
      await _run('file', () async {
        await _manager.installGgufFromFile(
          path: path,
          expectedSha256: known?.sha256,
        );
        await _manager.activateGguf(name);
        await ref.read(petProvider.notifier).ai.refreshEngineFromActiveModel();
      });
      return;
    }
    await _run(
        'file',
        () => _manager.installFromFile(
              path: path,
              onProgress: (p) {
                if (mounted) setState(() => _progress = p);
              },
            ));
  }

  Future<void> _installUrl() async {
    final url = _url.text.trim();
    if (url.isEmpty) return;
    FocusScope.of(context).unfocus();
    await _run(
        'url',
        () => _manager.installFromNetwork(
              url: url,
              onProgress: (p) {
                if (mounted) setState(() => _progress = p);
              },
            ));
  }

  Future<void> _export(String fileName) async {
    await _run('export', () async {
      final path = await _manager.installedFilePath(fileName);
      await ModelVaultService.exportInstalledModel(
        sourcePath: path,
        fileName: fileName,
        sourceUrl: sourceUrlForFileName(fileName),
      );
    });
  }

  Future<void> _link(VaultEntry entry) async {
    // Scoped storage usually hides files from a previous install, so the
    // system picker (which grants access) is the reliable path.
    await _pickFile();
  }

  String _tierLabel(AppLocalizations l10n, ModelTier tier) => switch (tier) {
        ModelTier.light => l10n.tierLight,
        ModelTier.smart => l10n.tierSmart,
        ModelTier.genius => l10n.tierGenius,
      };

  IconData _tierIcon(ModelTier tier) => switch (tier) {
        ModelTier.light => Icons.eco_outlined,
        ModelTier.smart => Icons.psychology_outlined,
        ModelTier.genius => Icons.auto_awesome,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final activeFile = _manager.activeModelFileName;
    // The chosen brain is the GGUF selection when one exists; the plugin
    // spec only counts when no GGUF is selected. (Reading the plugin
    // spec alone made an active GGUF brain look inactive forever.)
    final active = _activeGgufId != null
        ? (modelById(_activeGgufId!)?.label ?? _activeGgufId!)
        : activeFile == null
            ? l10n.brainBasic
            : (recommendationForFileName(activeFile)?.label ?? activeFile);

    return Scaffold(
      appBar: AppBar(title: Text(l10n.brainTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(l10n.brainSubtitle),
          const SizedBox(height: 8),
          Chip(
            avatar: const Icon(Icons.memory, size: 18),
            label: Text(l10n.brainCurrent(active)),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(_error!,
                  style: const TextStyle(color: Colors.redAccent)),
            ),
          const SizedBox(height: 8),
          for (final model in recommendedModels)
            _ModelCard(
              model: model,
              tier: _tierLabel(l10n, model.tier),
              icon: _tierIcon(model.tier),
              installed: _installed.contains(model.fileName),
              active: model.isGguf
                  ? _activeGgufId == model.id
                  : _activeGgufId == null && activeFile == model.fileName,
              busy: _busyId == model.id,
              anyBusy: _busyId != null,
              progress: _progress,
              verifying: _verifying,
              l10n: l10n,
              onInstall: () => _install(model),
              onDelete: () => _delete(model.fileName),
              onActivate: () => _activate(model.fileName),
              onCancel: _manager.cancelInstall,
            ),
          const SizedBox(height: 8),
          _MemoryBrainCard(
            installed: _memoryInstalled,
            busy: _memoryBusy,
            progress: _memoryProgress,
            error: _memoryError,
            detail: l10n.brainMemoryInstalled(
              _memoryLines,
              defaultEmbeddingModel.dimensions,
            ),
            l10n: l10n,
            onInstall: () => _installMemory(),
            onDelete: () => _deleteMemory(),
          ),
          const SizedBox(height: 8),
          ExpansionTile(
            title: Text(l10n.brainAdvanced),
            childrenPadding: const EdgeInsets.symmetric(horizontal: 8),
            children: [
              // Phase 2 of the plan: the router may load the model a long-form
              // task deserves. Off pins whichever model the person picked,
              // because a reload before a diary page costs several seconds of
              // blank screen, and refusing that is a fair thing to do.
              SwitchListTile(
                secondary: const Icon(Icons.swap_horiz_rounded),
                title: Text(l10n.brainSwapModels),
                subtitle: Text(l10n.brainSwapModelsDesc),
                value: _swapModels,
                onChanged: (v) {
                  setState(() => _swapModels = v);
                  unawaited(_setSwapModels(v));
                },
              ),
              ListTile(
                leading: const Icon(Icons.folder_open),
                title: Text(l10n.chooseLocalModel),
                onTap: _busyId == null ? _pickFile : null,
              ),
              TextField(
                controller: _url,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: l10n.modelUrl),
              ),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  onPressed: _busyId == null ? _installUrl : null,
                  child: Text(l10n.downloadAndInstall),
                ),
              ),
              if (_busyId == 'file' || _busyId == 'url' || _busyId == 'export')
                LinearProgressIndicator(value: _progress / 100),
              const Divider(),
              Text(l10n.installedModels,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              if (_installed.isEmpty) Text(l10n.noModelInstalled),
              for (final file in _installed)
                ListTile(
                  dense: true,
                  title: Text(file),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: l10n.saveSharedCopy,
                        icon: const Icon(Icons.save_alt_outlined),
                        onPressed: _busyId == null ? () => _export(file) : null,
                      ),
                      IconButton(
                        tooltip: l10n.deleteModel,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: _busyId == null ? () => _delete(file) : null,
                      ),
                    ],
                  ),
                ),
              const Divider(),
              Text(l10n.sharedModelVault,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              Text('${l10n.vaultExportNote} ${l10n.vaultReinstallHint}'),
              if (_vault.isEmpty) Text(l10n.vaultEmpty),
              for (final entry in _vault)
                ListTile(
                  dense: true,
                  title: Text(
                    '${entry.name} (~${(entry.sizeBytes / (1024 * 1024)).round()} MB)',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextButton(
                        onPressed: _busyId == null ? () => _link(entry) : null,
                        child: Text(l10n.linkModel),
                      ),
                      IconButton(
                        tooltip: l10n.deleteVaultCopy,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: _busyId == null
                            ? () async {
                                if (!await _confirm(l10n.brainDeleteConfirm)) {
                                  return;
                                }
                                await ModelVaultService.deleteVaultFile(
                                    entry.name);
                                await _refresh();
                              }
                            : null,
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
            ],
          ),
        ],
      ),
    );
  }
}

/// The second kind of brain, shown apart from the chat models.
///
/// Kept out of the [_ModelCard] list on purpose: an embedding model cannot
/// answer a message, so offering it beside "Use this" chat brains would be a
/// promise it cannot keep. What it buys is the one thing word matching cannot
/// do — finding "the work is exhausting" from "my manager piles it on".
class _MemoryBrainCard extends StatelessWidget {
  const _MemoryBrainCard({
    required this.installed,
    required this.busy,
    required this.progress,
    required this.error,
    required this.detail,
    required this.l10n,
    required this.onInstall,
    required this.onDelete,
  });

  final bool installed;
  final bool busy;
  final int progress;
  final String? error;
  final String detail;
  final AppLocalizations l10n;
  final VoidCallback onInstall;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final model = defaultEmbeddingModel;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF8AB4F8), width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.hub_outlined, color: Color(0xFF8AB4F8)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.brainMemoryTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                // The size badge is the same shape of problem as the tier badge
                // above: a fixed-width child beside an expanding label.
                Flexible(
                  child: Text(
                    '${model.approxSizeMB} MB',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12, color: Colors.white70),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(l10n.brainMemoryBody),
            const SizedBox(height: 4),
            Text(
              installed ? detail : l10n.brainMemoryNotInstalled,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
            if (error != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  error!,
                  style: const TextStyle(fontSize: 12, color: Colors.redAccent),
                ),
              ),
            const SizedBox(height: 10),
            if (busy) ...[
              LinearProgressIndicator(value: progress / 100),
              const SizedBox(height: 6),
              Text(l10n.brainDownloading(progress)),
            ] else
              Row(
                children: [
                  if (installed)
                    OutlinedButton.icon(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline, size: 18),
                      label: Text(l10n.brainMemoryDelete),
                    )
                  else
                    FilledButton.icon(
                      onPressed: onInstall,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(l10n.brainMemoryInstall),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _ModelCard extends StatelessWidget {
  const _ModelCard({
    required this.model,
    required this.tier,
    required this.icon,
    required this.installed,
    required this.active,
    required this.busy,
    required this.anyBusy,
    required this.progress,
    required this.verifying,
    required this.l10n,
    required this.onInstall,
    required this.onDelete,
    required this.onActivate,
    required this.onCancel,
  });

  final ModelRecommendation model;
  final String tier;
  final IconData icon;
  final bool installed;
  final bool active;
  final bool busy;
  final bool anyBusy;
  final int progress;
  final bool verifying;
  final AppLocalizations l10n;
  final VoidCallback onInstall;
  final VoidCallback onDelete;
  final VoidCallback onActivate;
  final VoidCallback onCancel;

  /// The runtime label shown on each card.
  ///
  /// Honest rather than flattering: every catalog entry is a `.litertlm` file
  /// and the app registers one engine, so the string says so instead of naming
  /// a backend the file is not built for.
  String _runtimeOf(ModelRecommendation model) =>
      model.isGguf ? 'llama.cpp' : 'LiteRT-LM';

  @override
  Widget build(BuildContext context) {
    final recommended = model.id == defaultRecommendedModelId;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: recommended
            ? const BorderSide(color: Color(0xFFFFB870), width: 1.5)
            : BorderSide.none,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: const Color(0xFFFFB870)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    model.label,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                ),
                // Flexible, not a bare Text: the tier badge has a fixed natural
                // width and at the largest font the label beside it was
                // squeezed to nothing, which overflowed the row by 193dp.
                Flexible(
                  child: Text(tier,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 12, color: Colors.white70)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(model.notes),
            const SizedBox(height: 4),
            Text(
              l10n.brainWhereUsed,
              style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFFFB870)),
            ),
            Text(
              model.can(ModelCapability.longForm)
                  ? '${l10n.brainWhereUsedBody} ${l10n.brainWhereUsedLongForm}'
                  : l10n.brainWhereUsedBody,
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.brainRuntime(_runtimeOf(model), model.params),
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.brainSize(model.approxSizeMB, model.minRamGB),
              style: const TextStyle(fontSize: 12, color: Colors.white70),
            ),
            const SizedBox(height: 10),
            if (busy) ...[
              LinearProgressIndicator(value: verifying ? null : progress / 100),
              const SizedBox(height: 6),
              Row(
                children: [
                  Expanded(
                    child: Text(verifying
                        ? l10n.brainVerifying
                        : l10n.brainDownloading(progress)),
                  ),
                  if (!verifying)
                    TextButton(onPressed: onCancel, child: Text(l10n.cancel)),
                ],
              ),
            ] else
              Row(
                children: [
                  if (active)
                    Chip(
                      avatar: const Icon(Icons.check_circle,
                          size: 18, color: Colors.greenAccent),
                      label: Text(l10n.brainActive),
                    )
                  else if (installed)
                    // Installed but not selected: the app used to offer no way
                    // back to a brain the user already had, because the active
                    // model was simply whichever was installed last. This is
                    // that way back.
                    OutlinedButton.icon(
                      onPressed: anyBusy ? null : onActivate,
                      icon: const Icon(Icons.swap_horiz, size: 18),
                      label: Text(l10n.brainUseThis),
                    )
                  else
                    FilledButton.icon(
                      onPressed: anyBusy ? null : onInstall,
                      icon: const Icon(Icons.download_rounded),
                      label: Text(l10n.brainInstall),
                    ),
                  const Spacer(),
                  if (installed)
                    IconButton(
                      tooltip: l10n.deleteModel,
                      onPressed: anyBusy ? null : onDelete,
                      icon: const Icon(Icons.delete_outline),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
