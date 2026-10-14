import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'system_service.dart';

/// When to ask for a store rating, and when the pet may joke about AnimAi+.
///
/// The Play review sheet is shown only right after a happy moment (a pet
/// grows up, masters a trick, finishes a play-date), never in the first
/// three days, at most once a month and three times ever, and never in kids
/// mode (the caller checks). Play adds its own quota on top.
class ReviewService {
  ReviewService({this.fileProvider, DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final Future<File> Function()? fileProvider;
  final DateTime Function() _now;

  static final ReviewService instance = ReviewService();

  DateTime? _firstSeen;
  DateTime? _lastAsked;
  int _asked = 0;
  DateTime? _lastPitch;
  bool _loaded = false;

  static const Duration minAge = Duration(days: 3);
  static const Duration askGap = Duration(days: 30);
  static const int maxAsks = 3;
  static const Duration pitchGap = Duration(days: 3);

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_review.json');
  }

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is Map) {
          _firstSeen = DateTime.tryParse('${j['first']}');
          _lastAsked = DateTime.tryParse('${j['asked_at']}');
          _asked = (j['asked'] as num?)?.toInt() ?? 0;
          _lastPitch = DateTime.tryParse('${j['pitch_at']}');
        }
      }
    } catch (error) {
      debugPrint('Review state load failed: $error');
    }
    if (_firstSeen == null) {
      _firstSeen = _now();
      await _save();
    }
  }

  Future<void> _save() async {
    try {
      final file = await _file();
      await file.writeAsString(jsonEncode({
        'first': _firstSeen?.toIso8601String(),
        'asked_at': _lastAsked?.toIso8601String(),
        'asked': _asked,
        'pitch_at': _lastPitch?.toIso8601String(),
      }));
    } catch (error) {
      debugPrint('Review state save failed: $error');
    }
  }

  /// Whether a happy moment now may lead to the review sheet.
  Future<bool> mayAsk() async {
    await load();
    final now = _now();
    if (_asked >= maxAsks) return false;
    if (now.difference(_firstSeen ?? now) < minAge) return false;
    if (_lastAsked != null && now.difference(_lastAsked!) < askGap) return false;
    return true;
  }

  /// After a happy moment: maybe show Play's review sheet.
  Future<void> afterHappyMoment() async {
    if (!await mayAsk()) return;
    _lastAsked = _now();
    _asked++;
    await _save();
    await SystemService.requestReview();
  }

  /// Whether the pet may make its little AnimAi+ joke now (every few days).
  Future<bool> mayPitch() async {
    await load();
    final now = _now();
    if (now.difference(_firstSeen ?? now) < const Duration(days: 1)) return false;
    if (_lastPitch != null && now.difference(_lastPitch!) < pitchGap) return false;
    _lastPitch = now;
    await _save();
    return true;
  }
}
