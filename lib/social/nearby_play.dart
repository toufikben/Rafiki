import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'friend_card.dart';

/// A pet found on a phone nearby.
class NearbyPet {
  const NearbyPet(this.id, this.name, this.kind);
  final String id;
  final String name;

  /// dog, cat or bunny, as advertised.
  final String kind;

  /// Endpoint names are "name|kind".
  static NearbyPet fromEndpoint(String id, String endpointName) {
    final parts = endpointName.split('|');
    return NearbyPet(id, parts.first, parts.length > 1 ? parts[1] : 'dog');
  }
}

enum NearbyState { idle, searching, connecting, connected }

/// One play-date between two phones close together (Nearby Connections:
/// Bluetooth/Wi-Fi directly, no internet). See NearbyPlay.kt.
///
/// Protocol (small JSON texts):
///  - `{"t":"hello","card":<code>}` both ways once connected;
///  - `{"t":"start","in":1200}` from the phone that asked to connect, once it
///    has the other's card: both scenes start together;
///  - `{"t":"pet","who":"mine"|"theirs"}` a tap, from the sender's view;
///  - `{"t":"bye"}` leaving.
class NearbySession extends ChangeNotifier {
  NearbySession();

  static const MethodChannel _channel = MethodChannel('rafiq/nearby');
  static const MethodChannel _permissions = MethodChannel('rafiq/permissions');

  NearbyState state = NearbyState.idle;
  final Map<String, NearbyPet> found = <String, NearbyPet>{};

  /// A phone asking to play, waiting for the owner's answer.
  NearbyPet? incoming;

  /// The friend once connected and their card received.
  FriendCard? friend;
  String? _peer;

  /// True on the phone that asked to connect: it sends the start signal.
  bool leader = false;
  String? lastError;

  FriendCard? _mine;
  bool _disposed = false;
  final StreamController<Map<String, Object?>> _messages = StreamController.broadcast();
  final Completer<void> _ready = Completer<void>();

  /// Scene messages (taps, bye) from the friend.
  Stream<Map<String, Object?>> get messages => _messages.stream;

  /// Completes when both scenes should start.
  Future<void> get startSignal => _ready.future;

  Future<bool> start(FriendCard mine) async {
    _mine = mine;
    _channel.setMethodCallHandler(_handle);
    bool allowed;
    try {
      allowed = await _permissions.invokeMethod<bool>('nearby') ?? false;
    } catch (_) {
      allowed = false;
    }
    if (!allowed) {
      lastError = 'permission';
      notifyListeners();
      return false;
    }
    await _channel.invokeMethod<void>('start', {'name': '${mine.name}|${mine.species}'});
    state = NearbyState.searching;
    notifyListeners();
    return true;
  }

  Future<void> connect(NearbyPet pet) async {
    leader = true;
    state = NearbyState.connecting;
    notifyListeners();
    await _channel.invokeMethod<void>('connect', {'id': pet.id});
  }

  Future<void> answer(bool yes) async {
    final pet = incoming;
    incoming = null;
    if (pet == null) return;
    leader = false;
    if (yes) {
      state = NearbyState.connecting;
      await _channel.invokeMethod<void>('accept', {'id': pet.id});
    } else {
      await _channel.invokeMethod<void>('reject', {'id': pet.id});
    }
    notifyListeners();
  }

  Future<void> send(Map<String, Object?> message) async {
    final peer = _peer;
    if (peer == null) return;
    try {
      await _channel.invokeMethod<void>('send', {'id': peer, 'text': jsonEncode(message)});
    } catch (error) {
      debugPrint('Nearby send failed: $error');
    }
  }

  Future<void> stop() async {
    if (_peer != null) await send({'t': 'bye'});
    try {
      await _channel.invokeMethod<void>('stop');
    } catch (_) {}
    _channel.setMethodCallHandler(null);
    state = NearbyState.idle;
    found.clear();
    _peer = null;
  }

  Future<void> _handle(MethodCall call) async {
    final args = call.arguments;
    final map = args is Map ? args : const {};
    switch (call.method) {
      case 'found':
        final pet = NearbyPet.fromEndpoint('${map['id']}', '${map['name']}');
        found[pet.id] = pet;
      case 'lost':
        found.remove('${map['id']}');
      case 'request':
        incoming = NearbyPet.fromEndpoint('${map['id']}', '${map['name']}');
      case 'connected':
        _peer = '${map['id']}';
        state = NearbyState.connected;
        final mine = _mine;
        if (mine != null) await send({'t': 'hello', 'card': mine.code});
      case 'disconnected':
        if (!_messages.isClosed) _messages.add({'t': 'bye'});
        _peer = null;
        state = NearbyState.idle;
      case 'failed':
        lastError = '$args';
        if (state == NearbyState.connecting) state = NearbyState.searching;
      case 'message':
        _onMessage('${map['text']}');
    }
    if (!_disposed) notifyListeners();
  }

  void _onMessage(String text) {
    Map<String, Object?> message;
    try {
      final decoded = jsonDecode(text);
      if (decoded is! Map) return;
      message = decoded.cast<String, Object?>();
    } catch (_) {
      return;
    }
    switch (message['t']) {
      case 'hello':
        friend = FriendCard.parse('${message['card']}');
        if (friend != null && leader) {
          const delay = 1200;
          unawaited(send({'t': 'start', 'in': delay}));
          Future<void>.delayed(const Duration(milliseconds: delay), () {
            if (!_ready.isCompleted) _ready.complete();
          });
        }
      case 'start':
        if (!_ready.isCompleted) _ready.complete();
      default:
        if (!_messages.isClosed) _messages.add(message);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(stop());
    _messages.close();
    super.dispose();
  }
}
