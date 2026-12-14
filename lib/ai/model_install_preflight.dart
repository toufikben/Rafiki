import 'dart:io';

class ModelPreflightResult {
  const ModelPreflightResult({
    required this.valid,
    required this.source,
    this.sizeBytes,
    this.warning,
    this.reason,
  });

  final bool valid;
  final String source;
  final int? sizeBytes;
  final String? warning;
  final String? reason;

  void throwIfInvalid() {
    if (!valid) {
      throw FormatException(reason ?? 'Model preflight failed', source);
    }
  }
}

/// Validates model sources before any bytes are handed to flutter_gemma.
/// Network preflight uses HEAD only; it never downloads model content.
class ModelInstallPreflight {
  static const int minimumModelBytes = 1024 * 1024;

  /// CDN hosts whose signed redirect targets legitimately lose the
  /// `.litertlm` suffix (e.g. Hugging Face `/resolve/` links bounce to
  /// these). The original user-supplied link must still end in `.litertlm`;
  /// only the final hop may land here, and only over HTTPS.
  static const trustedModelCdnHosts = <String>{
    'cdn-lfs.huggingface.co',
    'cdn-lfs.hf.co',
    'cas-bridge.xethub.huggingface.co',
    // Observed live on-device 2026-09-26: Hugging Face `/resolve/` links
    // for the verified catalog builds bounce here (region varies).
    'us.aws.cdn.hf.co',
  };

  /// True for Hugging Face-owned hosts (or explicitly listed above).
  /// The suffix rule covers regional CDN variants (us./eu.) without
  /// allowlisting the open internet.
  static bool isTrustedRedirectHost(String host) {
    final h = host.toLowerCase();
    if (trustedModelCdnHosts.contains(h)) return true;
    return h.endsWith('.huggingface.co') || h.endsWith('.hf.co');
  }

  static Future<ModelPreflightResult> localFile(
    String path, {
    int minimumBytes = minimumModelBytes,
  }) async {
    final file = File(path);
    if (!path.toLowerCase().endsWith('.litertlm') &&
        !path.toLowerCase().endsWith('.gguf')) {
      return ModelPreflightResult(
        valid: false,
        source: path,
        reason: 'The selected file must use the .litertlm or .gguf extension.',
      );
    }
    if (!await file.exists()) {
      return ModelPreflightResult(
        valid: false,
        source: path,
        reason: 'The selected model file does not exist.',
      );
    }
    final size = await file.length();
    if (size < minimumBytes) {
      return ModelPreflightResult(
        valid: false,
        source: path,
        sizeBytes: size,
        reason: 'The model file is too small to be a valid model file.',
      );
    }
    return ModelPreflightResult(valid: true, source: path, sizeBytes: size);
  }

  static Future<ModelPreflightResult> networkUrl(
    String value, {
    int minimumBytes = minimumModelBytes,
  }) async {
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !isAllowedNetworkUrl(value)) {
      return ModelPreflightResult(
        valid: false,
        source: value,
        reason: 'Use an HTTPS URL that points to a .litertlm or .gguf file.',
      );
    }

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request =
          await client.headUrl(uri).timeout(const Duration(seconds: 10));
      request.followRedirects = true;
      request.maxRedirects = 5;
      final response =
          await request.close().timeout(const Duration(seconds: 10));
      final finalUri =
          response.redirects.isEmpty ? uri : response.redirects.last.location;
      final finalOk = _isAllowedModelUri(finalUri) ||
          (finalUri.scheme == 'https' && isTrustedRedirectHost(finalUri.host));
      if (!finalOk) {
        return ModelPreflightResult(
          valid: false,
          source: value,
          reason: 'The model URL redirected to ${finalUri.host}, which is '
              'neither an HTTPS model-file URL nor a trusted model CDN.',
        );
      }
      final size = response.contentLength > 0 ? response.contentLength : null;
      if (response.statusCode >= 400 && response.statusCode != 405) {
        return ModelPreflightResult(
          valid: false,
          source: value,
          sizeBytes: size,
          reason: 'The model URL returned HTTP ${response.statusCode}.',
        );
      }
      if (size != null && size < minimumBytes) {
        return ModelPreflightResult(
          valid: false,
          source: value,
          sizeBytes: size,
          reason: 'The remote model is smaller than the minimum safe size.',
        );
      }
      return ModelPreflightResult(
        valid: true,
        source: value,
        sizeBytes: size,
        warning: size == null
            ? 'The server did not expose Content-Length; storage cannot be estimated before download.'
            : null,
      );
    } on SocketException catch (error) {
      return ModelPreflightResult(
        valid: false,
        source: value,
        reason: 'Could not reach the model URL: $error',
      );
    } on Exception catch (error) {
      return ModelPreflightResult(
        valid: false,
        source: value,
        reason: 'Could not validate the model URL: $error',
      );
    } finally {
      client.close(force: true);
    }
  }

  static bool isAllowedNetworkUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null && _isAllowedModelUri(uri);
  }

  // HTTPS only: model binaries are executable payloads for the on-device
  // engine, so a plain-HTTP fetch could be substituted in transit.
  static bool _isAllowedModelUri(Uri uri) {
    if (uri.host.isEmpty || uri.scheme != 'https') return false;
    final path = uri.path.toLowerCase();
    return path.endsWith('.litertlm') || path.endsWith('.gguf');
  }
}
