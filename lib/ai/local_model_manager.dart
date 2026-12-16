import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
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
    // GGUF brains live in our own directory (llama.cpp loads them by
    // path; the plugin registry has never heard of them), so they are
    // listed from disk alongside the plugin's registry.
    try {
      final ggufDir = await ggufDirectory();
      if (await ggufDir.exists()) {
        await for (final entity in ggufDir.list()) {
          if (entity is File && entity.path.toLowerCase().endsWith('.gguf')) {
            final name = entity.path.split(Platform.pathSeparator).last;
            if (!present.contains(name)) present.add(name);
          }
        }
      }
    } catch (_) {
      // No documents directory reachable (unit tests without
      // path_provider): the plugin list alone is the answer.
    }
    return present;
  }

  /// Where GGUF brains live: our own folder under the documents dir, so
  /// a factory reset removes them with everything else (the voice
  /// backup/restore flow covers re-acquiring them).
  Future<Directory> ggufDirectory() async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory('${docs.path}${Platform.pathSeparator}models-gguf');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static bool isGgufFileName(String name) =>
      name.toLowerCase().endsWith('.gguf');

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
    if (isGgufFileName(fileName)) {
      final dir = await ggufDirectory();
      final path = '${dir.path}${Platform.pathSeparator}$fileName';
      if (!await File(path).exists()) {
        throw StateError('Model file not found on device: $fileName');
      }
      return path;
    }
    final path = await _resolvePath(fileName);
    if (!await File(path).exists()) {
      throw StateError('Model file not found on device: $fileName');
    }
    return path;
  }

  Future<void> uninstall(String modelId) async {
    if (isGgufFileName(modelId)) {
      final dir = await ggufDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$modelId');
      try {
        if (await file.exists()) await file.delete();
      } catch (_) {}
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString(_activeGgufKey) == modelId) {
        await prefs.remove(_activeGgufKey);
      }
      return;
    }
    await _uninstallFn(modelId);
  }

  static const String _activeGgufKey = 'gguf_active_file';

  /// Downloads a GGUF brain with the same integrity contract as the
  /// plugin path: streamed to a `.part` file with percent progress,
  /// SHA-256 verified against the catalog pin, and only then renamed
  /// into place. A mismatch deletes the partial download and throws
  /// [ModelIntegrityException] — nothing half-verified stays on disk.
  Future<void> installGgufFromNetwork({
    required String url,
    required String fileName,
    required String expectedSha256,
    int? expectedBytes,
    void Function(int progress)? onProgress,
    void Function()? onVerifying,
  }) async {
    final preflight = await ModelInstallPreflight.networkUrl(url);
    preflight.throwIfInvalid();
    final dir = await ggufDirectory();
    final part = File('${dir.path}${Platform.pathSeparator}$fileName.part');
    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await client.send(request);
      if (response.statusCode != 200) {
        throw StateError('model download failed (${response.statusCode})');
      }
      final total = response.contentLength ?? expectedBytes ?? -1;
      final sink = part.openWrite();
      var received = 0;
      var lastPercent = -1;
      try {
        await for (final chunk in response.stream) {
          sink.add(chunk);
          received += chunk.length;
          if (total > 0) {
            final percent = (received * 100 ~/ total).clamp(0, 100);
            if (percent != lastPercent) {
              lastPercent = percent;
              onProgress?.call(percent);
            }
          }
        }
        await sink.flush();
        await sink.close();
      } catch (_) {
        try {
          await sink.close();
        } catch (_) {}
        rethrow;
      }
    } finally {
      client.close();
    }
    onVerifying?.call();
    final actual = await sha256OfFile(part.path);
    if (actual != expectedSha256.toLowerCase()) {
      try {
        await part.delete();
      } catch (_) {}
      throw ModelIntegrityException(fileName);
    }
    final dest = File('${dir.path}${Platform.pathSeparator}$fileName');
    if (await dest.exists()) await dest.delete();
    await part.rename(dest.path);
  }

  /// Copies a picker-chosen GGUF into the GGUF directory and verifies it
  /// against the catalog pin when the file is a known catalog entry.
  Future<void> installGgufFromFile({
    required String path,
    String? expectedSha256,
    void Function()? onVerifying,
  }) async {
    final preflight = await ModelInstallPreflight.localFile(path);
    preflight.throwIfInvalid();
    final fileName = path.split(Platform.pathSeparator).last;
    final dir = await ggufDirectory();
    final dest = File('${dir.path}${Platform.pathSeparator}$fileName');
    await File(path).copy(dest.path);
    if (expectedSha256 != null) {
      onVerifying?.call();
      final actual = await sha256OfFile(dest.path);
      if (actual != expectedSha256.toLowerCase()) {
        try {
          await dest.delete();
        } catch (_) {}
        throw ModelIntegrityException(fileName);
      }
    }
  }

  /// Makes an installed GGUF the active brain (persisted across
  /// restarts, like the plugin's chosen litertlm). Returns its path.
  Future<String> activateGguf(String fileName) async {
    final path = await installedFilePath(fileName);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeGgufKey, fileName);
    return path;
  }

  /// The GGUF brain the person chose, if its bytes are still there.
  /// A stale record (file deleted outside the app) clears itself and
  /// reports null, so chat falls back to the plugin engine instead of
  /// opening a session against a missing file.
  Future<({String fileName, String path, String id})?> activeGguf() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final fileName = prefs.getString(_activeGgufKey);
      if (fileName == null || fileName.isEmpty) return null;
      final dir = await ggufDirectory();
      final path = '${dir.path}${Platform.pathSeparator}$fileName';
      if (!await File(path).exists()) {
        await prefs.remove(_activeGgufKey);
        return null;
      }
      final id = recommendationForFileName(fileName)?.id ??
          fileName.substring(0, fileName.length - '.gguf'.length);
      return (fileName: fileName, path: path, id: id);
    } catch (_) {
      return null;
    }
  }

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
    // Activating a plugin brain supersedes any GGUF selection (see
    // [_install]): one persisted choice, read everywhere.
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_activeGgufKey);
    } catch (_) {}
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
    // A persisted GGUF choice outranks the plugin restore below:
    // [activate] clears the GGUF selection as a side effect of an
    // explicit user switch, and silently re-running it at startup
    // erased the owner's Qwen3-1.7B-GGUF choice on every launch where
    // the plugin's own restore had failed ("I pick the new model and
    // it comes back on an old one"). Startup rehydration must never
    // undo a recorded choice; only an explicit activation may.
    if (await activeGguf() != null) return null;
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
      // A plugin install just made its model the active spec. Any GGUF
      // selection is superseded: clear it so the persisted choice and
      // the running engine cannot disagree about which brain is active.
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(_activeGgufKey);
      } catch (_) {}
    } finally {
      if (identical(_cancelToken, token)) _cancelToken = null;
    }
  }
}
