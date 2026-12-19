import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/utils/atomic_write.dart';
import 'memory_compactor.dart';

/// One line of the conversation.
class ChatMessage {
  ChatMessage({required this.fromUser, required this.text, DateTime? at})
      : at = at ?? DateTime.now();

  final bool fromUser;
  final String text;
  final DateTime at;

  Map<String, dynamic> toJson() => {
        'u': fromUser,
        't': text,
        'at': at.millisecondsSinceEpoch,
      };

  static ChatMessage? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final text = raw['t'];
    if (text is! String || text.isEmpty) return null;
    final at = raw['at'];
    return ChatMessage(
      fromUser: raw['u'] == true,
      text: text,
      at: at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null,
    );
  }
}

/// Something the pet knows about its person, e.g. `name → Toufik`,
/// `likes → football`, `event → exam tomorrow`.
class MemoryFact {
  MemoryFact({required this.kind, required this.value, DateTime? at})
      : at = at ?? DateTime.now();

  final String kind;
  final String value;
  final DateTime at;

  Map<String, dynamic> toJson() =>
      {'k': kind, 'v': value, 'at': at.millisecondsSinceEpoch};

  static MemoryFact? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final kind = raw['k'];
    final value = raw['v'];
    if (kind is! String || value is! String) return null;
    final at = raw['at'];
    return MemoryFact(
      kind: kind,
      value: value,
      at: at is int ? DateTime.fromMillisecondsSinceEpoch(at) : null,
    );
  }
}

/// The pet's long-term memory: the conversation and the facts drawn from it.
///
/// Stored as one small JSON file next to the database. It never leaves the
/// phone, it is wiped with "Delete all data", and it is bounded so it cannot
/// grow without limit.
class ChatMemory extends ChangeNotifier {
  ChatMemory({this.fileProvider});

  /// Overridable for tests.
  final Future<File> Function()? fileProvider;

  static const int maxMessages = 200;
  static const int maxFacts = 40;

  /// How often the fact list is compacted. Weekly is enough: the list is
  /// small, and compaction is only useful when enough new facts have arrived
  /// to make room worth reclaiming.
  static const Duration compactionInterval = Duration(days: 7);

  final List<ChatMessage> _messages = <ChatMessage>[];
  final List<MemoryFact> _facts = <MemoryFact>[];
  DateTime? _lastCompactedAt;
  bool _loaded = false;
  Future<void>? _loading;

  List<ChatMessage> get messages => List.unmodifiable(_messages);
  List<MemoryFact> get facts => List.unmodifiable(_facts);
  bool get isLoaded => _loaded;

  /// When the fact list was last compacted, or null if it never was.
  DateTime? get lastCompactedAt => _lastCompactedAt;

  /// The user's name, if they ever told the pet.
  String? get userName {
    for (final fact in _facts.reversed) {
      if (fact.kind == 'name') return fact.value;
    }
    return null;
  }

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_memory.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final decoded = jsonDecode(await file.readAsString());
        if (decoded is Map) {
          _messages
            ..clear()
            ..addAll(
              (decoded['messages'] as List? ?? const [])
                  .map(ChatMessage.fromJson)
                  .whereType<ChatMessage>(),
            );
          _facts
            ..clear()
            ..addAll(
              (decoded['facts'] as List? ?? const [])
                  .map(MemoryFact.fromJson)
                  .whereType<MemoryFact>(),
            );
          final compactedAt = decoded['compactedAt'];
          if (compactedAt is int) {
            _lastCompactedAt = DateTime.fromMillisecondsSinceEpoch(compactedAt);
          }
        }
      }
    } catch (error) {
      debugPrint('Chat memory load failed: $error');
    }
    _loaded = true;
    notifyListeners();
  }

  /// Serialises writes.
  ///
  /// `remember(save: true)` is fire-and-forget on purpose: the caller is a UI
  /// callback and must not wait for the disk. But a JSON file written by two
  /// overlapping `writeAsString` calls has no ordering guarantee, and the
  /// older snapshot can land last - which is how a weekly compaction can be
  /// undone by a save that was already in flight. Chaining every write fixes
  /// the order without making any caller wait.
  Future<void> _writes = Future<void>.value();

  Future<void> _save() {
    final next = _writes.then((_) => _writeNow());
    // A failed write must not poison every later write.
    _writes = next.catchError((Object _) {});
    return next;
  }

  Future<void> _writeNow() async {
    try {
      final file = await _file();
      await writeAtomically(
        file,
        jsonEncode({
          'version': 1,
          'messages': _messages.map((m) => m.toJson()).toList(),
          'facts': _facts.map((f) => f.toJson()).toList(),
          if (_lastCompactedAt != null)
            'compactedAt': _lastCompactedAt!.millisecondsSinceEpoch,
        }),
      );
    } catch (error) {
      debugPrint('Chat memory save failed: $error');
    }
  }

  Future<void> add(ChatMessage message) async {
    await load();
    _messages.add(message);
    if (_messages.length > maxMessages) {
      _messages.removeRange(0, _messages.length - maxMessages);
    }
    if (message.fromUser) {
      for (final fact in extractFacts(message.text)) {
        remember(fact, save: false);
      }
    }
    notifyListeners();
    await _save();
  }

  void remember(MemoryFact fact, {bool save = true}) {
    // One name; for the rest, the same value is not stored twice.
    if (fact.kind == 'name') {
      _facts.removeWhere((f) => f.kind == 'name');
    } else {
      _facts.removeWhere(
        (f) =>
            f.kind == fact.kind &&
            f.value.toLowerCase() == fact.value.toLowerCase(),
      );
    }
    _facts.add(fact);
    if (_facts.length > maxFacts) {
      _facts.removeRange(0, _facts.length - maxFacts);
    }
    if (save) {
      notifyListeners();
      _save();
    }
  }

  Future<void> forgetFact(MemoryFact fact) async {
    _facts.remove(fact);
    notifyListeners();
    await _save();
  }

  /// Compacts the fact list if it is due, and returns what it did.
  ///
  /// Returns null when it is not due yet, so a caller can tell "nothing to do"
  /// from "did nothing". The clock is persisted, so a user who opens the app
  /// ten times a day does the work once a week.
  Future<CompactionReport?> compactIfDue({DateTime? now}) async {
    await load();
    final moment = now ?? DateTime.now();
    final last = _lastCompactedAt;
    if (last != null && moment.difference(last) < compactionInterval) {
      return null;
    }
    final report = MemoryCompactor.compact(
      _facts,
      now: moment,
      maxFacts: maxFacts,
    );
    _lastCompactedAt = moment;
    if (report.changed) {
      _facts
        ..clear()
        ..addAll(report.facts);
      notifyListeners();
    }
    await _save();
    return report;
  }

  Future<void> clear() async {
    _messages.clear();
    _facts.clear();
    _lastCompactedAt = null;
    notifyListeners();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  /// The last [count] messages, oldest first.
  List<ChatMessage> recent(int count) => _messages.length <= count
      ? List.of(_messages)
      : _messages.sublist(_messages.length - count);

  /// What the pet knows, as one compact line for the model's instructions.
  String factsSummary({int limit = 12}) {
    if (_facts.isEmpty) return '';
    final recentFacts =
        _facts.length <= limit ? _facts : _facts.sublist(_facts.length - limit);
    return recentFacts.map((f) => '${f.kind}: ${f.value}').join('; ');
  }

  /// A fact worth bringing up again (an event the user mentioned a day or
  /// more ago), so the pet can ask how it went.
  MemoryFact? followUpCandidate(DateTime now) {
    for (final fact in _facts.reversed) {
      if (fact.kind != 'event') continue;
      final age = now.difference(fact.at);
      if (age >= const Duration(hours: 16) && age <= const Duration(days: 4)) {
        return fact;
      }
    }
    return null;
  }

  static final List<(RegExp, String)> _patterns = <(RegExp, String)>[
    (
      RegExp(r"\b(?:my name is|i am called|call me)\s+([A-Za-z][\w'-]{1,20})",
          caseSensitive: false),
      'name'
    ),
    (RegExp(r'(?:اسمي|إسمي|ناديني|نادني)\s+([؀-ۿ\w]{2,20})'), 'name'),
    (
      RegExp(r"\bi (?:really )?(?:like|love|enjoy)\s+([^.,!?]{2,40})",
          caseSensitive: false),
      'likes'
    ),
    (RegExp(r'(?:أحب|احب|أعشق|نحب|يعجبني)\s+([^.,!؟?]{2,40})'), 'likes'),
    (
      RegExp(r"\bi (?:hate|don't like|dislike)\s+([^.,!?]{2,40})",
          caseSensitive: false),
      'dislikes'
    ),
    (
      RegExp(r'(?:أكره|اكره|لا أحب|لا احب|ما نحبش)\s+([^.,!؟?]{2,40})'),
      'dislikes'
    ),
    (
      RegExp(
          r"\b(?:i have|i've got)\s+(?:an? |my )?((?:exam|test|interview|match|trip|appointment|meeting)[^.,!?]{0,40})",
          caseSensitive: false),
      'event'
    ),
    (
      RegExp(
          r'(?:عندي|لدي|عندي غدا|غدا عندي)\s+((?:امتحان|إمتحان|اختبار|مقابلة|مباراة|سفر|موعد|اجتماع)[^.,!؟?]{0,40})'),
      'event'
    ),
    (
      RegExp(r'\bmy birthday is\s+([^.,!?]{2,30})', caseSensitive: false),
      'birthday'
    ),
    (RegExp(r'(?:عيد ميلادي|عيد ميلادي يوم)\s+([^.,!؟?]{2,30})'), 'birthday'),
  ];

  /// Rule-based fact extraction: cheap, offline, predictable, and good enough
  /// for names, likes and upcoming events. Works with or without a model.
  static List<MemoryFact> extractFacts(String text) {
    final facts = <MemoryFact>[];
    for (final (pattern, kind) in _patterns) {
      final match = pattern.firstMatch(text);
      if (match == null) continue;
      final value = match.group(1)!.trim();
      if (value.isEmpty) continue;
      facts.add(MemoryFact(kind: kind, value: value));
    }
    return facts;
  }
}
