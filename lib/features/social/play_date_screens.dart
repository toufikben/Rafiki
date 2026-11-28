import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/behavior_type.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/pet_provider.dart';
import '../../render/dog/dog_brain.dart';
import '../../render/dog/dog_rig.dart';
import '../../render/dog/dog_look.dart';
import '../../render/dog/dog_stage.dart';
import '../../render/dog/pet_look.dart';
import '../../services/system_service.dart';
import '../../social/friend_card.dart';
import '../../social/qr_view.dart';
import '../../services/haptics.dart';

final friendsProvider = Provider<FriendsStore>((ref) {
  final store = FriendsStore();
  store.load();
  ref.onDispose(store.dispose);
  return store;
});

/// Where dogs meet: your dog's QR code and code to share, a box to paste a
/// friend's code, and the friends who already came to play.
class PlayDateHub extends ConsumerStatefulWidget {
  const PlayDateHub({super.key});

  @override
  ConsumerState<PlayDateHub> createState() => _PlayDateHubState();
}

class _PlayDateHubState extends ConsumerState<PlayDateHub> {
  final TextEditingController _code = TextEditingController();
  late final FriendsStore _friends = ref.read(friendsProvider);

  @override
  void initState() {
    super.initState();
    _friends.addListener(_changed);
    unawaited(_friends.load());
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _friends.removeListener(_changed);
    _code.dispose();
    super.dispose();
  }

  void _openVisit(FriendCard card) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PlayDateScene(friend: card)),
    );
  }

  void _paste() {
    final l10n = AppLocalizations.of(context)!;
    final card = FriendCard.parse(_code.text);
    if (card == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l10n.playCodeInvalid)));
      return;
    }
    _code.clear();
    _openVisit(card);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    if (pet == null) return const SizedBox.shrink();
    final card = FriendCard.of(pet);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.playTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
            16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(l10n.playIntro(pet.name), style: const TextStyle(height: 1.4)),
          const SizedBox(height: 16),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: QrView(data: card.link, size: 230),
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.playScanHint,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.share_rounded),
                label: Text(l10n.playShareCode),
                onPressed: () => SystemService.shareText(
                    l10n.playShareText(pet.name, card.link)),
              ),
              OutlinedButton.icon(
                icon: const Icon(Icons.copy_rounded),
                label: Text(l10n.playCopyCode),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: card.link));
                  ScaffoldMessenger.of(context)
                      .showSnackBar(SnackBar(content: Text(l10n.playCopied)));
                },
              ),
            ],
          ),
          const Divider(height: 32),
          Text(l10n.playVisitTitle,
              style:
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  decoration: InputDecoration(hintText: l10n.playPasteHint),
                  onSubmitted: (_) => _paste(),
                ),
              ),
              IconButton.filled(
                icon: const Icon(Icons.pets_rounded),
                onPressed: _paste,
              ),
            ],
          ),
          if (_friends.friends.isNotEmpty) ...[
            const Divider(height: 32),
            Text(l10n.playFriends,
                style:
                    const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            for (final f in _friends.friends.reversed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(
                    backgroundColor: f.card.look.coat.fur,
                    child: const Text('🐶')),
                title: Text(f.card.name),
                subtitle: Text(l10n.playVisits(f.visits)),
                trailing: TextButton(
                  onPressed: () => _openVisit(f.card),
                  child: Text(l10n.playAgain),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Two dogs playing together: they greet, chase each other, bow, jump, and
/// settle side by side; then they are friends.
class PlayDateScene extends ConsumerStatefulWidget {
  const PlayDateScene({super.key, required this.friend});
  final FriendCard friend;

  @override
  ConsumerState<PlayDateScene> createState() => _PlayDateSceneState();
}

class _PlayDateSceneState extends ConsumerState<PlayDateScene> {
  late final DogBrain _mine = DogBrain(
    seed: 23,
    kind: PetKind.of(ref.read(petProvider)?.species ?? 'dog'),
  );
  // A friend's cat can visit a dog, a rabbit a cat…
  late final DogBrain _theirs = DogBrain(seed: 29, kind: widget.friend.kind);
  final ValueNotifier<Rect> _hitMine = ValueNotifier<Rect>(Rect.zero);
  final ValueNotifier<Rect> _hitTheirs = ValueNotifier<Rect>(Rect.zero);
  double _t = 0;
  Offset _posMine = const Offset(0.25, 0.3);
  Offset _posTheirs = const Offset(0.75, 0.3);
  Offset _velMine = Offset.zero;
  Offset _velTheirs = Offset.zero;
  bool _done = false;
  int _beat = -1;

  static const double _duration = 22;

  @override
  void dispose() {
    _hitMine.dispose();
    _hitTheirs.dispose();
    super.dispose();
  }

  /// The choreography, beat by beat, on the stage's clock.
  void _tick(double dt) {
    if (_done) return;
    _t += dt;
    final beat = (_t / 2.2).floor();
    if (beat != _beat) {
      _beat = beat;
      _onBeat(beat);
    }
    // Phases: greet (0-4 s), chase (4-12 s), play (12-18 s), rest (18+ s).
    Offset targetMine;
    Offset targetTheirs;
    if (_t < 4) {
      targetMine = const Offset(0.42, 0.3);
      targetTheirs = const Offset(0.58, 0.3);
    } else if (_t < 12) {
      final a = (_t - 4) * 0.9;
      targetTheirs = Offset(0.5 + math.cos(a) * 0.32, 0.3 + math.sin(a) * 0.25);
      targetMine = Offset(
          0.5 + math.cos(a - 0.7) * 0.32, 0.3 + math.sin(a - 0.7) * 0.25);
    } else if (_t < 18) {
      targetMine = const Offset(0.3, 0.2);
      targetTheirs = const Offset(0.7, 0.2);
    } else {
      // Side by side, close but not on top of each other.
      targetMine = const Offset(0.33, 0.1);
      targetTheirs = const Offset(0.67, 0.1);
    }
    Offset step(Offset pos, Offset target, void Function(Offset v) setVel) {
      final d = target - pos;
      final dist = d.distance;
      final speed = math.min(0.35, dist * 3);
      final v = dist < 0.005 ? Offset.zero : d / dist * speed;
      setVel(v);
      return pos + v * dt;
    }

    _posMine = step(_posMine, targetMine, (v) => _velMine = v);
    _posTheirs = step(_posTheirs, targetTheirs, (v) => _velTheirs = v);
    if (_t >= _duration) unawaited(_finish());
  }

  void _onBeat(int beat) {
    switch (beat) {
      case 0:
        _mine.react('pet');
        _theirs.react('pet');
      case 1:
        _mine.bark(times: 1);
      case 2:
        _theirs.bark(times: 1);
      case 6:
        _mine.react('play');
        _theirs.react('play');
      case 7:
        _mine.perform(DogAction.jump);
      case 8:
        _theirs.perform(DogAction.jump);
      case 9:
        _mine.perform(DogAction.chaseTail);
        _theirs.perform(DogAction.wiggle);
    }
  }

  Future<void> _finish() async {
    if (_done) return;
    _done = true;
    final l10n = AppLocalizations.of(context)!;
    final friend = await ref.read(friendsProvider).visit(widget.friend);
    if (!mounted) return;
    ref
        .read(petProvider.notifier)
        .shareHabit('play', xp: friend.visits == 1 ? 15 : 5, change: (p) {
      p.happiness = math.min(1.0, p.happiness + 0.15);
      p.affection = math.min(1.0, p.affection + 0.05);
    });
    _mine.particles.hearts(_mine.skeleton.headCenter, count: 6);
    _theirs.particles.hearts(_theirs.skeleton.headCenter, count: 6);
    Sense.mediumImpact();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(friend.visits == 1
          ? l10n.playNewFriend(widget.friend.name)
          : l10n.playWelcomeBack(widget.friend.name, friend.visits)),
    ));
  }

  BehaviorType _behavior(Offset vel) {
    if (_done || _t >= 18) return BehaviorType.idle;
    final s = vel.distance;
    if (s > 0.25) return BehaviorType.running;
    if (s > 0.02) return BehaviorType.walking;
    return BehaviorType.idle;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final pet = ref.watch(petProvider);
    final look = pet?.look ?? DogLook.classic;
    return Scaffold(
      appBar: AppBar(
          title:
              Text(l10n.playSceneTitle(pet?.name ?? '', widget.friend.name))),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF7EC8F0), Color(0xFFB9E4A8), Color(0xFF7DBF6A)],
            stops: [0.0, 0.55, 1.0],
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            DogStage(
              brain: _theirs,
              look: widget.friend.look,
              world: () => _posTheirs,
              velocity: () => _velTheirs,
              behavior: () => _behavior(_velTheirs),
              hitRegion: _hitTheirs,
              scale: 0.4,
              onTapPet: () => _theirs.react('pet'),
            ),
            DogStage(
              brain: _mine,
              look: look,
              world: () => _posMine,
              velocity: () => _velMine,
              behavior: () => _behavior(_velMine),
              hitRegion: _hitMine,
              scale: 0.4,
              onTick: _tick,
              onTapPet: () => _mine.react('pet'),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: 16,
              child: Text(
                _done ? l10n.playFriendsNow : l10n.playPlaying,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF1B3A1B),
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
