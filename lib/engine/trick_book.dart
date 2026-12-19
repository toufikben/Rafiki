import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../ai/joke_book.dart';
import '../core/utils/atomic_write.dart';

/// A trick the dog can learn by voice.
enum Trick { sit, lieDown, paw, spin, speak, jump, rollOver }

/// What happened when the user gave a command.
enum TrickResult {
  /// The dog did it.
  done,

  /// The dog tried something else / tilted its head: still learning.
  confused,
}

/// The dog's training: how well it knows each trick, learned the way a real
/// puppy learns, by repetition and praise. One small JSON file.
///
/// Every attempt teaches a little; a success followed by praise teaches a
/// lot. A trick counts as mastered from [masteredAt].
class TrickBook extends ChangeNotifier {
  TrickBook({this.fileProvider, Random? random}) : _random = random ?? Random();

  final Future<File> Function()? fileProvider;
  final Random _random;

  static const double startSkill = 0.12;
  static const double masteredAt = 0.85;

  final Map<Trick, double> _skill = {
    for (final t in Trick.values) t: startSkill
  };
  final Map<Trick, int> _attempts = {for (final t in Trick.values) t: 0};
  Trick? _awaitingPraise;
  DateTime? _praiseUntil;
  Future<void>? _loading;

  double skill(Trick t) => _skill[t]!;
  int attempts(Trick t) => _attempts[t]!;
  bool mastered(Trick t) => _skill[t]! >= masteredAt;
  int get masteredCount => Trick.values.where(mastered).length;

  /// Words that mean each trick, English and Arabic (MSA and dialects).
  static const Map<Trick, List<String>> words = {
    // English commands also appear as an Arabic recogniser writes them
    // ("جامب", "سيت داون").
    Trick.sit: [
      'sit',
      'sit down',
      'set',
      'اجلس',
      'إجلس',
      'جلس',
      'اقعد',
      'أقعد',
      'قعد',
      'اگعد',
      'اجلسي',
      'اقعدي',
      'جلوس',
      'قعمز',
      'كعمز',
      'سيت',
      'سيت داون',
      'سته',
      'ستي',
      'ست داون',
      'ست',
    ],
    Trick.lieDown: [
      'lie down',
      'down',
      'lay down',
      'تمدد',
      'انبطح',
      'ارقد',
      'استلق',
      'استلقي',
      'نام',
      'تمددي',
      'ارقدي',
      'رقد',
      'داون',
      'لاي داون',
    ],
    Trick.paw: [
      'paw',
      'shake',
      'give me your paw',
      'high five',
      'هات يدك',
      'اعطني يدك',
      'أعطني يدك',
      'يدك',
      'سلم',
      'سلملي',
      'كف',
      'عطيني يدك',
      'باو',
      'شيك',
      'هاي فايف',
    ],
    Trick.spin: [
      'spin',
      'turn around',
      'دور',
      'استدر',
      'لف',
      'دوري',
      'لفي',
      'دورة',
      'سبين',
      'دور دور',
      'تيرن',
    ],
    Trick.speak: [
      'speak',
      'bark',
      'انبح',
      'تكلم',
      'هوهو',
      'انبحي',
      'عوعو',
      'نبح',
      'سبيك',
      'بارك',
      'هاو هاو'
    ],
    Trick.jump: [
      'jump',
      'jump up',
      'up',
      'hop',
      'اقفز',
      'إقفز',
      'قفز',
      'نط',
      'انقز',
      'نقز',
      'اقفزي',
      'نطي',
      'قفزة',
      'اطلع',
      'اقفذ',
      'إقفذ',
      'جامب',
      'جمب',
      'جومب',
      'اقفز اقفز',
      'جنب',
      'جبر',
      'جمپ',
      'جامپ',
    ],
    Trick.rollOver: [
      'roll',
      'roll over',
      'تدحرج',
      'تدحرجي',
      'تقلب',
      'تقلبي',
      'اتقلب',
      'تمرغ',
      'دحرج',
      'تكركب',
      'رول',
      'رول اوفر',
    ],
  };

  static const List<String> praiseWords = [
    'good boy',
    'good girl',
    'good dog',
    'well done',
    'bravo',
    'great',
    'قود بوي',
    'جود بوي',
    'قود جيرل',
    'شطور',
    'حبيبي شاطر',
    'ممتازه',
    'برافو عليك',
    'مبروك',
    'شاطر',
    'شاطرة',
    'برافو',
    'أحسنت',
    'احسنت',
    'ممتاز',
    'رائع',
    'عافاك',
    'صحيت',
    'يعطيك الصحة',
    'زوين',
    'ولد مليح',
  ];

  /// The trick a spoken sentence asks for, or null.
  ///
  /// Whole words, longest phrase first. Failing that, a recogniser's
  /// one-letter slip ("تجدحرج" for "تدحرج") on a word of four letters or
  /// more still counts.
  static Trick? parse(String heard) {
    final normal = JokeBook.normalize(heard);
    final text = ' $normal ';
    Trick? best;
    var bestLen = 0;
    for (final entry in words.entries) {
      for (final w in entry.value) {
        final n = JokeBook.normalize(w);
        if (n.isEmpty) continue;
        // Whole words only; the longest phrase wins ("lie down" over "down").
        if (text.contains(' $n ') && n.length > bestLen) {
          best = entry.key;
          bestLen = n.length;
        }
      }
    }
    if (best != null) return best;
    final tokens = normal.split(' ').where((t) => t.length >= 4).toList();
    for (final entry in words.entries) {
      for (final w in entry.value) {
        final n = JokeBook.normalize(w);
        if (n.length < 4 || n.contains(' ')) continue;
        for (final t in tokens) {
          if ((t.length - n.length).abs() <= 1 && _oneEdit(t, n)) {
            return entry.key;
          }
        }
      }
    }
    return null;
  }

  /// Whether [a] and [b] differ by at most one insertion, deletion or
  /// substitution.
  static bool _oneEdit(String a, String b) {
    if (a == b) return true;
    if (a.length < b.length) return _oneEdit(b, a);
    var i = 0, j = 0, edits = 0;
    while (i < a.length && j < b.length) {
      if (a[i] == b[j]) {
        i++;
        j++;
        continue;
      }
      if (++edits > 1) return false;
      if (a.length == b.length) {
        i++;
        j++;
      } else {
        i++;
      }
    }
    return edits + (a.length - i) + (b.length - j) <= 1;
  }

  static bool isPraise(String heard) {
    final text = ' ${JokeBook.normalize(heard)} ';
    return praiseWords.any((w) => text.contains(' ${JokeBook.normalize(w)} '));
  }

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_tricks.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is Map) {
          for (final t in Trick.values) {
            final e = j[t.name];
            if (e is Map) {
              _skill[t] =
                  ((e['s'] as num?)?.toDouble() ?? startSkill).clamp(0.0, 1.0);
              _attempts[t] = (e['a'] as num?)?.toInt() ?? 0;
            }
          }
        }
      }
    } catch (error) {
      debugPrint('Trick book load failed: $error');
    }
    notifyListeners();
  }

  Future<void> _save() async {
    notifyListeners();
    try {
      final file = await _file();
      await writeAtomically(
        file,
        jsonEncode({
          for (final t in Trick.values)
            t.name: {'s': _skill[t], 'a': _attempts[t]},
        }),
      );
    } catch (error) {
      debugPrint('Trick book save failed: $error');
    }
  }

  /// The user asked for [trick]: does the dog get it? Learning a little
  /// either way.
  Future<TrickResult> attempt(Trick trick, {DateTime? now}) async {
    await load();
    final s = _skill[trick]!;
    _attempts[trick] = _attempts[trick]! + 1;
    // A beginner already gets it most of the time: a dog that ignores
    // commands feels broken, not untrained. Practice makes it certain.
    final success = _random.nextDouble() < 0.8 + s * 0.2;
    if (success) {
      _skill[trick] = s + (1 - s) * 0.05;
      _awaitingPraise = trick;
      _praiseUntil = (now ?? DateTime.now()).add(const Duration(seconds: 8));
    } else {
      _skill[trick] = s + (1 - s) * 0.025;
      _awaitingPraise = null;
    }
    await _save();
    return success ? TrickResult.done : TrickResult.confused;
  }

  /// Praise (a stroke, a pat or "good boy") right after a success teaches the
  /// most. Returns the trick that was reinforced, or null if there was none.
  Future<Trick?> praise({DateTime? now}) async {
    final trick = _awaitingPraise;
    final until = _praiseUntil;
    if (trick == null ||
        until == null ||
        (now ?? DateTime.now()).isAfter(until)) {
      return null;
    }
    _awaitingPraise = null;
    final s = _skill[trick]!;
    _skill[trick] = s + (1 - s) * 0.14;
    await _save();
    return trick;
  }

  Future<void> clear() async {
    for (final t in Trick.values) {
      _skill[t] = startSkill;
      _attempts[t] = 0;
    }
    _awaitingPraise = null;
    notifyListeners();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
