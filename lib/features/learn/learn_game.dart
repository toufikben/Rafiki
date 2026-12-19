import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/utils/atomic_write.dart';
import 'word_bank.dart';

/// One question: a picture and three words to choose from.
class LearnQuestion {
  const LearnQuestion(this.word, this.options);
  final LearnWord word;

  /// Three different words (one is [word]), shuffled.
  final List<LearnWord> options;
}

/// The word game's memory: which words the child knows and which ones keep
/// slipping, so those come back more often (a light spaced repetition).
class LearnGame extends ChangeNotifier {
  LearnGame({this.fileProvider, Random? random}) : _random = random ?? Random();

  final Future<File> Function()? fileProvider;
  final Random _random;

  /// Correct answers in a row per word (keyed by the English word + emoji).
  final Map<String, int> _streak = <String, int>{};
  int stars = 0;
  Future<void>? _loading;
  LearnWord? _last;

  static String keyOf(LearnWord w) => '${w.emoji}:${w.en}';

  /// A word is known after three right answers in a row.
  bool knows(LearnWord w) => (_streak[keyOf(w)] ?? 0) >= 3;

  int knownIn(String category) =>
      learnWords.where((w) => w.category == category && knows(w)).length;

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_learn.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is Map) {
          stars = (j['stars'] as num?)?.toInt() ?? 0;
          final s = j['streak'];
          if (s is Map) {
            s.forEach((k, v) {
              if (v is num) _streak['$k'] = v.toInt();
            });
          }
        }
      }
    } catch (error) {
      debugPrint('Learn load failed: $error');
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    try {
      final file = await _file();
      await writeAtomically(
          file, jsonEncode({'stars': stars, 'streak': _streak}));
    } catch (error) {
      debugPrint('Learn save failed: $error');
    }
  }

  /// The next question in [category]: words not yet known are far more
  /// likely, the last word never repeats straight away.
  LearnQuestion next(String category) {
    final pool = learnWords.where((w) => w.category == category).toList();
    final weights = <double>[
      for (final w in pool)
        if (w == _last)
          0.0
        else if (knows(w))
          1.0
        else
          4.0 + 2.0 * (3 - (_streak[keyOf(w)] ?? 0)).clamp(0, 3).toDouble(),
    ];
    final total = weights.fold<double>(0, (a, b) => a + b);
    var roll = _random.nextDouble() * total;
    var pick = pool.first;
    for (var i = 0; i < pool.length; i++) {
      roll -= weights[i];
      if (roll <= 0) {
        pick = pool[i];
        break;
      }
    }
    _last = pick;
    final others = pool.where((w) => w != pick && w.en != pick.en).toList()
      ..shuffle(_random);
    final options = [pick, ...others.take(2)]..shuffle(_random);
    return LearnQuestion(pick, options);
  }

  /// Records an answer; true when it was right.
  Future<bool> answer(LearnQuestion q, LearnWord chosen) async {
    await load();
    final right = chosen == q.word;
    final key = keyOf(q.word);
    if (right) {
      _streak[key] = (_streak[key] ?? 0) + 1;
      stars++;
    } else {
      _streak[key] = 0;
    }
    await _save();
    return right;
  }

  Future<void> clear() async {
    _streak.clear();
    stars = 0;
    notifyListeners();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
