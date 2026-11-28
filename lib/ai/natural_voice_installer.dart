import 'dart:io';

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
  Future<Directory> install(Directory target, {List<int>? archiveBytes}) async {
    final bytes = archiveBytes ?? await _fetch();
    final actual = sha256.convert(bytes).toString();
    if (NaturalVoiceManifest.sha256.isEmpty) {
      throw StateError('voice archive has no pinned checksum');
    }
    if (actual != NaturalVoiceManifest.sha256) {
      throw StateError('voice archive checksum mismatch: $actual');
    }

    final files = _unpack(bytes);
    if (!target.existsSync()) await target.create(recursive: true);
    for (final entry in files.entries) {
      await File('${target.path}${Platform.pathSeparator}${entry.key}')
          .writeAsBytes(entry.value, flush: true);
    }
    if (!NaturalVoiceManifest.isInstalled(target)) {
      throw StateError('voice archive is missing required files');
    }
    return target;
  }

  Future<List<int>> _fetch() async {
    final response =
        await _client.get(Uri.parse(NaturalVoiceManifest.downloadUrl));
    if (response.statusCode != 200) {
      throw StateError('voice download failed (${response.statusCode})');
    }
    return response.bodyBytes;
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
