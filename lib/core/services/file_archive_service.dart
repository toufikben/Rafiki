import 'dart:io';

import 'package:flutter/services.dart';

/// One file found in the person's own storage.
///
/// A plain value rather than a plugin type: everything above this file works
/// on this shape, so the search screen and the assistant's file answers can be
/// tested without an Android device and without a file provider.
class ArchiveHit {
  const ArchiveHit({
    required this.uri,
    required this.name,
    required this.folder,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.kind,
  });

  factory ArchiveHit.fromMap(Map<dynamic, dynamic> map) {
    final size = map['sizeBytes'];
    final modified = map['modifiedAtMs'];
    return ArchiveHit(
      uri: (map['uri'] as String?) ?? '',
      name: (map['name'] as String?) ?? '',
      folder: (map['folder'] as String?) ?? '',
      sizeBytes: size is int ? size : 0,
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(
        modified is int && modified > 0 ? modified : 0,
      ),
      kind: (map['kind'] as String?) ?? 'text',
    );
  }

  final String uri;
  final String name;
  final String folder;
  final int sizeBytes;
  final DateTime modifiedAt;

  /// `pdf` or `text`. What the extractor will find inside, not the extension.
  final String kind;

  /// Where it lives, as a person would say it: `Documents/Invoices`, or a
  /// bare file name when it sits at the root of the granted folder.
  String get where => folder.isEmpty ? name : '$folder/$name';
}

/// A folder the person granted, or the name of one they could.
///
/// Only the two fields the screen draws. An earlier version also carried a
/// `persisted` flag read from `UriPermission.isPersistable`, which does not
/// exist on that class: the column was always true on this side and the
/// Kotlin compiler rejected the read, so every APK build failed while the
/// Dart tests stayed green. A field no one reads is not worth a build.
class ArchiveRoot {
  const ArchiveRoot({required this.uri, required this.name});

  factory ArchiveRoot.fromMap(Map<dynamic, dynamic> map) => ArchiveRoot(
        uri: (map['uri'] as String?) ?? '',
        name: (map['name'] as String?) ?? '',
      );

  final String uri;
  final String name;
}

/// What one search returned, and whether it got to look at everything.
///
/// [truncated] is not a detail: the walk stops at a file cap and a byte cap,
/// and a search that quietly reports "nothing found" after stopping early
/// would send the person looking for a file that is right there. The screen
/// says so when it is true.
class ArchiveSearch {
  const ArchiveSearch({required this.hits, required this.truncated});

  final List<ArchiveHit> hits;
  final bool truncated;
}

/// Collapses the same file reported by two different walkers into one hit.
///
/// A file under a granted folder is walked as a `content://` URI with a folder
/// path relative to that grant, and the same file under full-storage access is
/// walked as a `file://` path with a folder relative to shared storage. When
/// both paths are on, the list showed one file twice with two different
/// folders. Name, size and millisecond mtime together identify the copy; none
/// of them alone does (two `notes.txt` are two files). Hits whose provider
/// reports no size or no time are kept as they came — collapsing on a zero
/// would merge two genuinely different empty files.
///
/// Only a `content://` hit and a `file://` hit can be one file seen twice, and
/// only when the full-storage folder ends at the grant folder: two copies on
/// the same side, or two unrelated folders, are two files even when they share
/// all three values (a backup copy keeps size and mtime). Hiding one of those
/// is worse than listing one row twice.
List<ArchiveHit> collapseDuplicateHits(List<ArchiveHit> hits) {
  final keptByKey = <String, List<ArchiveHit>>{};
  final unique = <ArchiveHit>[];
  for (final hit in hits) {
    final known =
        hit.sizeBytes > 0 && hit.modifiedAt.millisecondsSinceEpoch > 0;
    if (!known) {
      unique.add(hit);
      continue;
    }
    final key = '${hit.name}\u0000${hit.sizeBytes}\u0000'
        '${hit.modifiedAt.millisecondsSinceEpoch}';
    final sameKey = keptByKey[key];
    if (sameKey != null &&
        sameKey.any((earlier) => _sameFileAcrossWalks(earlier, hit))) {
      continue;
    }
    (keptByKey[key] ??= []).add(hit);
    unique.add(hit);
  }
  return unique;
}

bool _sameFileAcrossWalks(ArchiveHit a, ArchiveHit b) {
  final aIsContent = a.uri.startsWith('content://');
  final bIsContent = b.uri.startsWith('content://');
  if (aIsContent == bIsContent) return false;
  final grantFolder = aIsContent ? a.folder : b.folder;
  final fullFolder = aIsContent ? b.folder : a.folder;
  if (grantFolder.isEmpty) return true;
  return fullFolder == grantFolder || fullFolder.endsWith('/$grantFolder');
}

/// Why a folder search cannot be run, in terms the screen can act on.
///
/// Not a return value, on purpose: [FileArchiveService] answers with `null` or
/// an empty list, and the caller separates "the person changed their mind" from
/// "this platform has no picker" with [FileArchiveService.isSupported]. Keeping
/// the reasons named here is what stops the next caller from inventing a fourth
/// one at the call site.
enum ArchiveProblem {
  /// The person has not granted a folder yet.
  noFolders,

  /// The picker closed without a choice.
  cancelled,

  /// The platform refused, usually a provider that is offline.
  failed,

  /// This platform has no file picker at all (tests, desktop).
  unsupported,
}

/// Search across the person's own files.
///
/// The default is the Storage Access Framework: the person picks a folder in
/// the system picker, the grant covers that subtree only, and it survives a
/// reboot. The all-files path is a separate, explicit switch — it is declared
/// in the manifest, so it exists in the app either way, and pretending
/// otherwise in the UI would be dishonest about what the app can read.
class FileArchiveService {
  const FileArchiveService({MethodChannel? channel, MethodChannel? permissions})
      : _channel = channel ?? const MethodChannel('rafiq/files'),
        _permissions = permissions ?? const MethodChannel('rafiq/permissions');

  final MethodChannel _channel;
  final MethodChannel _permissions;

  /// Whether this platform can reach the platform channel at all. False in
  /// widget tests and on desktop, where every call degrades to [ArchiveProblem
  /// .unsupported] rather than throwing.
  bool get isSupported =>
      Platform.isAndroid &&
      !const bool.fromEnvironment('FLUTTER_TEST') &&
      Platform.environment['FLUTTER_TEST'] == null;

  /// True when Android already lets this app read every shared file.
  ///
  /// Before Android 11 the permission is a normal storage one and the walker
  /// works from the manifest alone, so this answers true without asking — that
  /// is what the platform side reports too.
  Future<bool> hasAllFilesAccess() async {
    if (!isSupported) return false;
    try {
      return await _permissions.invokeMethod<bool>('allFiles') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Sends the person to the system page where they can grant full access.
  ///
  /// The answer is only "the page opened", not "it was granted": the system
  /// dialog belongs to Android, and the person may leave it unchanged. Callers
  /// must re-read [hasAllFilesAccess] when the app comes back, which is what
  /// the settings screen does on resume.
  Future<bool> requestAllFilesAccess() async {
    if (!isSupported) return false;
    try {
      return await _permissions.invokeMethod<bool>('requestAllFiles') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens the same page without asking for anything: the app's own entry in
  /// Android's all-files list, where the person can turn it back off.
  ///
  /// Separate from [requestAllFilesAccess] because on Android 8–10 that one is
  /// a dialog that *grants* the permission, and offering it as "turn this off"
  /// would do the opposite of what the switch says. Answers false on those
  /// versions, where there is no page to open.
  Future<bool> openAllFilesSettings() async {
    if (!isSupported) return false;
    try {
      return await _permissions.invokeMethod<bool>('openAllFiles') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Opens the system folder picker.
  ///
  /// Returns the granted folder, or why there is none — the two failures the
  /// screen distinguishes ("you cancelled" and "this phone has no picker") used
  /// to be told apart by asking [isSupported] afterwards, which reads the same
  /// for both a cancelled picker and a desktop test.
  Future<({ArchiveRoot? root, ArchiveProblem? problem})> pickFolder() async {
    if (!isSupported) {
      return (root: null, problem: ArchiveProblem.unsupported);
    }
    try {
      final result =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('pickFolder');
      if (result == null) {
        return (root: null, problem: ArchiveProblem.cancelled);
      }
      return (root: ArchiveRoot.fromMap(result), problem: null);
    } on PlatformException {
      return (root: null, problem: ArchiveProblem.failed);
    } on MissingPluginException {
      return (root: null, problem: ArchiveProblem.unsupported);
    }
  }

  Future<List<ArchiveRoot>> roots() async {
    if (!isSupported) return const [];
    final rows = await _channel.invokeListMethod<dynamic>('roots') ?? const [];
    return [
      for (final row in rows)
        if (row is Map) ArchiveRoot.fromMap(row),
    ];
  }

  Future<bool> forget(ArchiveRoot root) async {
    if (!isSupported) return false;
    final removed =
        await _channel.invokeMethod<bool>('forget', {'uri': root.uri});
    return removed ?? false;
  }

  /// Files under every granted folder whose name or text contains [query].
  ///
  /// [query] empty lists instead of filtering. [includeText] is separate
  /// because reading every candidate is what makes a search slow: a person
  /// looking for a file called "invoice" should not wait for 3,000 files to be
  /// read.
  Future<ArchiveSearch> search(
    String query, {
    bool includeText = true,
    bool fullStorage = false,
  }) async {
    if (!isSupported) return const ArchiveSearch(hits: [], truncated: false);
    final result =
        await _channel.invokeMethod<Map<dynamic, dynamic>>('search', {
      'query': query,
      'includeText': includeText,
      'fullStorage': fullStorage,
    });
    final rows = result?['hits'];
    final hits = [
      if (rows is List)
        for (final row in rows)
          if (row is Map) ArchiveHit.fromMap(row),
    ];
    // Newest first: the person almost always wants the file they touched last,
    // and the platform walk returns directory order.
    hits.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return ArchiveSearch(
      hits: collapseDuplicateHits(hits),
      truncated: (result?['truncated'] as bool?) ?? false,
    );
  }

  /// Copies one granted file into the app's cache and returns the local path.
  ///
  /// A local path rather than a stream because [DocumentExtractor] takes a
  /// `File` and the PDF reader seeks. The caller deletes the copy once the text
  /// is out; the database keeps the text, not a duplicate of the original.
  ///
  /// [name] is what the copy is called on disk, extension included: the
  /// extractor chooses its parser from the suffix, so the original name has to
  /// travel with the bytes. Omitted means the platform's own temp name.
  Future<File?> materialise(ArchiveHit hit, {String? name}) async {
    if (!isSupported) return null;
    final result = await _channel.invokeMethod<Map<dynamic, dynamic>>(
      'materialise',
      {'uri': hit.uri, 'name': name ?? hit.name},
    );
    final path = result?['path'] as String?;
    if (path == null) return null;
    final file = File(path);
    return await file.exists() ? file : null;
  }
}
