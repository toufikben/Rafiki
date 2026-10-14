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
import '../../social/nearby_play.dart';
import '../../core/kids_mode.dart';
import '../../services/review_service.dart';
import '../../social/qr_view.dart';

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

  // --- Nearby: two phones side by side --------------------------------------

  NearbySession? _nearby;
  bool _asking = false;
  bool _starting = false;

  Future<void> _findNearby() async {
    final pet = ref.read(petProvider);
    if (pet == null) return;
    final l10n = AppLocalizations.of(context)!;
    final session = NearbySession()..addListener(_onNearby);
    setState(() => _nearby = session);
    if (!await session.start(FriendCard.of(pet)) && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.nearbyNeedsPermission)));
      _stopNearby();
    }
  }

  void _stopNearby({bool redraw = true}) {
    final session = _nearby;
    _nearby = null;
    if (session != null) {
      session.removeListener(_onNearby);
      session.dispose();
    }
    if (redraw && mounted) setState(() {});
  }

  Future<void> _onNearby() async {
    final session = _nearby;
    if (session == null || !mounted) return;
    setState(() {});
    final l10n = AppLocalizations.of(context)!;
    // Someone asks to play: the owner decides.
    final incoming = session.incoming;
    if (incoming != null && !_asking) {
      _asking = true;
      final yes = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => AlertDialog(
          icon: Text(_kindEmoji(incoming.kind), style: const TextStyle(fontSize: 40)),
          title: Text(l10n.nearbyRequestTitle(incoming.name)),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.notNow)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.nearbyPlay)),
          ],
        ),
      );
      _asking = false;
      await session.answer(yes == true);
    }
    // Connected and both cards known: start together.
    final friend = session.friend;
    if (session.state == NearbyState.connected && friend != null && !_starting) {
      _starting = true;
      await session.startSignal;
      if (!mounted) return;
      session.removeListener(_onNearby);
      _nearby = null;
      _starting = false;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(builder: (_) => PlayDateScene(friend: friend, session: session)),
      );
      if (mounted) setState(() {});
    }
  }

  static String _kindEmoji(String kind) => switch (kind) {
        'cat' => '🐱',
        'bunny' => '🐰',
        _ => '🐶',
      };

  Widget _nearbySection(AppLocalizations l10n) {
    final session = _nearby;
    final pets = session?.found.values.toList() ?? const <NearbyPet>[];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.nearbyTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(height: 4),
            Text(l10n.nearbyIntro, style: const TextStyle(color: Colors.white70, height: 1.35)),
            const SizedBox(height: 10),
            if (session == null)
              FilledButton.icon(
                onPressed: _findNearby,
                icon: const Icon(Icons.wifi_tethering_rounded),
                label: Text(l10n.nearbyFind),
              )
            else ...[
              Row(
                children: [
                  const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(session.state == NearbyState.connecting
                        ? l10n.nearbyConnecting
                        : l10n.nearbySearching),
                  ),
                  TextButton(onPressed: _stopNearby, child: Text(l10n.nearbyStop)),
                ],
              ),
              for (final p in pets)
                ListTile(
                  leading: Text(_kindEmoji(p.kind), style: const TextStyle(fontSize: 28)),
                  title: Text(p.name),
                  trailing: FilledButton(
                    onPressed: session.state == NearbyState.searching ? () => session.connect(p) : null,
                    child: Text(l10n.nearbyPlay),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _stopNearby(redraw: false);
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
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.playCodeInvalid)));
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
        padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(l10n.playIntro(pet.name), style: const TextStyle(height: 1.4)),
          const SizedBox(height: 12),
          _nearbySection(l10n),
          const SizedBox(height: 16),
          Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: QrView(data: card.link, size: 230),
            ),
          ),
          const SizedBox(height: 8),
          Text(l10n.playScanHint, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.share_rounded),
                label: Text(l10n.playShareCode),
                onPressed: () => SystemService.shareText(l10n.playShareText(pet.name, card.link)),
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
          Text(l10n.playVisitTitle, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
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
            Text(l10n.playFriends, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            for (final f in _friends.friends.reversed)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(backgroundColor: f.card.look.coat.fur, child: const Text('🐶')),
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
  const PlayDateScene({super.key, required this.friend, this.session});
  final FriendCard friend;

  /// Set when the friend's phone is right here (a live nearby play-date):
  /// taps are shared and the play lasts a little longer.
  final NearbySession? session;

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
  StreamSubscription<Map<String, Object?>>? _live;

  double get _duration => widget.session == null ? 22 : 30;

  PetKind get _myKind => _mine.kind;
  PetKind get _theirKind => _theirs.kind;

  /// Who runs ahead in the chase: a cat or a rabbit runs from a dog, and
  /// the dog chases. Between equals, the guest leads.
  bool get _mineLeads {
    if (_myKind == _theirKind) return false;
    if (_theirKind == PetKind.dog) return true;
    if (_myKind == PetKind.dog) return false;
    return _myKind == PetKind.cat;
  }

  /// A cat meeting a dog bats at it now and then.
  bool get _catAndDog =>
      {_myKind, _theirKind}.containsAll(const {PetKind.cat, PetKind.dog});

  @override
  void initState() {
    super.initState();
    _live = widget.session?.messages.listen((m) {
      if (!mounted) return;
      switch (m['t']) {
        // The friend tapped: "mine" on their phone is their pet here.
        case 'pet':
          (m['who'] == 'mine' ? _theirs : _mine).react('pet');
        case 'bye':
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context)!.nearbyFriendLeft(widget.friend.name))),
          );
          unawaited(_finish());
      }
    });
  }

  @override
  void dispose() {
    _live?.cancel();
    final session = widget.session;
    if (session != null) unawaited(session.stop());
    _hitMine.dispose();
    _hitTheirs.dispose();
    super.dispose();
  }

  void _tap(bool mine) {
    (mine ? _mine : _theirs).react('pet');
    unawaited(widget.session?.send({'t': 'pet', 'who': mine ? 'mine' : 'theirs'}));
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
      final lead = Offset(0.5 + math.cos(a) * 0.32, 0.3 + math.sin(a) * 0.25);
      final follow = Offset(0.5 + math.cos(a - 0.7) * 0.32, 0.3 + math.sin(a - 0.7) * 0.25);
      targetMine = _mineLeads ? lead : follow;
      targetTheirs = _mineLeads ? follow : lead;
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
    // Cat and dog: in the play phase the cat bats the dog, the dog leaps
    // back, and they make up.
    if (_catAndDog && (beat == 6 || beat == 8 || beat == 10)) {
      final cat = _myKind == PetKind.cat ? _mine : _theirs;
      final dog = _myKind == PetKind.cat ? _theirs : _mine;
      cat.perform(DogAction.swat);
      Future<void>.delayed(const Duration(milliseconds: 300), () {
        if (mounted) dog.perform(DogAction.startle);
      });
    }
    // A rabbit can't help a joyful leap.
    if (beat == 7) {
      if (_myKind == PetKind.bunny) _mine.binky();
      if (_theirKind == PetKind.bunny) _theirs.binky();
    }
  }

  Future<void> _finish() async {
    if (_done) return;
    _done = true;
    final l10n = AppLocalizations.of(context)!;
    final friend = await ref.read(friendsProvider).visit(widget.friend);
    if (!mounted) return;
    ref.read(petProvider.notifier).shareHabit('play', xp: friend.visits == 1 ? 15 : 5, change: (p) {
      p.happiness = math.min(1.0, p.happiness + 0.15);
      p.affection = math.min(1.0, p.affection + 0.05);
    });
    _mine.particles.hearts(_mine.skeleton.headCenter, count: 6);
    _theirs.particles.hearts(_theirs.skeleton.headCenter, count: 6);
    HapticFeedback.mediumImpact();
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(friend.visits == 1
          ? l10n.playNewFriend(widget.friend.name)
          : l10n.playWelcomeBack(widget.friend.name, friend.visits)),
    ));
    // A happy ending: maybe Play's review sheet (never in kids mode).
    if (!ref.read(kidsModeProvider).enabled) {
      Future<void>.delayed(const Duration(seconds: 4), () {
        if (mounted) unawaited(ReviewService.instance.afterHappyMoment());
      });
    }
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
      appBar: AppBar(title: Text(l10n.playSceneTitle(pet?.name ?? '', widget.friend.name))),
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
              onTapPet: () => _tap(false),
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
              onTapPet: () => _tap(true),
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
