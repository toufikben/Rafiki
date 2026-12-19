import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';

/// Where an entitlement answer came from, for the diagnostics screen and for
/// deciding how much to trust it.
enum EntitlementSource {
  /// The store answered in this session. The strongest answer available to an
  /// app with no server.
  store,

  /// The store could not be asked (offline, or the billing client is not
  /// connected), so the last answer it gave is being used, within its grace
  /// window.
  cache,

  /// Nothing is known. Treated as "not premium" everywhere.
  none,
}

/// The last entitlement the store confirmed, kept across launches.
///
/// ## Why this exists
///
/// The entitlement used to live in two places: a runtime bool on
/// [PurchaseService] and an Isar field on the pet. The pet field was persisted
/// and was accepted as proof of purchase by the wardrobe, which meant a
/// restored backup could unlock paid content with no store transaction behind
/// it. That is a bypass, and it was reachable by anyone who moved their data to
/// a new phone.
///
/// Deleting the pet field without replacing it would have broken real customers:
/// a runtime-only bool is `false` at every cold start until the store answers,
/// so a paying user would see the paywall again on a plane, in a lift, or on a
/// slow Play connection.
///
/// So this class does two things at once, and they are the same thing:
///
/// 1. It makes the store the **only** authority — nothing else may grant.
/// 2. It caches the store's own answer so the authority survives a launch with
///    no network.
///
/// ## What this cannot do, stated plainly
///
/// There is no server, so there is no signature the app cannot recompute. A
/// determined attacker with a decompiler can always forge local state. The goal
/// here is narrower and worth stating exactly: close the *accidental* bypass,
/// where ordinary users who never intended to cheat kept content they did not
/// buy, and keep honest customers working offline. Anyone promising
/// tamper-proof offline entitlements is selling something that does not exist.
class EntitlementStore {
  EntitlementStore._();

  static const _fileName = 'rafiq_entitlement.json';

  /// Directory override for tests. Production leaves it null and uses
  /// `getApplicationSupportDirectory`, which needs a platform channel that a
  /// unit test does not have.
  @visibleForTesting
  static Directory? debugDirectoryOverride;

  /// How long a store answer stays usable without a fresh one.
  ///
  /// Chosen to be longer than any realistic offline period and shorter than a
  /// subscription's refund window is likely to matter. A month of offline
  /// honesty is worth more than a day of strictness.
  static const grace = Duration(days: 31);

  static Future<File> _file() async {
    final dir =
        debugDirectoryOverride ?? await getApplicationSupportDirectory();
    return File('${dir.path}/$_fileName');
  }

  /// Reads the cached answer. Returns `none` when there is nothing usable:
  /// no file, a corrupt file, an expired window, or a launch where billing is
  /// not configured at all.
  static Future<({bool premium, EntitlementSource source, DateTime? at})>
      read() async {
    try {
      final file = await _file();
      if (!file.existsSync()) {
        return (premium: false, source: EntitlementSource.none, at: null);
      }
      final raw = jsonDecode(await file.readAsString());
      if (raw is! Map) {
        return (premium: false, source: EntitlementSource.none, at: null);
      }
      final premium = raw['premium'];
      final atRaw = raw['checkedAt'];
      if (premium is! bool || atRaw is! String) {
        return (premium: false, source: EntitlementSource.none, at: null);
      }
      final at = DateTime.tryParse(atRaw);
      if (at == null) {
        return (premium: false, source: EntitlementSource.none, at: null);
      }
      if (DateTime.now().difference(at) > grace) {
        // Stale. A lapsed subscription should not survive a month of silence.
        return (premium: false, source: EntitlementSource.none, at: at);
      }
      // Only a *grant* is cached usable. A cached "not premium" is not a claim
      // worth honouring online-later; it is simply the absence of a grant.
      if (!premium) {
        return (premium: false, source: EntitlementSource.none, at: at);
      }
      return (premium: true, source: EntitlementSource.cache, at: at);
    } catch (error) {
      debugPrint('Entitlement cache read failed: $error');
      return (premium: false, source: EntitlementSource.none, at: null);
    }
  }

  /// Records what the store just said. Writes both directions: a revocation
  /// must clear a cached grant, or the cache outlives the subscription.
  static Future<void> write(
      {required bool premium, required DateTime at}) async {
    try {
      final file = await _file();
      await writeAtomically(
        file,
        jsonEncode({
          'premium': premium,
          'checkedAt': at.toUtc().toIso8601String(),
        }),
      );
    } catch (error) {
      debugPrint('Entitlement cache write failed: $error');
    }
  }

  /// Removes the cache. Used by delete-all-data: a user wiping the app should
  /// not leave a paid flag behind for the next install to inherit.
  static Future<void> clear() async {
    try {
      final file = await _file();
      if (file.existsSync()) await file.delete();
    } catch (error) {
      debugPrint('Entitlement cache clear failed: $error');
    }
  }
}
