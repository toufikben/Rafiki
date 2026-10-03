import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter_gemma/flutter_gemma.dart';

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
  LocalModelManager({Future<String> Function(String fileName)? resolvePath})
      : _resolvePath = resolvePath ?? FlutterGemma.getModelPath;

  final Future<String> Function(String fileName) _resolvePath;
  CancelToken? _cancelToken;

  Future<List<String>> listInstalled() => FlutterGemma.listInstalledModels();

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

  Future<void> uninstall(String modelId) => FlutterGemma.uninstallModel(modelId);

  Future<void> cleanupOrphans() => FlutterGemma.cleanupStorage();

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
