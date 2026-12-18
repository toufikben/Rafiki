import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'piper_voice_manifest.dart';

/// Sink that keeps the last [Digest] a chunked hash emits.
class _DigestCollector implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

/// Installs one Piper voice: downloads (or takes a device file), checks
/// the pinned hash, then streams the bzip2 tarball apart in a worker
/// isolate — the same discipline as the natural voice installer,
/// because the 99%-unpacked OOM that froze the owner's phone applies
/// to any 67 MB archive handled in memory.
///
/// The tarball's top folder is kept as the voice directory and every
/// entry must live under it: entries are written only below the voice
/// folder, with `..` segments refused, so a crafted archive can never
/// escape its directory.
class PiperVoiceInstaller {
  PiperVoiceInstaller({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  /// Downloads [voice]'s pinned archive and unpacks it under [root].
  /// [onProgress] receives (received, total) like the natural voice.
  Future<Directory> install(
    PiperVoice voice,
    Directory root, {
    void Function(int received, int total)? onProgress,
  }) async {
    final parent = root;
    if (!parent.existsSync()) await parent.create(recursive: true);
    final archiveFile = File(
        '${parent.path}${Platform.pathSeparator}piper-${voice.id}.tar.bz2');
    try {
      await _downloadToFile(archiveFile, voice, onProgress: onProgress);
      final actual = await _hashFile(archiveFile);
      if (actual != voice.sha256) {
        throw StateError('piper archive checksum mismatch: $actual');
      }
      final unpacked = await _unpackStreamed(archiveFile, root, voice);
      return unpacked;
    } finally {
      try {
        if (archiveFile.existsSync()) await archiveFile.delete();
      } catch (_) {}
    }
  }

  /// Installs from a tarball already on the device (pushed over USB, or
  /// picked from Downloads): same hash gate, no network.
  Future<Directory> installFromFile(
    PiperVoice voice,
    Directory root,
    File tarball,
  ) async {
    if (!root.existsSync()) await root.create(recursive: true);
    final actual = await _hashFile(tarball);
    if (actual != voice.sha256) {
      throw StateError('piper archive checksum mismatch: $actual');
    }
    return _unpackStreamed(tarball, root, voice);
  }

  /// Removes one installed voice completely. Returns true when the folder is
  /// gone (or was already absent), false when the filesystem refused to delete
  /// it, so the settings row does not report "removed" for files still on disk.
  Future<bool> remove(Directory voiceDir) async {
    try {
      if (voiceDir.existsSync()) {
        await voiceDir.delete(recursive: true);
      }
      return !voiceDir.existsSync();
    } catch (_) {
      return false;
    }
  }

  Future<void> _downloadToFile(
    File dest,
    PiperVoice voice, {
    void Function(int received, int total)? onProgress,
  }) async {
    final request = http.Request('GET', Uri.parse(voice.downloadUrl));
    final response = await _client.send(request);
    if (response.statusCode != 200) {
      throw StateError('piper download failed (${response.statusCode})');
    }
    final total = response.contentLength ?? -1;
    final sink = dest.openWrite();
    var received = 0;
    try {
      await for (final chunk in response.stream) {
        sink.add(chunk);
        received += chunk.length;
        onProgress?.call(received, total);
      }
      await sink.flush();
      await sink.close();
    } catch (_) {
      try {
        await sink.close();
      } catch (_) {}
      rethrow;
    }
  }

  Future<String> _hashFile(File file) async {
    final collector = _DigestCollector();
    final conversion = sha256.startChunkedConversion(collector);
    await for (final chunk in file.openRead()) {
      conversion.add(chunk);
    }
    conversion.close();
    final digest = collector.value;
    if (digest == null) throw StateError('piper archive hash failed');
    return digest.toString();
  }

  Future<Directory> _unpackStreamed(
    File archiveFile,
    Directory root,
    PiperVoice voice,
  ) async {
    final archivePath = archiveFile.path;
    final folder = voice.folder;
    final targetPath = '${root.path}${Platform.pathSeparator}${voice.folder}';
    // A previous half-finished unpack must not satisfy isInstalled for
    // the next attempt: clear the voice folder before extracting.
    final existing = Directory(targetPath);
    if (existing.existsSync()) {
      await existing.delete(recursive: true);
    }
    await Isolate.run(() {
      final sep = Platform.pathSeparator;
      final input = InputFileStream(archivePath);
      final lazy = BZip2Decoder().decodeLazy(input, verify: true);
      TarDecoder().decodeStream(
        lazy,
        keepEntries: false,
        callback: (entry) {
          final name = entry.name;
          final prefix = '$folder/';
          if (!name.startsWith(prefix)) return;
          final relative = name.substring(prefix.length);
          if (relative.isEmpty) return;
          // Refuse anything that could escape the voice folder.
          final parts = relative.split('/');
          if (parts.any((p) => p == '..' || p.isEmpty)) return;
          final destPath = '$targetPath$sep${parts.join(sep)}';
          if (entry.isFile) {
            final file = File(destPath);
            file.createSync(recursive: true);
            file.writeAsBytesSync(entry.content, flush: true);
          } else {
            Directory(destPath).createSync(recursive: true);
          }
        },
      );
      input.close();
    });
    final target = Directory(targetPath);
    if (!PiperVoiceManifest.isInstalled(target, voice)) {
      throw StateError('piper archive is missing required files');
    }
    return target;
  }
}
