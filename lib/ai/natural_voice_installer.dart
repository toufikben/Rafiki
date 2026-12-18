import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'natural_voice_manifest.dart';

/// Sink that keeps the last [Digest] a chunked hash emits.
class _DigestCollector implements Sink<Digest> {
  Digest? value;

  @override
  void add(Digest data) => value = data;

  @override
  void close() {}
}

/// Downloads the pinned voice archive, checks its hash, and unpacks exactly
/// the files the engine needs.
///
/// Verification happens before extraction, not after: an archive that failed
/// the hash has already been written to disk, and once files are unpacked a
/// partial or modified model is indistinguishable from a good one by a simple
/// "does the folder exist?" check.
class NaturalVoiceInstaller {
  NaturalVoiceInstaller({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  /// Downloads and verifies. Returns the directory on success.
  ///
  /// Throws [StateError] when the published hash and the downloaded bytes do
  /// not agree - the same rule used for the LLM weights, because a voice model
  /// is native code's input and deserves the same treatment.
  ///
  /// [onProgress] receives (received, total) byte counts while downloading
  /// (total is -1 when the server sends no length), so the settings row can
  /// show a percentage instead of an anonymous spinner for a 123 MB fetch.
  ///
  /// Everything after the download streams from disk: hashed in chunks,
  /// bzip2-decoded lazily, tar entries written per-file in a worker
  /// isolate. The previous in-memory pipeline (whole archive + decoded
  /// tar + every entry held at once) peaked well past a gigabyte and
  /// the OS killed the app at ~99% on the owner's phone — the download
  /// had finished; the unpack is what froze it.
  Future<Directory> install(
    Directory target, {
    List<int>? archiveBytes,
    void Function(int received, int total)? onProgress,
  }) async {
    if (NaturalVoiceManifest.sha256.isEmpty) {
      throw StateError('voice archive has no pinned checksum');
    }
    final parent = target.parent;
    if (!parent.existsSync()) await parent.create(recursive: true);
    final archiveFile =
        File('${parent.path}${Platform.pathSeparator}voice-download.tar.bz2');
    try {
      final String actual;
      if (archiveBytes != null) {
        await archiveFile.writeAsBytes(archiveBytes, flush: true);
        actual = sha256.convert(archiveBytes).toString();
      } else {
        await _downloadToFile(archiveFile, onProgress: onProgress);
        actual = await _hashFile(archiveFile);
      }
      if (actual != NaturalVoiceManifest.sha256) {
        throw StateError('voice archive checksum mismatch: $actual');
      }
      await _unpackStreamed(archiveFile, target);
    } finally {
      try {
        if (archiveFile.existsSync()) await archiveFile.delete();
      } catch (_) {
        // A leftover temp archive costs disk, never correctness: the
        // checksum gate above decides whether anything was installed.
      }
    }
    if (!NaturalVoiceManifest.isInstalled(target)) {
      throw StateError('voice archive is missing required files');
    }
    return target;
  }

  Future<void> _downloadToFile(
    File dest, {
    void Function(int received, int total)? onProgress,
  }) async {
    final request =
        http.Request('GET', Uri.parse(NaturalVoiceManifest.downloadUrl));
    final response = await _client.send(request);
    if (response.statusCode != 200) {
      throw StateError('voice download failed (${response.statusCode})');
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

  /// SHA-256 of [file] computed in chunks, so verification never holds
  /// the whole 123 MB in memory a second time.
  Future<String> _hashFile(File file) async {
    final collector = _DigestCollector();
    final conversion = sha256.startChunkedConversion(collector);
    await for (final chunk in file.openRead()) {
      conversion.add(chunk);
    }
    conversion.close();
    final digest = collector.value;
    if (digest == null) throw StateError('voice archive hash failed');
    return digest.toString();
  }

  /// Bzip2-decodes [archiveFile] lazily into the tar reader and writes
  /// each allow-listed entry to [target] as it streams past, in a worker
  /// isolate: peak memory is one entry, and the UI isolate never blocks
  /// on decompression. Unwanted entries (other languages' files inside
  /// the same archive) are decoded past and discarded.
  Future<void> _unpackStreamed(File archiveFile, Directory target) async {
    final wanted = NaturalVoiceManifest.files.toSet();
    final archivePath = archiveFile.path;
    final targetPath = target.path;
    await Isolate.run(() {
      if (!Directory(targetPath).existsSync()) {
        Directory(targetPath).createSync(recursive: true);
      }
      final input = InputFileStream(archivePath);
      final lazy = BZip2Decoder().decodeLazy(input, verify: true);
      TarDecoder().decodeStream(
        lazy,
        keepEntries: false,
        callback: (entry) {
          if (!entry.isFile) return;
          final name = entry.name.split('/').last;
          if (!wanted.contains(name)) return;
          File('$targetPath${Platform.pathSeparator}$name')
              .writeAsBytesSync(entry.content, flush: true);
        },
      );
      input.close();
    });
  }

  /// Packs the installed voice files (only the manifest's allow-list) into
  /// one ZIP the person can keep. This is the backup a factory reset
  /// otherwise destroys: the archive is the same bytes the download
  /// fetched, minus everything the engine never reads.
  List<int> exportBackup(Directory dir) {
    final archive = Archive();
    for (final name in NaturalVoiceManifest.files) {
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      if (!file.existsSync()) {
        throw StateError('voice file missing: $name');
      }
      archive.addFile(
          ArchiveFile(name, file.lengthSync(), file.readAsBytesSync()));
    }
    return ZipEncoder().encode(archive);
  }

  /// Ceiling for a backup ZIP handed to [importBackup], in bytes. The full
  /// voice is about 123 MB uncompressed; anything past this is either corrupt
  /// or not a voice backup, and reading it whole on a low-RAM phone risks the
  /// OS killing the app.
  static const int maxBackupBytes = 200 * 1024 * 1024;

  /// Ceiling for one allow-listed entry inside a backup ZIP. The largest model
  /// file is well under this; a crafted header claiming gigabytes is refused
  /// instead of being decompressed into memory.
  static const int maxBackupEntryBytes = 128 * 1024 * 1024;

  /// Throws when a backup file or one allow-listed entry is past its cap.
  /// Exposed so tests can check the boundary without allocating 200 MB.
  static void checkBackupBytes(int bytes) {
    if (bytes > maxBackupBytes) {
      throw StateError('voice backup is too large ($bytes bytes)');
    }
  }

  static void checkBackupEntryBytes(String name, int bytes) {
    if (bytes > maxBackupEntryBytes) {
      throw StateError('voice backup entry is too large: $name');
    }
  }

  /// Restores a backup made by [exportBackup] into [target], writing only
  /// allow-listed file names (a hostile zip name can never escape the
  /// voice directory) and refusing a backup missing any required file.
  /// The caller owns the enabled flag; importing does not enable by itself.
  Future<Directory> importBackup(Directory target, List<int> zipBytes) async {
    checkBackupBytes(zipBytes.length);
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final wanted = NaturalVoiceManifest.files.toSet();
    final files = <String, List<int>>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final name = file.name.split('/').last;
      if (!wanted.contains(name)) continue;
      checkBackupEntryBytes(name, file.size);
      final content = file.content;
      checkBackupEntryBytes(name, content.length);
      files[name] = content;
    }
    await _writeFiles(target, files);
    if (!NaturalVoiceManifest.isInstalled(target)) {
      throw StateError('voice backup is missing required files');
    }
    return target;
  }

  static Future<void> _writeFiles(
      Directory target, Map<String, List<int>> files) async {
    if (!target.existsSync()) await target.create(recursive: true);
    for (final entry in files.entries) {
      await File('${target.path}${Platform.pathSeparator}${entry.key}')
          .writeAsBytes(entry.value, flush: true);
    }
  }
}
