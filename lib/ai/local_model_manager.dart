import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'model_install_preflight.dart';
import 'recommended_models.dart';

/// Thrown when a downloaded model does not match its published hash.
class ModelIntegrityException implements Exception {
  const ModelIntegrityException(this.fileName);
  final String fileName;
  @override
  String toString() => 'Model file failed its integrity check: $fileName';
}

/// App-facing model management boundary.
///
/// No method downloads anything implicitly. Installation only happens after an
/// explicit call from the settings UI, and every install can be cancelled.
class LocalModelManager {
  LocalModelManager({
    Future<String> Function(String fileName)? resolvePath,
    Future<List<String>> Function()? listInstalledFn,
    Future<void> Function(String modelId)? uninstallFn,
  })  : _resolvePath = resolvePath ?? FlutterGemma.getModelPath,
        _listInstalledFn = listInstalledFn ?? FlutterGemma.listInstalledModels,
        _uninstallFn = uninstallFn ?? FlutterGemma.uninstallModel;

  final Future<String> Function(String fileName) _resolvePath;
  final Future<List<String>> Function() _listInstalledFn;
  final Future<void> Function(String modelId) _uninstallFn;
  CancelToken? _cancelToken;

  /// Every installed model, by id, **only if its bytes are still there**.
  ///
  /// The plugin's registry is metadata, not a filesystem. `listInstalledModels`
  /// is documented as reporting what was installed, and `getModelPath` is
  /// documented as "computed, not stat-ed — it is returned even if nothing is
  /// installed there". An install from the file picker registers the file
  /// *where it already lives* without copying it, so anything that clears the
  /// cache — or the picker's own temporary directory — leaves a registry entry
  /// pointing at nothing.
  ///
  /// That combination is how a phone ends up claiming "Installed" for a brain
  /// that stopped existing days ago, and how the long-form router can be told a
  /// model is available when it cannot be loaded. Every caller of this method
  /// wants a model it can actually open, so the existence check belongs here,
  /// at the boundary, rather than being repeated (and eventually forgotten) by
  /// each screen.
  Future<List<String>> listInstalled() async {
    final ids = await _listInstalledFn();
    final present = <String>[];
    for (final id in ids) {
      if (await isPresent(id)) present.add(id);
    }
    return present;
  }

  /// Whether [fileName]'s bytes exist on the device right now.
  ///
  /// A resolution failure counts as absent: the app cannot load what it cannot
  /// locate, and a thrown path lookup is not a reason to keep advertising a
  /// brain.
  Future<bool> isPresent(String fileName) async {
    try {
      await installedFilePath(fileName);
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Registry entries whose bytes are gone: metadata with no model behind it.
  Future<List<String>> staleEntries() async {
    final ids = await _listInstalledFn();
    final stale = <String>[];
    for (final id in ids) {
      if (!await isPresent(id)) stale.add(id);
    }
    return stale;
  }

  /// Deletes the metadata of models whose bytes are gone, and returns what was
  /// removed.
  ///
  /// Without this the registry never empties: each abandoned install leaves an
  /// entry that survives every restart, and the storage screen keeps counting
  /// a model that is not there. Removing metadata only — the bytes are already
  /// gone, and a stuck entry must not stop the rest from being cleaned.
  Future<List<String>> pruneStale() async {
    final stale = await staleEntries();
    for (final id in stale) {
      try {
        await _uninstallFn(id);
      } catch (_) {
        // Already unusable; a failure here is not worth blocking the UI on.
      }
    }
    return stale;
  }

  Future<StorageStats> storageInfo() => FlutterGemma.getStorageInfo();

  String? get activeModelName => FlutterGemma.activeModelSpec?.name;

  String? get activeModelFileName {
    final files = FlutterGemma.activeModelSpec?.files;
    return files == null || files.isEmpty ? null : files.first.filename;
  }

  Future<void> installFromFile({
    required String path,
    void Function(int progress)? onProgress,
    ModelType? modelType,
  }) async {
    final preflight = await ModelInstallPreflight.localFile(path);
    preflight.throwIfInvalid();
    final name = path.split(Platform.pathSeparator).last;
    final known = recommendationForFileName(name);
    await _install(
      FlutterGemma.installModel(
        modelType: modelType ?? known?.modelType ?? ModelType.general,
        fileType: ModelFileType.litertlm,
      ).fromFile(path),
      onProgress: onProgress,
    );
  }

  /// Downloads [url]. When [expectedSha256] is given the file is hashed after
  /// download and uninstalled again if it does not match.
  Future<void> installFromNetwork({
    required String url,
    String? token,
    void Function(int progress)? onProgress,
    void Function()? onVerifying,
    ModelType modelType = ModelType.general,
    String? expectedSha256,
  }) async {
    final preflight = await ModelInstallPreflight.networkUrl(url);
    preflight.throwIfInvalid();
    await _install(
      FlutterGemma.installModel(
        modelType: modelType,
        fileType: ModelFileType.litertlm,
      ).fromNetwork(url, token: token),
      onProgress: onProgress,
    );
    if (expectedSha256 == null) return;
    final fileName = Uri.parse(url).pathSegments.last;
    onVerifying?.call();
    final path = await installedFilePath(fileName);
    final actual = await sha256OfFile(path);
    if (actual != expectedSha256.toLowerCase()) {
      try {
        await FlutterGemma.uninstallModel(fileName);
      } catch (_) {}
      throw ModelIntegrityException(fileName);
    }
  }

  /// Streams the file through SHA-256 on a background isolate, so hashing a
  /// multi-gigabyte model never blocks the UI thread.
  static Future<String> sha256OfFile(String path) => Isolate.run(() async {
        final digest = await sha256.bind(File(path).openRead()).first;
        return digest.toString();
      });

  void cancelInstall([String reason = 'Cancelled by user']) {
    _cancelToken?.cancel(reason);
  }

  /// Absolute on-device path of an installed model file by registry name.
  ///
  /// A file installed from the picker is registered where it already lives
  /// (it is not copied), so the plugin registry is the source of truth, not
  /// the documents folder. Throws when the bytes are absent (stale entry).
  Future<String> installedFilePath(String fileName) async {
    final path = await _resolvePath(fileName);
    if (!await File(path).exists()) {
      throw StateError('Model file not found on device: $fileName');
    }
    return path;
  }

  Future<void> uninstall(String modelId) => _uninstallFn(modelId);

  /// Makes an already-installed model the active brain.
  ///
  /// Until this existed the active brain was "whichever model was installed
  /// most recently", because the plugin's install builder calls
  /// `setActiveModel` itself and nothing in the app ever called it again. With
  /// two models on the phone there was no way back to the first one short of
  /// deleting and re-downloading it.
  ///
  /// The spec is rebuilt from the registry rather than kept in memory: a spec
  /// is a value describing where the bytes are, and the registry is the one
  /// record that survives a restart. Throws when the file is gone, so switching
  /// to a stale entry fails loudly here instead of at the first message.
  Future<void> activate(String fileName) async {
    final rec = recommendationForFileName(fileName);
    final path = await installedFilePath(fileName);
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('Model file not found on device: $fileName');
    }
    // Use the plugin's base name for the spec identity, matching install flow.
    final baseName = fileName.toLowerCase().endsWith('.litertlm')
        ? fileName.substring(0, fileName.length - '.litertlm'.length)
        : fileName;
    final spec = InferenceModelSpec(
      name: baseName,
      modelSource: FileSource(path),
      replacePolicy: ModelReplacePolicy.keep,
      modelType: rec?.modelType ?? ModelType.general,
      fileType: ModelFileType.litertlm,
    );
    final manager = FlutterGemmaPlugin.instance.modelManager;
    // ensureModelReadyFromSpec registers FileSource in repo when needed and
    // sets the model active. This avoids "active but not registered" states
    // that make getActiveModel() throw and chat fall back silently.
    try {
      await (manager as dynamic).ensureModelReadyFromSpec(spec);
    } catch (_) {
      // Fallback for unexpected manager API differences: at least set active.
      manager.setActiveModel(spec);
    }
  }

  Future<void> cleanupOrphans() => FlutterGemma.cleanupStorage();

  /// The plugin's own key for "which file was last made active".
  ///
  /// Mirrors `PreferencesKeys.activeInferenceFilename` from flutter_gemma, which
  /// is not exported by the public library. Kept as one constant here so a
  /// plugin rename fails in one obvious place rather than silently restoring
  /// nothing.
  static const String _activeFileNameKey = 'active_inference_filename';

  /// Re-applies the brain the person chose, when the plugin's restore did not.
  ///
  /// `FlutterGemma.initialize()` rehydrates the active identity from
  /// SharedPreferences, but it rebuilds the source as
  /// `FileSource(getTargetPath(filename))` — the managed download directory.
  /// A model installed from the file picker (including a vault copy) lives
  /// wherever the person put it, so that path is empty, the restore gives up
  /// quietly, and the app comes back on the basic brain even though the person
  /// had chosen a real one. The plugin persists `active_inference_filename`
  /// itself on every `setActiveModel`; reading that record and activating
  /// through [activate] resolves the real path (the external-path mapping
  /// included) instead of assuming the managed directory.
  ///
  /// Returns the file name that was re-activated, or null when there was
  /// nothing to do. Never throws: startup must not depend on it.
  Future<String?> restoreChosen() async {
    if (FlutterGemma.activeModelSpec != null) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final name = prefs.getString(_activeFileNameKey);
      if (name == null || name.isEmpty) return null;
      if (!await isPresent(name)) return null;
      await activate(name);
      return FlutterGemma.activeModelSpec == null ? null : name;
    } catch (_) {
      return null;
    }
  }

  Future<void> _install(
    InferenceInstallationBuilder builder, {
    void Function(int progress)? onProgress,
  }) async {
    final token = CancelToken();
    _cancelToken = token;
    try {
      await builder
          .withCancelToken(token)
          .withProgress(onProgress ?? (_) {})
          .install();
    } finally {
      if (identical(_cancelToken, token)) _cancelToken = null;
    }
  }
}
