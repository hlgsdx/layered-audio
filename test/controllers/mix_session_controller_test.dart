import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  // 聚合测试验证两个恢复计划的优先级、opt-out 和 sibling failure isolation。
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
}

MixSessionController _session(
  List<ProjectTrack> tracks,
  FakeTrackPlayerFactory factory,
) {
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
  );
}

ProjectTrack _track(int index) {
  final now = DateTime.utc(2026, 1, 1);
  return ProjectTrack(
    id: ProjectTrackId.parse('track-$index'),
    projectId: ProjectId.parse('project-a'),
    mediaAssetId: MediaAssetId.parse('asset-$index'),
    title: 'Track $index',
    order: index,
    createdAt: now,
    updatedAt: now,
  );
}

PlayableSource _source(ProjectTrack track) {
  return LocalPlayableSource(
    assetId: track.mediaAssetId,
    locator: '/managed/${track.mediaAssetId.value}.mp3',
  );
}
