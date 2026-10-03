import 'dart:io';

import 'package:flutter_gemma/flutter_gemma.dart';
import 'package:path_provider/path_provider.dart';

import 'model_install_preflight.dart';

/// Bytes actually present on the device for the installed models.
///
/// The plugin's own `StorageStats` only counts files it copied into its
/// managed directory, so a model installed from the file picker — the normal
/// path now that the vault can link one back — reported zero usage.
class ModelStorageReport {
  const ModelStorageReport({required this.totalBytes, required this.fileCount});

  final int totalBytes;
  final int fileCount;

  String get megabytes => (totalBytes / (1024 * 1024)).toStringAsFixed(1);
}

/// App-facing model management boundary for Batch 9.
///
/// No method downloads anything implicitly. Installation only happens after an
/// explicit call from the settings UI, and every install can be cancelled.
/// Hands a model file that is already on the device to the plugin installer.
typedef PickedModelInstaller = Future<void> Function(
  String path,
  ModelType modelType,
  void Function(int progress)? onProgress,
);

class LocalModelManager {
  LocalModelManager({
    Future<String> Function(String fileName)? pathResolver,
    Future<List<String>> Function()? installedLister,
    Future<String> Function()? modelStorageDirectory,
    PickedModelInstaller? fileInstaller,
  })  : _pathResolver = pathResolver ?? FlutterGemma.getModelPath,
        _installedLister = installedLister ?? FlutterGemma.listInstalledModels,
        _modelStorageDirectory = modelStorageDirectory,
        _fileInstaller = fileInstaller;

  final Future<String> Function(String fileName) _pathResolver;
  final Future<List<String>> Function() _installedLister;
  final Future<String> Function()? _modelStorageDirectory;
  final PickedModelInstaller? _fileInstaller;

  CancelToken? _cancelToken;

  Future<List<String>> listInstalled() => _installedLister();

  String? get activeModelName => FlutterGemma.activeModelSpec?.name;

  String? get activeModelFileName {
    final files = FlutterGemma.activeModelSpec?.files;
    return files == null || files.isEmpty ? null : files.first.filename;
  }

  Future<void> installFromFile({
    required String path,
    void Function(int progress)? onProgress,
    ModelType modelType = ModelType.general,
  }) async {
    final preflight = await ModelInstallPreflight.localFile(path);
    preflight.throwIfInvalid();
    await Directory(await _managedDirectoryPath()).create(recursive: true);
    final installer = _fileInstaller;
    if (installer != null) {
      await installer(path, modelType, onProgress);
      return;
    }
    await _install(
      FlutterGemma.installModel(
        modelType: modelType,
        fileType: ModelFileType.litertlm,
      ).fromFile(path),
      onProgress: onProgress,
    );
  }

  Future<String> _managedDirectoryPath() async {
    final injected = _modelStorageDirectory;
    if (injected != null) return injected();
    return (await getApplicationDocumentsDirectory()).path;
  }

  Future<void> installFromNetwork({
    required String url,
    String? token,
    void Function(int progress)? onProgress,
    ModelType modelType = ModelType.general,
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
  }

  void cancelInstall([String reason = 'Cancelled by user']) {
    _cancelToken?.cancel(reason);
  }

  /// Absolute on-device path of an installed model file by registry name.
  /// Throws when the bytes are absent (stale registry entry). Used by the
  /// shared-storage vault export so users never download twice.
  ///
  /// The path comes from the plugin registry, not a guessed directory: a
  /// `fromFile()` install keeps the bytes where the picker put them, so
  /// looking in the documents folder alone reported every locally installed
  /// model as missing.
  Future<String> installedFilePath(String fileName) async {
    final path = await _pathResolver(fileName);
    final file = File(path);
    if (!await file.exists()) {
      throw StateError('Model file not found on device: $fileName');
    }
    return path;
  }

  /// Total bytes of every installed model whose file is still on the device.
  /// A registered name whose bytes were purged counts as nothing rather than
  /// throwing, so the dialog keeps working after a cache clear.
  Future<ModelStorageReport> storageReport() async {
    var totalBytes = 0;
    var fileCount = 0;
    for (final name in await _installedLister()) {
      try {
        final file = File(await _pathResolver(name));
        if (await file.exists()) {
          totalBytes += await file.length();
          fileCount++;
        }
      } on Object {
        continue;
      }
    }
    return ModelStorageReport(totalBytes: totalBytes, fileCount: fileCount);
  }

  Future<void> uninstall(String modelId) =>
      FlutterGemma.uninstallModel(modelId);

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
