import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'natural_voice_manifest.dart';

/// Downloads the pinned voice archive, checks its hash, and unpacks exactly
/// the files the engine needs.
///
/// Verification happens before extraction, not after: an archive that failed
/// the hash has already been written to disk, and once files are unpacked a
/// partial or modified model is indistinguishable from a good one by a simple
/// "does the folder exist?" check.
class NaturalVoiceInstaller {
  NaturalVoiceInstaller(
      {http.Client? client, List<int> Function(List<int>)? decode})
      : _client = client ?? http.Client(),
        _decode = decode ?? _defaultDecode;

  final http.Client _client;
  final List<int> Function(List<int>) _decode;

  /// BZip2 gives back the TAR stream. It must not be unpacked here: [install]
  /// hands the result to [TarDecoder] once, in [_unpack]. The first version of
  /// this flattened every archived file into one byte list and then tried to
  /// read it as a TAR again, which could never have installed anything.
  static List<int> _defaultDecode(List<int> bytes) =>
      BZip2Decoder().decodeBytes(bytes, verify: true);

  /// Downloads and verifies. Returns the directory on success.
  ///
  /// Throws [StateError] when the published hash and the downloaded bytes do
  /// not agree - the same rule used for the LLM weights, because a voice model
  /// is native code's input and deserves the same treatment.
  ///
  /// [onProgress] receives (received, total) byte counts while downloading
  /// (total is -1 when the server sends no length), so the settings row can
  /// show a percentage instead of an anonymous spinner for a 123 MB fetch.
  Future<Directory> install(
    Directory target, {
    List<int>? archiveBytes,
    void Function(int received, int total)? onProgress,
  }) async {
    final bytes = archiveBytes ?? await _fetch(onProgress: onProgress);
    final actual = sha256.convert(bytes).toString();
    if (NaturalVoiceManifest.sha256.isEmpty) {
      throw StateError('voice archive has no pinned checksum');
    }
    if (actual != NaturalVoiceManifest.sha256) {
      throw StateError('voice archive checksum mismatch: $actual');
    }

    final files = _unpack(bytes);
    await _writeFiles(target, files);
    if (!NaturalVoiceManifest.isInstalled(target)) {
      throw StateError('voice archive is missing required files');
    }
    return target;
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

  /// Restores a backup made by [exportBackup] into [target], writing only
  /// allow-listed file names (a hostile zip name can never escape the
  /// voice directory) and refusing a backup missing any required file.
  /// The caller owns the enabled flag; importing does not enable by itself.
  Future<Directory> importBackup(Directory target, List<int> zipBytes) async {
    final archive = ZipDecoder().decodeBytes(zipBytes);
    final wanted = NaturalVoiceManifest.files.toSet();
    final files = <String, List<int>>{};
    for (final file in archive.files) {
      if (!file.isFile) continue;
      final name = file.name.split('/').last;
      if (!wanted.contains(name)) continue;
      final content = file.content;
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

  Future<List<int>> _fetch(
      {void Function(int received, int total)? onProgress}) async {
    final request =
        http.Request('GET', Uri.parse(NaturalVoiceManifest.downloadUrl));
    final response = await _client.send(request);
    if (response.statusCode != 200) {
      throw StateError('voice download failed (${response.statusCode})');
    }
    final total = response.contentLength ?? -1;
    final sink = BytesBuilder(copy: false);
    var received = 0;
    await for (final chunk in response.stream) {
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, total);
    }
    return sink.takeBytes();
  }

  /// Extracts only the manifest's files, keyed by base name.
  ///
  /// The archive contains an enclosing directory and files for other languages;
  /// matching on the full path would be brittle across release repackaging, so
  /// the base name is used and checked against the explicit allow-list.
  Map<String, List<int>> _unpack(List<int> bytes) {
    final decoded = _decode(bytes);
    final tar = TarDecoder().decodeBytes(decoded);
    final wanted = NaturalVoiceManifest.files.toSet();
    final result = <String, List<int>>{};
    for (final file in tar.files) {
      if (!file.isFile) continue;
      final name = file.name.split('/').last;
      if (!wanted.contains(name)) continue;
      result[name] = file.content;
    }
    return result;
  }
}
