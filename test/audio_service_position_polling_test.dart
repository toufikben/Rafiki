import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:audioplayers_platform_interface/audioplayers_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rafiq/services/audio_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GlobalAudioplayersPlatformInterface.instance =
      _FakeGlobalAudioplayersPlatform();

  testWidgets(
    'one-shot playback does not poll the platform channel every frame',
    (tester) async {
      final platform = _FakeAudioplayersPlatform();
      AudioplayersPlatformInterface.instance = platform;
      AudioCache.instance = _FakeAudioCache();

      AudioService.init();
      unawaited(AudioService.playDogSteps(running: true));
      await tester.pump();

      // Guard: if the cue never started, the assertions below would pass
      // vacuously.
      expect(_calls(platform, 'rafiq-steps', 'setSourceUrl'), hasLength(1));
      expect(_calls(platform, 'rafiq-steps', 'resume'), hasLength(1));

      platform.calls.clear();
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final positionPolls = platform.calls
          .where((call) => call.method == 'getCurrentPosition')
          .toList();

      await AudioService.stopAll();

      expect(
        positionPolls,
        isEmpty,
        reason: 'Nothing listens to onPositionChanged, so a live '
            'FramePositionUpdater only floods the platform channel: one '
            'getCurrentPosition call per frame per running playback chain.',
      );
    },
  );
}

Iterable<_FakeCall> _calls(
  _FakeAudioplayersPlatform platform,
  String playerId,
  String method,
) =>
    platform.calls
        .where((call) => call.id == playerId && call.method == method);

class _FakeCall {
  const _FakeCall({required this.id, required this.method});

  final String id;
  final String method;

  @override
  String toString() => '_FakeCall(id: $id, method: $method)';
}

class _FakeAudioplayersPlatform extends AudioplayersPlatformInterface {
  List<_FakeCall> calls = [];

  Map<String, StreamController<AudioEvent>> eventStreamControllers = {};

  @override
  Future<void> create(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'create'));
    eventStreamControllers[playerId] = StreamController<AudioEvent>.broadcast();
  }

  @override
  Future<void> dispose(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'dispose'));
    eventStreamControllers[playerId]?.close();
  }

  @override
  Future<void> pause(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'pause'));
  }

  @override
  Future<void> release(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'release'));
  }

  @override
  Future<void> resume(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'resume'));
  }

  @override
  Future<void> seek(String playerId, Duration position) async {
    calls.add(_FakeCall(id: playerId, method: 'seek'));
  }

  @override
  Future<void> setAudioContext(
    String playerId,
    AudioContext audioContext,
  ) async {
    calls.add(_FakeCall(id: playerId, method: 'setAudioContext'));
  }

  @override
  Future<void> setBalance(String playerId, double balance) async {
    calls.add(_FakeCall(id: playerId, method: 'setBalance'));
  }

  @override
  Future<void> setPlaybackRate(String playerId, double playbackRate) async {
    calls.add(_FakeCall(id: playerId, method: 'setPlaybackRate'));
  }

  @override
  Future<void> setPlayerMode(String playerId, PlayerMode playerMode) async {
    calls.add(_FakeCall(id: playerId, method: 'setPlayerMode'));
  }

  @override
  Future<void> setReleaseMode(String playerId, ReleaseMode releaseMode) async {
    calls.add(_FakeCall(id: playerId, method: 'setReleaseMode'));
  }

  @override
  Future<void> setSourceBytes(
    String playerId,
    Uint8List bytes, {
    String? mimeType,
  }) async {
    calls.add(_FakeCall(id: playerId, method: 'setSourceBytes'));
    eventStreamControllers[playerId]?.add(
      const AudioEvent(eventType: AudioEventType.prepared, isPrepared: true),
    );
  }

  @override
  Future<void> setSourceUrl(
    String playerId,
    String url, {
    bool? isLocal,
    String? mimeType,
  }) async {
    calls.add(_FakeCall(id: playerId, method: 'setSourceUrl'));
    eventStreamControllers[playerId]?.add(
      const AudioEvent(eventType: AudioEventType.prepared, isPrepared: true),
    );
  }

  @override
  Future<void> setVolume(String playerId, double volume) async {
    calls.add(_FakeCall(id: playerId, method: 'setVolume'));
  }

  @override
  Future<void> stop(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'stop'));
  }

  @override
  Future<void> emitError(String playerId, String code, String message) async {
    calls.add(_FakeCall(id: playerId, method: 'emitError'));
  }

  @override
  Future<void> emitLog(String playerId, String message) async {
    calls.add(_FakeCall(id: playerId, method: 'emitLog'));
  }

  @override
  Future<int?> getCurrentPosition(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'getCurrentPosition'));
    return 0;
  }

  @override
  Future<int?> getDuration(String playerId) async {
    calls.add(_FakeCall(id: playerId, method: 'getDuration'));
    return 0;
  }

  @override
  Stream<AudioEvent> getEventStream(String playerId) {
    calls.add(_FakeCall(id: playerId, method: 'getEventStream'));
    return eventStreamControllers[playerId]!.stream;
  }
}

class _FakeGlobalAudioplayersPlatform
    extends GlobalAudioplayersPlatformInterface {
  final StreamController<GlobalAudioEvent> _events =
      StreamController<GlobalAudioEvent>.broadcast();

  @override
  Future<void> init() async {}

  @override
  Future<void> setGlobalAudioContext(AudioContext ctx) async {}

  @override
  Future<void> emitGlobalLog(String message) async {}

  @override
  Future<void> emitGlobalError(String code, String message) async {}

  @override
  Stream<GlobalAudioEvent> getGlobalEventStream() => _events.stream;
}

class _FakeAudioCache extends AudioCache {
  @override
  Future<String> loadPath(String fileName) async => 'fake/$fileName';
}
