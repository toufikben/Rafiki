import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import '../core/models/pet_state.dart';
import '../core/utils/atomic_write.dart';
import '../render/dog/dog_look.dart';
import '../render/dog/dog_rig.dart';

/// A dog's visiting card: enough to draw it and greet it on another phone.
/// Shared as a QR code or a short text code; no server, no account.
class FriendCard {
  const FriendCard({
    required this.name,
    this.lookSeed = 0,
    this.lookJson = '',
    this.outfitJson = '',
    this.gender = 'm',
    this.personality = '',
    this.species = 'dog',
  });

  /// dog, cat or bunny.
  final String species;
  PetKind get kind => PetKind.of(species);

  final String name;
  final int lookSeed;
  final String lookJson;
  final String outfitJson;
  final String gender;
  final String personality;

  static const String scheme = 'animai';
  static const String host = 'visit';

  DogLook get look => DogLook.resolve(
        seed: lookSeed,
        lookJson: lookJson,
        outfitJson: outfitJson,
        kind: kind,
      );

  factory FriendCard.of(PetState pet) => FriendCard(
        name: pet.name,
        lookSeed: pet.lookSeed,
        lookJson: pet.lookJson,
        outfitJson: pet.outfitJson,
        gender: pet.gender,
        personality: pet.personality,
        species: pet.species,
      );

  Map<String, dynamic> toJson() => {
        'v': 1,
        'n': name,
        's': lookSeed,
        if (lookJson.isNotEmpty) 'l': lookJson,
        if (outfitJson.isNotEmpty) 'o': outfitJson,
        'g': gender,
        if (personality.isNotEmpty) 'p': personality,
        if (species != 'dog') 'k': species,
      };

  static FriendCard? fromJson(Object? raw) {
    if (raw is! Map || raw['n'] is! String) return null;
    final name = (raw['n'] as String).trim();
    if (name.isEmpty || name.length > 20) return null;
    return FriendCard(
      name: name,
      lookSeed: (raw['s'] as num?)?.toInt() ?? 0,
      lookJson: raw['l'] is String ? raw['l'] as String : '',
      outfitJson: raw['o'] is String ? raw['o'] as String : '',
      gender: raw['g'] == 'f' ? 'f' : 'm',
      personality: raw['p'] is String ? raw['p'] as String : '',
      species:
          raw['k'] == 'cat' || raw['k'] == 'bunny' ? raw['k'] as String : 'dog',
    );
  }

  /// The short code inside the link and the QR.
  String get code =>
      base64Url.encode(utf8.encode(jsonEncode(toJson()))).replaceAll('=', '');

  /// `animai://visit/<code>`: phone cameras open it straight in the app.
  String get link => '$scheme://$host/$code';

  /// Reads a card from a link, a bare code, or text that contains either
  /// (as pasted from a chat message).
  static FriendCard? parse(String text) {
    final match = RegExp(r'(?:animai://visit/)?([A-Za-z0-9_-]{16,})')
        .allMatches(text.trim());
    for (final m in match) {
      var code = m.group(1)!;
      code += '=' * ((4 - code.length % 4) % 4);
      try {
        final card = fromJson(jsonDecode(utf8.decode(base64Url.decode(code))));
        if (card != null) return card;
      } catch (_) {}
    }
    return null;
  }
}

/// A dog that came to visit, remembered.
class Friend {
  Friend({required this.card, required this.visits, required this.last});
  final FriendCard card;
  int visits;
  DateTime last;

  Map<String, dynamic> toJson() =>
      {'c': card.toJson(), 'v': visits, 'at': last.toIso8601String()};

  static Friend? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final card = FriendCard.fromJson(raw['c']);
    if (card == null) return null;
    return Friend(
      card: card,
      visits: (raw['v'] as num?)?.toInt() ?? 1,
      last: DateTime.tryParse('${raw['at']}') ?? DateTime.now(),
    );
  }
}

/// The dog's friends. Local JSON, wiped with "Delete all data".
class FriendsStore extends ChangeNotifier {
  FriendsStore({this.fileProvider});

  final Future<File> Function()? fileProvider;
  final List<Friend> _friends = <Friend>[];
  Future<void>? _loading;

  List<Friend> get friends => List.unmodifiable(_friends);

  Future<File> _file() async {
    if (fileProvider != null) return fileProvider!();
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/rafiq_friends.json');
  }

  Future<void> load() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final file = await _file();
      if (await file.exists()) {
        final j = jsonDecode(await file.readAsString());
        if (j is List) {
          _friends.addAll(j.map(Friend.fromJson).whereType<Friend>());
        }
      }
    } catch (error) {
      debugPrint('Friends load failed: $error');
    }
    notifyListeners();
  }

  /// Records a visit; returns the friend (new or updated).
  Future<Friend> visit(FriendCard card) async {
    await load();
    final existing = _friends
        .where(
            (f) => f.card.name == card.name && f.card.lookSeed == card.lookSeed)
        .firstOrNull;
    final now = DateTime.now();
    final friend = existing ?? Friend(card: card, visits: 0, last: now);
    friend
      ..visits += 1
      ..last = now;
    if (existing == null) _friends.add(friend);
    notifyListeners();
    try {
      final file = await _file();
      await writeAtomically(
          file, jsonEncode(_friends.map((f) => f.toJson()).toList()));
    } catch (error) {
      debugPrint('Friends save failed: $error');
    }
    return friend;
  }

  Future<void> clear() async {
    _friends.clear();
    notifyListeners();
    try {
      final file = await _file();
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
