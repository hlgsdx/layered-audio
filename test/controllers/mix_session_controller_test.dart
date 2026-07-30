import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  // 聚合测试验证两个恢复计划的优先级、opt-out 和 sibling failure isolation。
  test('aggregate controls remain functional for one track', () async {
    final track = _track(0);
    final factory = FakeTrackPlayerFactory();
    final session = _session([track], factory);
    await session.loadTrack(track.id, _source(track));

    final playResult = await session.playAll();
    expect(playResult.hasFailure, isFalse);
    expect(session.state.playingCount, 1);
    expect(
      session.state.trackStates[track.id]!.snapshot.phase,
      TrackPlaybackPhase.playing,
    );

    final pauseResult = await session.pauseAll();
    expect(pauseResult.hasFailure, isFalse);
    expect(session.state.aggregateResumePlan?.trackIds, contains(track.id));
    expect(
      session.state.masterPlaybackState,
      MasterPlaybackState.pausedByMaster,
    );

    await session.playAll();
    expect(session.state.playingCount, 1);
    await session.stopAll();
    expect(
      session.state.trackStates[track.id]!.snapshot.phase,
      TrackPlaybackPhase.stopped,
    );
    expect(
      session.state.trackStates[track.id]!.snapshot.position,
      Duration.zero,
    );
    await session.dispose();
  });

  test('aggregate pause captures only tracks that were playing', () async {
    final tracks = [_track(0), _track(1), _track(2)];
    final factory = FakeTrackPlayerFactory();
    final session = _session(tracks, factory);
    for (final track in tracks) {
      await session.loadTrack(track.id, _source(track));
    }
    await session.playAll();
    await session.pauseTrack(tracks[1].id);

    final result = await session.pauseAll();

    expect(result.hasFailure, isFalse);
    expect(
      session.state.aggregateResumePlan?.trackIds,
      containsAll([tracks[0].id, tracks[2].id]),
    );
    expect(
      session.state.aggregateResumePlan?.trackIds,
      isNot(contains(tracks[1].id)),
    );
    expect(
      session.state.masterPlaybackState,
      MasterPlaybackState.pausedByMaster,
    );

    await session.playAll();
    expect(
      session.state.trackStates[tracks[0].id]!.snapshot.phase,
      TrackPlaybackPhase.playing,
    );
    expect(
      session.state.trackStates[tracks[1].id]!.snapshot.phase,
      TrackPlaybackPhase.paused,
    );
    expect(
      session.state.trackStates[tracks[2].id]!.snapshot.phase,
      TrackPlaybackPhase.playing,
    );
    await session.dispose();
  });

  test(
    'aggregate pause captures the three playing tracks in a 3+1 mix',
    () async {
      final tracks = [_track(0), _track(1), _track(2), _track(3)];
      final factory = FakeTrackPlayerFactory();
      final session = _session(tracks, factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      await session.playAll();
      await session.pauseTrack(tracks[3].id);

      final result = await session.pauseAll();

      expect(result.hasFailure, isFalse);
      expect(
        session.state.aggregateResumePlan?.trackIds,
        containsAll([tracks[0].id, tracks[1].id, tracks[2].id]),
      );
      expect(
        session.state.aggregateResumePlan?.trackIds,
        isNot(contains(tracks[3].id)),
      );
      expect(session.state.playingCount, 0);

      await session.playAll();
      for (final track in tracks.take(3)) {
        expect(
          session.state.trackStates[track.id]!.snapshot.phase,
          TrackPlaybackPhase.playing,
        );
      }
      expect(
        session.state.trackStates[tracks[3].id]!.snapshot.phase,
        TrackPlaybackPhase.paused,
      );
      await session.dispose();
    },
  );

  test('interruption plan has priority and never auto-resumes', () async {
    final tracks = [_track(0), _track(1)];
    final factory = FakeTrackPlayerFactory();
    final session = _session(tracks, factory);
    for (final track in tracks) {
      await session.loadTrack(track.id, _source(track));
    }
    await session.playAll();
    await session.beginInterruption(interruptionId: 'interrupt-1');
    final playCommandsBeforeEnd = factory.createdInstances
        .expand((player) => player.commands)
        .where((command) => command.kind == FakePlayerCommandKind.play)
        .length;

    await session.endInterruption();
    expect(
      session.state.masterPlaybackState,
      MasterPlaybackState.pausedByInterruption,
    );
    final playCommandsAfterEnd = factory.createdInstances
        .expand((player) => player.commands)
        .where((command) => command.kind == FakePlayerCommandKind.play)
        .length;
    expect(playCommandsAfterEnd, playCommandsBeforeEnd);

    await session.keepTrackPaused(tracks[1].id);
    await session.playAll();
    expect(
      session.state.trackStates[tracks[0].id]!.snapshot.phase,
      TrackPlaybackPhase.playing,
    );
    expect(
      session.state.trackStates[tracks[1].id]!.snapshot.phase,
      TrackPlaybackPhase.paused,
    );
    expect(session.state.interruptionResumePlan, isNull);
    await session.dispose();
  });

  test(
    'keeps aggregate and interruption plans distinct and consumes interruption first',
    () async {
      final tracks = [_track(0), _track(1), _track(2), _track(3)];
      final factory = FakeTrackPlayerFactory();
      final session = _session(tracks, factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      await session.playAll();
      await session.pauseAll();
      await session.playTrack(tracks[0].id);

      await session.beginInterruption(interruptionId: 'interrupt-priority');
      expect(
        session.state.aggregateResumePlan?.trackIds,
        containsAll([tracks[1].id, tracks[2].id, tracks[3].id]),
      );
      expect(
        session.state.interruptionResumePlan?.trackIds,
        contains(tracks[0].id),
      );

      final beforeEnd = _playCommandCount(factory);
      await session.endInterruption();
      expect(_playCommandCount(factory), beforeEnd);

      await session.playAll();
      expect(session.state.interruptionResumePlan, isNull);
      expect(
        session.state.aggregateResumePlan?.trackIds,
        containsAll([tracks[1].id, tracks[2].id, tracks[3].id]),
      );
      expect(
        session.state.trackStates[tracks[0].id]!.snapshot.phase,
        TrackPlaybackPhase.playing,
      );
      expect(
        session.state.trackStates[tracks[1].id]!.snapshot.phase,
        TrackPlaybackPhase.paused,
      );

      await session.playAll();
      expect(session.state.aggregateResumePlan, isNull);
      for (final track in tracks) {
        expect(
          session.state.trackStates[track.id]!.snapshot.phase,
          TrackPlaybackPhase.playing,
        );
      }
      await session.dispose();
    },
  );

  test(
    'add and remove tracks while aggregate-paused preserve the captured set',
    () async {
      final tracks = [_track(0), _track(1), _track(2)];
      final addedTrack = _track(3);
      final factory = FakeTrackPlayerFactory();
      final session = _session(tracks, factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      await session.playAll();
      await session.pauseAll();
      await session.addTrack(addedTrack);
      await session.loadTrack(addedTrack.id, _source(addedTrack));
      await session.removeTrack(tracks[1].id);

      expect(
        session.state.aggregateResumePlan?.trackIds,
        containsAll([tracks[0].id, tracks[2].id]),
      );
      expect(
        session.state.aggregateResumePlan?.trackIds,
        isNot(contains(tracks[1].id)),
      );

      await session.playAll();
      expect(
        session.state.trackStates[tracks[0].id]!.snapshot.phase,
        TrackPlaybackPhase.playing,
      );
      expect(
        session.state.trackStates[tracks[2].id]!.snapshot.phase,
        TrackPlaybackPhase.playing,
      );
      expect(
        session.state.trackStates[addedTrack.id]!.snapshot.phase,
        TrackPlaybackPhase.ready,
      );
      expect(
        factory.created[addedTrack.id]!.commands.where(
          (command) => command.kind == FakePlayerCommandKind.play,
        ),
        isEmpty,
      );
      expect(
        factory.createdInstances
            .firstWhere((player) => player.trackId == tracks[1].id)
            .commands
            .where((command) => command.kind == FakePlayerCommandKind.dispose),
        hasLength(1),
      );
      await session.dispose();
    },
  );

  test('one failed player does not stop healthy siblings', () async {
    final tracks = [_track(0), _track(1), _track(2)];
    final failedTrack = tracks[2].id;
    final factory = FakeTrackPlayerFactory(
      failurePlans: <ProjectTrackId, FakePlayerFailurePlan>{
        failedTrack: FakePlayerFailurePlan(
          failures: <FakePlayerCommandKind, ApplicationFailure>{
            FakePlayerCommandKind.play: AudioPlaybackFailed(),
          },
        ),
      },
    );
    final session = _session(tracks, factory);
    for (final track in tracks) {
      await session.loadTrack(track.id, _source(track));
    }

    final result = await session.playAll();

    expect(result.hasFailure, isTrue);
    expect(result.isPartialSuccess, isTrue);
    expect(
      session.state.trackStates[tracks[0].id]!.snapshot.phase,
      TrackPlaybackPhase.playing,
    );
    expect(
      session.state.trackStates[tracks[1].id]!.snapshot.phase,
      TrackPlaybackPhase.playing,
    );
    expect(
      session.state.trackStates[failedTrack]!.snapshot.failure,
      isA<AudioPlaybackFailed>(),
    );
    expect(session.state.masterPlaybackState, MasterPlaybackState.degraded);
    await session.dispose();
  });

  test(
    'master volume recomputes effective volume and coalesces player updates',
    () async {
      final tracks = [
        _track(0, volume: Volume(0.5)),
        _track(1, volume: Volume(0.8)),
        _track(2, volume: Volume(0.7), muted: true),
      ];
      final factory = FakeTrackPlayerFactory();
      final persistedVolumes = <Volume>[];
      final session = _session(
        tracks,
        factory,
        masterVolumeUpdateWindow: const Duration(milliseconds: 5),
        onMasterVolumeChanged: (volume) async {
          persistedVolumes.add(volume);
        },
      );
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      final commandCountsBefore = <ProjectTrackId, int>{
        for (final track in tracks)
          track.id: _setVolumeCommandCount(factory.created[track.id]!),
      };

      final results = await Future.wait<SessionCommandResult>([
        session.setMasterVolume(Volume(0.1)),
        session.setMasterVolume(Volume(0.2)),
        session.setMasterVolume(Volume(0.25)),
      ]);

      expect(results.every((result) => !result.hasFailure), isTrue);
      expect(session.state.masterVolume, Volume(0.25));
      expect(persistedVolumes, [Volume(0.25)]);
      expect(
        _setVolumeCommandCount(factory.created[tracks[0].id]!),
        commandCountsBefore[tracks[0].id]! + 1,
      );
      expect(
        _setVolumeCommandCount(factory.created[tracks[1].id]!),
        commandCountsBefore[tracks[1].id]! + 1,
      );
      expect(
        _setVolumeCommandCount(factory.created[tracks[2].id]!),
        commandCountsBefore[tracks[2].id]! + 1,
      );
      expect(
        session.state.trackStates[tracks[0].id]!.snapshot.effectiveVolume,
        0.125,
      );
      expect(
        session.state.trackStates[tracks[1].id]!.snapshot.effectiveVolume,
        0.2,
      );
      expect(
        session.state.trackStates[tracks[2].id]!.snapshot.effectiveVolume,
        0.0,
      );
      await session.dispose();
    },
  );

  test(
    'flushes a pending master-volume batch before lifecycle disposal',
    () async {
      final track = _track(0);
      final factory = FakeTrackPlayerFactory();
      final persistedVolumes = <Volume>[];
      final session = _session(
        [track],
        factory,
        masterVolumeUpdateWindow: const Duration(milliseconds: 20),
        onMasterVolumeChanged: (volume) async {
          persistedVolumes.add(volume);
        },
      );
      await session.loadTrack(track.id, _source(track));

      final pending = session.setMasterVolume(Volume(0.4));
      final flushed = await session.flushPendingMasterVolume();

      expect(flushed, isNotNull);
      expect(persistedVolumes, [Volume(0.4)]);
      expect((await pending).hasFailure, isFalse);
      await session.dispose();
    },
  );

  test(
    'master-volume failure is partial and leaves healthy siblings updated',
    () async {
      final tracks = [_track(0), _track(1), _track(2)];
      final failedTrack = tracks[2].id;
      final failures = <FakePlayerCommandKind, ApplicationFailure>{};
      final factory = FakeTrackPlayerFactory(
        failurePlans: <ProjectTrackId, FakePlayerFailurePlan>{
          failedTrack: FakePlayerFailurePlan(failures: failures),
        },
      );
      final session = _session(tracks, factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      failures[FakePlayerCommandKind.setVolume] = AudioPlaybackFailed();

      final result = await session.setMasterVolume(Volume(0.25));

      expect(result.hasFailure, isTrue);
      expect(result.isPartialSuccess, isTrue);
      expect(
        session.state.trackStates[tracks[0].id]!.snapshot.effectiveVolume,
        0.25,
      );
      expect(
        session.state.trackStates[tracks[1].id]!.snapshot.effectiveVolume,
        0.25,
      );
      expect(
        session.state.trackStates[failedTrack]!.snapshot.failure,
        isA<AudioPlaybackFailed>(),
      );
      expect(
        session.state.trackStates[tracks[0].id]!.snapshot.phase,
        isNot(TrackPlaybackPhase.failed),
      );
      await session.dispose();
    },
  );

  test(
    'serializes a slow aggregate completion so a later stop stays authoritative',
    () async {
      final track = _track(0);
      final factory = FakeTrackPlayerFactory(
        commandDelays: <ProjectTrackId, Map<FakePlayerCommandKind, Duration>>{
          track.id: <FakePlayerCommandKind, Duration>{
            FakePlayerCommandKind.pause: const Duration(milliseconds: 20),
          },
        },
      );
      final session = _session([track], factory);
      await session.loadTrack(track.id, _source(track));
      await session.playAll();

      final pauseFuture = session.pauseAll();
      final stopFuture = session.stopAll();
      final pauseResult = await pauseFuture;
      final stopResult = await stopFuture;

      expect(pauseResult.hasFailure, isFalse);
      expect(stopResult.hasFailure, isFalse);
      expect(session.state.aggregateResumePlan, isNull);
      expect(session.state.interruptionResumePlan, isNull);
      expect(session.state.transportMode, AggregateTransportMode.stopped);
      expect(
        session.state.trackStates[track.id]!.snapshot.phase,
        TrackPlaybackPhase.stopped,
      );
      final commands = factory.createdInstances.single.commands;
      expect(
        commands.indexWhere(
          (command) => command.kind == FakePlayerCommandKind.pause,
        ),
        lessThan(
          commands.indexWhere(
            (command) => command.kind == FakePlayerCommandKind.stop,
          ),
        ),
      );
      await session.dispose();
    },
  );

  test('aggregate stop clears both resume plans', () async {
    final tracks = [_track(0), _track(1)];
    final factory = FakeTrackPlayerFactory();
    final session = _session(tracks, factory);
    for (final track in tracks) {
      await session.loadTrack(track.id, _source(track));
    }
    await session.playAll();
    await session.pauseAll();
    await session.playTrack(tracks[0].id);
    await session.beginInterruption(interruptionId: 'interrupt-stop');
    expect(session.state.aggregateResumePlan, isNotNull);
    expect(session.state.interruptionResumePlan, isNotNull);

    final result = await session.stopAll();

    expect(result.hasFailure, isFalse);
    expect(session.state.aggregateResumePlan, isNull);
    expect(session.state.interruptionResumePlan, isNull);
    expect(session.state.masterPlaybackState, MasterPlaybackState.stopped);
    await session.dispose();
  });

  test(
    'duration-only updates preserve aggregate accounting and resume plans',
    () async {
      final tracks = [_track(0), _track(1)];
      final factory = FakeTrackPlayerFactory();
      final session = _session(tracks, factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      await session.playAll();
      await session.pauseAll();

      final before = session.state;
      final beforeTrack = before.trackStates[tracks[0].id]!;
      final commandCount = factory.createdInstances
          .expand((player) => player.commands)
          .length;
      var aggregateEmissions = 0;
      final subscription = session.states.listen((_) => aggregateEmissions++);

      final player = factory.created[tracks[0].id]!;
      player.emit(
        player.snapshot.copyWith(duration: const Duration(seconds: 45)),
      );

      final after = session.state;
      final afterTrack = after.trackStates[tracks[0].id]!;
      expect(afterTrack.snapshot.duration, const Duration(seconds: 45));
      expect(afterTrack.snapshot.phase, beforeTrack.snapshot.phase);
      expect(
        afterTrack.snapshot.playRequested,
        beforeTrack.snapshot.playRequested,
      );
      expect(afterTrack.snapshot.position, beforeTrack.snapshot.position);
      expect(afterTrack.intent, beforeTrack.intent);
      expect(after.playingCount, before.playingCount);
      expect(after.masterPlaybackState, before.masterPlaybackState);
      expect(after.transportMode, before.transportMode);
      expect(
        after.aggregateResumePlan?.trackIds,
        unorderedEquals(before.aggregateResumePlan!.trackIds),
      );
      expect(after.interruptionResumePlan, before.interruptionResumePlan);
      expect(aggregateEmissions, 0);
      expect(
        factory.createdInstances.expand((player) => player.commands).length,
        commandCount,
      );

      await subscription.cancel();
      await session.dispose();
    },
  );
}

MixSessionController _session(
  List<ProjectTrack> tracks,
  FakeTrackPlayerFactory factory, {
  Duration masterVolumeUpdateWindow = const Duration(milliseconds: 75),
  Future<void> Function(Volume volume)? onMasterVolumeChanged,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return MixSessionController(
    project: MixProject(
      id: ProjectId.parse('project-a'),
      title: 'Project A',
      trackIds: tracks.map((track) => track.id),
      createdAt: now,
      updatedAt: now,
      lastOpenedAt: now,
    ),
    tracks: tracks,
    playerFactory: factory,
    masterVolumeUpdateWindow: masterVolumeUpdateWindow,
    onMasterVolumeChanged: onMasterVolumeChanged,
  );
}

ProjectTrack _track(
  int index, {
  Volume volume = Volume.full,
  bool muted = false,
}) {
  final now = DateTime.utc(2026, 1, 1);
  return ProjectTrack(
    id: ProjectTrackId.parse('track-$index'),
    projectId: ProjectId.parse('project-a'),
    mediaAssetId: MediaAssetId.parse('asset-$index'),
    title: 'Track $index',
    order: index,
    volume: volume,
    muted: muted,
    createdAt: now,
    updatedAt: now,
  );
}

int _playCommandCount(FakeTrackPlayerFactory factory) {
  return factory.createdInstances
      .expand((player) => player.commands)
      .where((command) => command.kind == FakePlayerCommandKind.play)
      .length;
}

int _setVolumeCommandCount(FakeTrackPlayer player) {
  return player.commands
      .where((command) => command.kind == FakePlayerCommandKind.setVolume)
      .length;
}

PlayableSource _source(ProjectTrack track) {
  return LocalPlayableSource(
    assetId: track.mediaAssetId,
    locator: '/managed/${track.mediaAssetId.value}.mp3',
  );
}
