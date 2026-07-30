import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/just_audio_track_player.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('JustAudioTrackPlayer duration lifecycle', () {
    test('accepts a positive duration returned by the initial load', () async {
      final backend = _ControllableAudioPlayer();
      final player = _player(backend);
      final snapshots = <TrackPlaybackSnapshot>[];
      final subscription = player.snapshots.listen(snapshots.add);

      final load = player.load(_source('first'));
      backend.completeLoad(0, const Duration(seconds: 42));
      await load;

      expect(snapshots.last.phase, TrackPlaybackPhase.ready);
      expect(snapshots.last.duration, const Duration(seconds: 42));
      expect(snapshots.last.playRequested, isFalse);

      await subscription.cancel();
      await player.dispose();
      await backend.closeTestStreams();
    });

    test(
      'keeps an asynchronous duration when the load result is null',
      () async {
        final backend = _ControllableAudioPlayer();
        final player = _player(backend);
        final snapshots = <TrackPlaybackSnapshot>[];
        final subscription = player.snapshots.listen(snapshots.add);

        final load = player.load(_source('async'));
        backend.emitDuration(const Duration(seconds: 37));
        backend.completeLoad(0, null);
        await load;

        expect(
          snapshots
              .where(
                (snapshot) =>
                    snapshot.phase == TrackPlaybackPhase.loading &&
                    snapshot.duration == const Duration(seconds: 37),
              )
              .length,
          1,
        );
        expect(snapshots.last.phase, TrackPlaybackPhase.ready);
        expect(snapshots.last.duration, const Duration(seconds: 37));

        await subscription.cancel();
        await player.dispose();
        await backend.closeTestStreams();
      },
    );

    test('accepts a duration that arrives after loading completes', () async {
      final backend = _ControllableAudioPlayer();
      final player = _player(backend);
      final snapshots = <TrackPlaybackSnapshot>[];
      final subscription = player.snapshots.listen(snapshots.add);

      final load = player.load(_source('later'));
      backend.completeLoad(0, null);
      await load;
      expect(snapshots.last.duration, isNull);

      backend.emitDuration(const Duration(seconds: 19));

      expect(snapshots.last.phase, TrackPlaybackPhase.ready);
      expect(snapshots.last.duration, const Duration(seconds: 19));

      await subscription.cancel();
      await player.dispose();
      await backend.closeTestStreams();
    });

    test(
      'ignores repeated, null, zero, and negative updates after known',
      () async {
        final backend = _ControllableAudioPlayer();
        final player = _player(backend);
        final snapshots = <TrackPlaybackSnapshot>[];
        final subscription = player.snapshots.listen(snapshots.add);

        final load = player.load(_source('known'));
        backend.completeLoad(0, const Duration(seconds: 25));
        await load;
        final snapshotCount = snapshots.length;

        backend.emitDuration(const Duration(seconds: 25));
        backend.emitDuration(null);
        backend.emitDuration(Duration.zero);
        backend.emitDuration(const Duration(milliseconds: -1));

        expect(snapshots, hasLength(snapshotCount));
        expect(snapshots.last.duration, const Duration(seconds: 25));

        await subscription.cancel();
        await player.dispose();
        await backend.closeTestStreams();
      },
    );

    test('resets duration when a new source load begins', () async {
      final backend = _ControllableAudioPlayer();
      final player = _player(backend);
      final snapshots = <TrackPlaybackSnapshot>[];
      final subscription = player.snapshots.listen(snapshots.add);

      final firstLoad = player.load(_source('first'));
      backend.completeLoad(0, const Duration(seconds: 20));
      await firstLoad;

      final secondLoad = player.load(
        _source('second'),
        initialPosition: const Duration(seconds: 8),
      );

      expect(snapshots.last.phase, TrackPlaybackPhase.loading);
      expect(snapshots.last.duration, isNull);
      expect(snapshots.last.position, const Duration(seconds: 8));

      backend.completeLoad(1, null);
      await secondLoad;
      expect(snapshots.last.phase, TrackPlaybackPhase.ready);
      expect(snapshots.last.duration, isNull);

      await subscription.cancel();
      await player.dispose();
      await backend.closeTestStreams();
    });

    test('ignores a load result after that load has been replaced', () async {
      final backend = _ControllableAudioPlayer();
      final player = _player(backend);
      final snapshots = <TrackPlaybackSnapshot>[];
      final subscription = player.snapshots.listen(snapshots.add);

      final staleLoad = player.load(_source('stale'));
      final activeLoad = player.load(_source('active'));
      backend.completeLoad(1, const Duration(seconds: 12));
      await activeLoad;
      backend.completeLoad(0, const Duration(seconds: 99));
      await staleLoad;

      expect(snapshots.last.phase, TrackPlaybackPhase.ready);
      expect(snapshots.last.duration, const Duration(seconds: 12));
      expect(
        snapshots.where(
          (snapshot) => snapshot.duration == const Duration(seconds: 99),
        ),
        isEmpty,
      );

      await subscription.cancel();
      await player.dispose();
      await backend.closeTestStreams();
    });

    test(
      'ignores pending load results and duration events after dispose',
      () async {
        final backend = _ControllableAudioPlayer();
        final player = _player(backend);
        final snapshots = <TrackPlaybackSnapshot>[];
        final subscription = player.snapshots.listen(snapshots.add);

        final pendingLoad = player.load(_source('pending'));
        await player.dispose();
        final snapshotCountAfterDispose = snapshots.length;

        backend.completeLoad(0, const Duration(seconds: 31));
        await pendingLoad;
        backend.emitDuration(const Duration(seconds: 44));

        expect(snapshots, hasLength(snapshotCountAfterDispose));
        expect(snapshots.last.phase, TrackPlaybackPhase.disposed);
        expect(snapshots.last.duration, isNull);
        expect(backend.disposeCalls, 1);

        await subscription.cancel();
        await backend.closeTestStreams();
      },
    );

    test(
      'duration-only snapshots preserve phase, intent, position, buffer, and volume',
      () async {
        final backend = _ControllableAudioPlayer();
        final player = _player(backend);
        final snapshots = <TrackPlaybackSnapshot>[];
        final subscription = player.snapshots.listen(snapshots.add);

        final load = player.load(_source('playing'));
        backend.completeLoad(0, null);
        await load;
        await player.setVolume(0.4);
        backend.emitPlayerState(PlayerState(true, ProcessingState.ready));
        backend.emitPosition(const Duration(seconds: 6));
        backend.emitBufferedPosition(const Duration(seconds: 8));
        final beforeDuration = snapshots.last;

        backend.emitDuration(const Duration(seconds: 30));

        final afterDuration = snapshots.last;
        expect(afterDuration.duration, const Duration(seconds: 30));
        expect(afterDuration.phase, beforeDuration.phase);
        expect(afterDuration.playRequested, beforeDuration.playRequested);
        expect(afterDuration.position, beforeDuration.position);
        expect(afterDuration.bufferedPosition, beforeDuration.bufferedPosition);
        expect(afterDuration.effectiveVolume, beforeDuration.effectiveVolume);
        await expectLater(
          player.seek(const Duration(seconds: 31)),
          throwsArgumentError,
        );
        expect(backend.seekCalls, isEmpty);

        await subscription.cancel();
        await player.dispose();
        await backend.closeTestStreams();
      },
    );

    test('keeps durations isolated between independent players', () async {
      final firstBackend = _ControllableAudioPlayer();
      final secondBackend = _ControllableAudioPlayer();
      final firstPlayer = _player(firstBackend, trackId: 'track-first');
      final secondPlayer = _player(secondBackend, trackId: 'track-second');
      final firstSnapshots = <TrackPlaybackSnapshot>[];
      final secondSnapshots = <TrackPlaybackSnapshot>[];
      final firstSubscription = firstPlayer.snapshots.listen(
        firstSnapshots.add,
      );
      final secondSubscription = secondPlayer.snapshots.listen(
        secondSnapshots.add,
      );

      final firstLoad = firstPlayer.load(_source('first'));
      final secondLoad = secondPlayer.load(_source('second'));
      firstBackend.completeLoad(0, null);
      secondBackend.completeLoad(0, const Duration(seconds: 50));
      await Future.wait<void>([firstLoad, secondLoad]);

      firstBackend.emitDuration(const Duration(seconds: 10));

      expect(firstSnapshots.last.duration, const Duration(seconds: 10));
      expect(secondSnapshots.last.duration, const Duration(seconds: 50));

      await firstSubscription.cancel();
      await secondSubscription.cancel();
      await firstPlayer.dispose();
      await secondPlayer.dispose();
      await firstBackend.closeTestStreams();
      await secondBackend.closeTestStreams();
    });
  });
}

JustAudioTrackPlayer _player(
  AudioPlayer backend, {
  String trackId = 'track-a',
}) {
  return JustAudioTrackPlayer(
    trackId: ProjectTrackId.parse(trackId),
    player: backend,
  );
}

PlayableSource _source(String name) {
  return PlayableSource(locator: 'C:\\managed\\$name.mp3');
}

final class _ControllableAudioPlayer extends AudioPlayer {
  _ControllableAudioPlayer()
    : super(handleInterruptions: false, handleAudioSessionActivation: false);

  final StreamController<PlayerState> _playerStates =
      StreamController<PlayerState>.broadcast(sync: true);
  final StreamController<Duration> _positions =
      StreamController<Duration>.broadcast(sync: true);
  final StreamController<Duration?> _durations =
      StreamController<Duration?>.broadcast(sync: true);
  final StreamController<Duration> _bufferedPositions =
      StreamController<Duration>.broadcast(sync: true);
  final List<Completer<Duration?>> _loads = <Completer<Duration?>>[];
  final List<Duration?> seekCalls = <Duration?>[];
  int disposeCalls = 0;

  @override
  Stream<PlayerState> get playerStateStream => _playerStates.stream;

  @override
  Stream<Duration> get positionStream => _positions.stream;

  @override
  Stream<Duration?> get durationStream => _durations.stream;

  @override
  Stream<Duration> get bufferedPositionStream => _bufferedPositions.stream;

  @override
  Future<Duration?> setFilePath(
    String filePath, {
    Duration? initialPosition,
    bool preload = true,
    dynamic tag,
  }) {
    final completer = Completer<Duration?>();
    _loads.add(completer);
    return completer.future;
  }

  void completeLoad(int index, Duration? duration) {
    _loads[index].complete(duration);
  }

  void emitPlayerState(PlayerState state) {
    _playerStates.add(state);
  }

  void emitPosition(Duration position) {
    _positions.add(position);
  }

  void emitDuration(Duration? duration) {
    _durations.add(duration);
  }

  void emitBufferedPosition(Duration position) {
    _bufferedPositions.add(position);
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> stop() async {}

  @override
  Future<void> seek(Duration? position, {int? index}) async {
    seekCalls.add(position);
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {
    disposeCalls++;
    await super.dispose();
  }

  Future<void> closeTestStreams() async {
    await _playerStates.close();
    await _positions.close();
    await _durations.close();
    await _bufferedPositions.close();
  }
}
