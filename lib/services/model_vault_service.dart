import 'package:flutter/services.dart';

/// One `.litertlm` file previously exported to the shared vault
/// (`Download/RafiqModels`). Shared-storage files survive app uninstall,
/// so a reinstall links them instead of downloading again.
class VaultEntry {
  const VaultEntry({required this.name, required this.sizeBytes});

  final String name;
  final int sizeBytes;
}

/// Vault row label. Exports written before the native side recorded
/// `MediaStore.SIZE` come back as 0 bytes, and a 176 MB model rendering as
/// "(~0 MB)" reads as an empty file — so an unknown size is simply left out.
String formatVaultEntryLabel(String name, int sizeBytes) {
  if (sizeBytes <= 0) return name;
  return '$name (~${(sizeBytes / (1024 * 1024)).round()} MB)';
}

/// Bridge to the native `rafiq/model_vault` channel (Android 10+).
/// Export streams file content without loading multi-hundred-MB models
/// into Dart memory; import reuses the existing file-picker install flow.
class ModelVaultService {
  static const MethodChannel _channel = MethodChannel('rafiq/model_vault');

  /// Copies an installed model file into shared storage plus a `.json`
  /// sidecar recording its original source. Returns the vault URI string.
  static Future<String> exportInstalledModel({
    required String sourcePath,
    required String fileName,
    String? sourceUrl,
  }) async {
    final uri = await _channel.invokeMethod<String>('exportModel', {
      'sourcePath': sourcePath,
      'fileName': fileName,
      'sourceUrl': sourceUrl,
    });
    if (uri == null || uri.isEmpty) {
      throw StateError('Vault export returned no location.');
    }
    return uri;
  }

  /// Lists vault `.litertlm` files (name + size). Empty on non-Android,
  /// pre-Android-10, or when nothing was exported yet — never throws.
  static Future<List<VaultEntry>> listVault() async {
    try {
      final raw = await _channel.invokeMethod<List<dynamic>>('listVault');
      if (raw == null) return const [];
      return raw
          .whereType<Map>()
          .map((item) => VaultEntry(
                name: '${item['name']}',
                sizeBytes: (item['sizeBytes'] as num? ?? 0).toInt(),
              ))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  /// Deletes a vault file and its sidecar by display name.
  static Future<void> deleteVaultFile(String fileName) async {
    await _channel.invokeMethod<void>('deleteVaultFile', {
      'fileName': fileName,
    });
  }
}
