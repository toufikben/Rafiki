import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';

String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

/// Kids mode: a parent PIN guards settings and purchases, the chat stays on
/// the simple built-in brain (never the model), no ads or paid offers are
/// shown, and an optional daily play limit puts the pet to bed.
///
/// The PIN is stored only as a salted SHA-256 hash.
class KidsMode extends ChangeNotifier {
  KidsMode({DateTime Function()? clock, this.persist = true})
      : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;

  /// Off in tests: no database.
  final bool persist;

  bool _enabled = false;
  String _pinHash = '';
  int _limitMinutes = 0;
  String _day = '';
  int _minutes = 0;
  bool _loaded = false;

  bool get enabled => _enabled;

  /// 0 = no limit.
  int get limitMinutes => _limitMinutes;
  int get minutesToday => _day == _dayKey(_clock()) ? _minutes : 0;
  bool get loaded => _loaded;

  /// The daily play time is used up.
  bool get resting =>
      _enabled && _limitMinutes > 0 && minutesToday >= _limitMinutes;

  static String hashPin(String pin) =>
      sha256.convert(utf8.encode('rafiq-kids:$pin')).toString();

  bool verify(String pin) => _pinHash.isNotEmpty && hashPin(pin) == _pinHash;

  Future<void> load() async {
    if (!persist) {
      _loaded = true;
      return;
    }
    try {
      final s = await Database.getSettings();
      _enabled = s.kidsMode;
      _pinHash = s.parentPinHash;
      // Fields added after the settings row was saved read back as the
      // minimum integer in Isar: treat anything negative as unset.
      _limitMinutes = s.kidsLimitMinutes < 0 ? 0 : s.kidsLimitMinutes;
      _day = s.kidsDay;
      _minutes = s.kidsMinutes < 0 ? 0 : s.kidsMinutes;
    } catch (error) {
      debugPrint('Kids mode load failed: $error');
    }
    _loaded = true;
    notifyListeners();
  }

  /// The last [_save] did not reach the database.
  ///
  /// The in-memory flags are already changed by the time the write is tried,
  /// so a switch reading "on" is not evidence the setting survived a restart.
  /// Settings reads this after a toggle to say so instead of letting the parent
  /// believe a PIN and a limit were stored that never were.
  bool get saveFailed => _saveFailed;
  bool _saveFailed = false;

  Future<void> _save() async {
    notifyListeners();
    if (!persist) return;
    try {
      final s = await Database.getSettings();
      s
        ..kidsMode = _enabled
        ..parentPinHash = _pinHash
        ..kidsLimitMinutes = _limitMinutes
        ..kidsDay = _day
        ..kidsMinutes = _minutes;
      await Database.saveSettings(s);
      _saveFailed = false;
    } catch (error) {
      debugPrint('Kids mode save failed: $error');
      _saveFailed = true;
    }
  }

  Future<void> enable({required String pin, required int limitMinutes}) async {
    _enabled = true;
    _pinHash = hashPin(pin);
    _limitMinutes = limitMinutes;
    await _save();
  }

  /// Turns kids mode off; false when the PIN is wrong.
  Future<bool> disable(String pin) async {
    if (!verify(pin)) return false;
    _enabled = false;
    await _save();
    return true;
  }

  Future<bool> setLimit(String pin, int limitMinutes) async {
    if (!verify(pin)) return false;
    _limitMinutes = limitMinutes;
    await _save();
    return true;
  }

  /// A parent grants more play time today; false when the PIN is wrong.
  Future<bool> extendToday(String pin, {int minutes = 15}) async {
    if (!verify(pin)) return false;
    _minutes = (minutesToday - minutes).clamp(0, 24 * 60);
    _day = _dayKey(_clock());
    await _save();
    return true;
  }

  /// One more minute of play, counted while the app is on screen.
  Future<void> tickMinute() async {
    if (!_enabled) return;
    final key = _dayKey(_clock());
    if (_day != key) {
      _day = key;
      _minutes = 0;
    }
    _minutes++;
    await _save();
  }
}

final kidsModeProvider = ChangeNotifierProvider<KidsMode>((ref) {
  final kids = KidsMode();
  kids.load();
  return kids;
});
