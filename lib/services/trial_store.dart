import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';

/// The 21-day free trial, recorded as the day the app was first opened.
///
/// ## Why this is a file, not an Isar field
///
/// The trial is commerce state, like the entitlement cache: it must survive a
/// pet being deleted, and it must not be copied by a pet backup. A one-line
/// file beside the entitlement cache does both. Adding it to `AppSettings`
/// would renumber Isar offsets for a value that has nothing to do with the
/// animal.
///
/// ## What the trial does and does not change
///
/// It opens exactly the surfaces AnimAi+ unlocks: ads off, premium wardrobe
/// items, daily golden treats and the premium companion options. It does not
/// touch `PurchaseService.isPremium`, which remains the store's answer. Code
/// that reports ownership to the player keeps asking the store; code that
/// decides whether a feature is available asks [TrialStore.hasAccess] through
/// `PurchaseService.hasAccess`.
///
/// A person can delete the app and reinstall to start a new trial. That is a
/// known limit of every offline trial and is not worth a server: the app has
/// no account, and adding one to enforce a free trial would cost far more
/// privacy than it protects.
class TrialStore {
  TrialStore._();

  static const _fileName = 'rafiq_trial.json';

  /// The on-disk name, exposed so a test can age a trial without sleeping.
  @visibleForTesting
  static String get fileNameForTest => _fileName;
  static const days = 21;
  static const duration = Duration(days: days);

  /// Test seam: a real unit test has no platform channel for
  /// `getApplicationSupportDirectory`.
  @visibleForTesting
  static Directory? debugDirectoryOverride;

  static Future<File> _file() async {
    final dir =
        debugDirectoryOverride ?? await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// The first-open time, or null on a fresh install.
  static Future<DateTime?> startedAt() async {
    try {
      final file = await _file();
      if (!file.existsSync()) return null;
      final raw = file.readAsStringSync().trim();
      return DateTime.tryParse(raw);
    } catch (error) {
      debugPrint('Trial read failed: $error');
      return null;
    }
  }

  /// Records the first open, once. An existing file is never overwritten: a
  /// clock change or a reinstall over the same data must not extend the trial.
  static Future<DateTime> ensureStarted() async {
    final existing = await startedAt();
    if (existing != null) return existing;
    final now = DateTime.now();
    try {
      final file = await _file();
      await writeAtomically(file, now.toIso8601String());
    } catch (error) {
      debugPrint('Trial write failed: $error');
    }
    return now;
  }

  /// How far a start time may sit in the future before it is read as a clock
  /// that was moved backwards rather than as ordinary skew.
  ///
  /// A phone whose clock is a few minutes ahead when the trial starts will show
  /// a start time slightly in the future once NTP corrects it. One day is far
  /// more than that skew and far less than the 21 days a rollback would hand
  /// back, so the two cases cannot be confused.
  static const _futureTolerance = Duration(days: 1);

  /// True while the 21 days have not elapsed.
  ///
  /// A start time in the future means the clock moved backwards, and the trial
  /// is treated as over rather than reopened. Without this, expired trials came
  /// back for free by setting the phone's date back: `difference` goes
  /// negative, `left` is larger than the full 21 days, and `isActive` answered
  /// true. The file already refuses to be rewritten ([ensureStarted]), so the
  /// only way to extend a trial offline is the clock — which is what this
  /// closes.
  static Future<bool> isActive() async {
    final start = await startedAt();
    if (start == null) return false;
    final elapsed = DateTime.now().difference(start);
    if (elapsed < -_futureTolerance) return false;
    return duration - elapsed > Duration.zero;
  }

  /// Whole days left, clamped to 0..21, for the paywall countdown.
  static Future<int> daysLeft() async {
    final start = await startedAt();
    if (start == null) return 0;
    final elapsed = DateTime.now().difference(start);
    if (elapsed < -_futureTolerance) return 0;
    final left = duration - elapsed;
    if (left <= Duration.zero) return 0;
    return (left.inHours / 24).ceil().clamp(0, days);
  }

  /// Removes the trial record. Used by delete-all-data: a wipe must not
  /// leave a free trial behind for the next install to inherit.
  static Future<void> clear() async {
    try {
      final file = await _file();
      if (file.existsSync()) await file.delete();
    } catch (error) {
      debugPrint('Trial clear failed: $error');
    }
  }
}
