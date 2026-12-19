import 'dart:io';

import 'package:flutter/foundation.dart';

/// Replaces [file] with [contents] so the file is never seen half-written.
///
/// Every store here treats a JSON file it cannot decode as "nothing saved
/// yet": the diary, the medicine list and the habit log all load a corrupt
/// file as empty and then write over it on the next change. That is only safe
/// if the file can never be *made* corrupt, and `writeAsString` truncates the
/// real file before writing a byte — a kill, a full disk or a dying battery in
/// that window silently deletes everything the person entered.
///
/// So: write a sibling temp file, then rename it over the target. Rename is
/// atomic on the filesystems Android and iOS use, so a reader sees either the
/// old file or the new one. The temp name is unique because two saves in the
/// same moment used to race on one shared temp path and the second rename
/// failed.
Future<void> writeAtomically(File file, String contents,
    {int? sequence}) async {
  final tmp = File('${file.path}.${sequence ?? _next()}.tmp');
  try {
    await tmp.writeAsString(contents, flush: true);
    try {
      await tmp.rename(file.path);
    } on FileSystemException {
      // Some platforms refuse a rename onto an existing file. Delete first and
      // retry once; the data in [contents] is already safely in the temp file,
      // so the window where nothing exists is one syscall, not one write.
      if (await file.exists()) await file.delete();
      await tmp.rename(file.path);
    }
  } catch (error) {
    debugPrint('Atomic write failed for ${file.path}: $error');
    rethrow;
  } finally {
    // A failed rename would otherwise leave the next write's leftovers behind.
    try {
      if (await tmp.exists()) await tmp.delete();
    } catch (_) {}
  }
}

int _counter = 0;
int _next() => _counter++;
