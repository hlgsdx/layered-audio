import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/background_media/application/background_media_coordinator.dart';
import 'package:layered_audio/features/background_media/domain/system_media_models.dart';
import 'package:layered_audio/features/background_media/infrastructure/fakes/fake_system_media_session.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  test('activates one project item only after successful playback', () async {
    final tracks = _tracks('project-one', 1);
    final session = _session('project-one', tracks, FakeTrackPlayerFactory());
    await _loadAll(session, tracks);
    final media = await _media();
    final coordinator = BackgroundMediaCoordinator(mediaSession: media);

    await coordinator.bindProject(
      project: _project('project-one', tracks),
      session: session,
    );
    expect(
      media.publications.last.playbackState.status,
      isA<SystemMediaPlaybackStatus>(),
    );
    expect(media.publications.last.playbackState.controls, isEmpty);

    await session.playAll();
    await coordinator.flush();

    final publication = media.publications.last;
    expect(publication.metadata.mediaId, 'project:project-one');
    expect(publication.metadata.title, 'Project project-one');
    expect(publication.metadata.album, '叠声 / Layered Audio');
    expect(publication.metadata.subtitle, '1 条音轨');
    expect(publication.playbackState.status, SystemMediaPlaybackStatus.playing);
    expect(publication.playbackState.controls, {SystemMediaControl.pause});

    await coordinator.shutdown();
    await session.dispose();
  });

  test(
    'projects one, four, and eight tracks without a queue or timeline',
    () async {
      for (final count in <int>[1, 4, 8]) {
        final projectId = 'project-$count';
        final tracks = _tracks(projectId, count);
        final session = _session(projectId, tracks, FakeTrackPlayerFactory());
        await _loadAll(session, tracks);
        final media = await _media();
        final coordinator = BackgroundMediaCoordinator(mediaSession: media);

        await coordinator.bindProject(
          project: _project(projectId, tracks),
          session: session,
        );
        await session.playAll();
        await coordinator.flush();

        final publication = media.publications.last;
        expect(publication.metadata.mediaId, 'project:$projectId');
        expect(publication.metadata.audibleTrackCount, count);
        expect(publication.playbackState.controls, {SystemMediaControl.pause});

        await coordinator.shutdown();
        await session.dispose();
      }
    },
  );

  test('remote pause and play preserve an individually paused track', () async {
    final tracks = _tracks('project-mixed', 4);
    final session = _session('project-mixed', tracks, FakeTrackPlayerFactory());
    await _loadAll(session, tracks);
    final media = await _media();
    final coordinator = BackgroundMediaCoordinator(mediaSession: media);
    await coordinator.bindProject(
      project: _project('project-mixed', tracks),
      session: session,
    );
    await session.playAll();
    await session.pauseTrack(tracks[2].id);
    await coordinator.flush();

    final generation = coordinator.activeGeneration!;
    final pauseResult = await coordinator.remotePause(generation: generation);
    expect(pauseResult.status, BackgroundMediaCommandStatus.applied);
    expect(
      session.state.aggregateResumePlan!.trackIds,
      containsAll([tracks[0].id, tracks[1].id, tracks[3].id]),
    );
    expect(
      session.state.aggregateResumePlan!.trackIds,
      isNot(contains(tracks[2].id)),
    );
    expect(media.publications.last.playbackState.controls, {
      SystemMediaControl.play,
    });

    final playResult = await coordinator.remotePlay(generation: generation);
    expect(playResult.status, BackgroundMediaCommandStatus.applied);
    expect(session.state.aggregateResumePlan, isNull);
    expect(session.state.playingCount, 3);
    expect(
      session.state.trackStates[tracks[2].id]!.snapshot.phase,
      TrackPlaybackPhase.paused,
    );

    await coordinator.shutdown();
    await session.dispose();
  });

  test(
    'remote play consumes interruption plan before aggregate plan',
    () async {
      final tracks = _tracks('project-interruption', 4);
      final session = _session(
        'project-interruption',
        tracks,
        FakeTrackPlayerFactory(),
      );
      await _loadAll(session, tracks);
      final media = await _media();
      final coordinator = BackgroundMediaCoordinator(mediaSession: media);
      await coordinator.bindProject(
        project: _project('project-interruption', tracks),
        session: session,
      );
      await session.playAll();
      await session.pauseAll();
      await session.playTrack(tracks[0].id);
      await session.beginInterruption(interruptionId: 'call-1');
      await session.endInterruption();
      await session.keepTrackPaused(tracks[0].id);
      await coordinator.flush();

      final generation = coordinator.activeGeneration!;
      final firstPlay = await coordinator.remotePlay(generation: generation);
      expect(firstPlay.accepted, isTrue);
      expect(session.state.interruptionResumePlan, isNull);
      expect(
        session.state.trackStates[tracks[0].id]!.snapshot.phase,
        TrackPlaybackPhase.paused,
      );
      expect(
        session.state.aggregateResumePlan!.trackIds,
        containsAll(tracks.skip(1).map((track) => track.id)),
      );

      final secondPlay = await coordinator.remotePlay(generation: generation);
      expect(secondPlay.accepted, isTrue);
      expect(session.state.aggregateResumePlan, isNull);
      expect(session.state.playingCount, 3);

      await coordinator.shutdown();
      await session.dispose();
    },
  );

  test('partial aggregate failure remains playing and is degraded', () async {
    final tracks = _tracks('project-failure', 3);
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
    final session = _session('project-failure', tracks, factory);
    await _loadAll(session, tracks);
    final media = await _media();
    final coordinator = BackgroundMediaCoordinator(mediaSession: media);
    await coordinator.bindProject(
      project: _project('project-failure', tracks),
      session: session,
    );
    final result = await session.playAll();
    await coordinator.flush();

    expect(result.isPartialSuccess, isTrue);
    final projection = media.publications.last;
    expect(projection.playbackState.status, SystemMediaPlaybackStatus.playing);
    expect(projection.playbackState.degraded, isTrue);
    expect(projection.playbackState.controls, {SystemMediaControl.pause});
    expect(session.state.playingCount, 2);

    await coordinator.shutdown();
    await session.dispose();
  });

  test('remote play with no typed plan uses all playable tracks', () async {
    final tracks = _tracks('project-no-plan', 2);
    final factory = FakeTrackPlayerFactory();
    final session = _session('project-no-plan', tracks, factory);
    await _loadAll(session, tracks);
    final media = await _media();
    final coordinator = BackgroundMediaCoordinator(mediaSession: media);
    await coordinator.bindProject(
      project: _project('project-no-plan', tracks),
      session: session,
    );
    await session.playAll();
    await session.pauseTrack(tracks[0].id);
    await session.pauseTrack(tracks[1].id);
    await coordinator.flush();

    final result = await coordinator.remotePlay(
      generation: coordinator.activeGeneration!,
    );

    expect(result.accepted, isTrue);
    expect(session.state.playingCount, 2);
    expect(session.state.aggregateResumePlan, isNull);
    expect(session.state.interruptionResumePlan, isNull);

    await coordinator.shutdown();
    await session.dispose();
  });

  test('completed tracks use the controller replay rule', () async {
    final tracks = _tracks('project-completed', 1);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        tracks.single.id: const Duration(seconds: 10),
      },
    );
    final session = _session('project-completed', tracks, factory);
    await _loadAll(session, tracks);
    factory.createdInstances.single.emit(
      TrackPlaybackSnapshot(
        trackId: tracks.single.id,
        phase: TrackPlaybackPhase.completed,
        position: const Duration(seconds: 10),
        duration: const Duration(seconds: 10),
      ),
    );
    final media = await _media();
    final coordinator = BackgroundMediaCoordinator(mediaSession: media);
    await coordinator.bindProject(
      project: _project('project-completed', tracks),
      session: session,
    );

    await session.playAll();
    await coordinator.flush();

    expect(
      factory.createdInstances.single.commands.map((command) => command.kind),
      containsAllInOrder([
        FakePlayerCommandKind.seek,
        FakePlayerCommandKind.play,
      ]),
    );
    expect(
      media.publications.last.playbackState.status,
      SystemMediaPlaybackStatus.playing,
    );

    await coordinator.shutdown();
    await session.dispose();
  });

  test('stop and loss of every playable track clear controls', () async {
    final tracks = _tracks('project-clear', 2);
    final session = _session('project-clear', tracks, FakeTrackPlayerFactory());
    await _loadAll(session, tracks);
    final media = await _media();
    final coordinator = BackgroundMediaCoordinator(mediaSession: media);
    await coordinator.bindProject(
      project: _project('project-clear', tracks),
      session: session,
    );
    await session.playAll();
    await coordinator.flush();

    await session.stopAll();
    await coordinator.flush();
    expect(
      media.publications.last.playbackState.status,
      SystemMediaPlaybackStatus.idle,
    );
    expect(media.publications.last.playbackState.controls, isEmpty);

    await coordinator.shutdown();
    await session.dispose();
  });

  test('stale generation cannot mutate a switched project', () async {
    final tracksA = _tracks('project-a', 1);
    final factoryA = FakeTrackPlayerFactory(
      commandDelays: <ProjectTrackId, Map<FakePlayerCommandKind, Duration>>{
        tracksA.single.id: <FakePlayerCommandKind, Duration>{
          FakePlayerCommandKind.pause: const Duration(milliseconds: 20),
        },
      },
    );
    final sessionA = _session('project-a', tracksA, factoryA);
    await _loadAll(sessionA, tracksA);
    final tracksB = _tracks('project-b', 1);
    final sessionB = _session('project-b', tracksB, FakeTrackPlayerFactory());
    await _loadAll(sessionB, tracksB);
    final media = await _media();
    final coordinator = BackgroundMediaCoordinator(mediaSession: media);
    await coordinator.bindProject(
      project: _project('project-a', tracksA),
      session: sessionA,
    );
    await sessionA.playAll();
    await coordinator.flush();
    final oldGeneration = coordinator.activeGeneration!;
    final oldBinding = media.bindings.single;

    final pauseFuture = coordinator.remotePause(generation: oldGeneration);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    final switchFuture = coordinator.bindProject(
      project: _project('project-b', tracksB),
      session: sessionB,
    );

    final staleCompletion = await pauseFuture;
    await switchFuture;
    expect(
      staleCompletion.status,
      BackgroundMediaCommandStatus.staleCompletion,
    );
    expect(coordinator.activeGeneration, isNot(oldGeneration));
    expect(
      media.publications.last.metadata.projectId,
      sessionB.state.projectId,
    );
    await oldBinding.onPause();

    await coordinator.shutdown();
    expect(media.isDisposed, isTrue);
    await sessionA.dispose();
    await sessionB.dispose();
  });
}

Future<FakeSystemMediaSession> _media() async {
  final media = FakeSystemMediaSession();
  await media.initialize();
  return media;
}

Future<void> _loadAll(
  MixSessionController session,
  Iterable<ProjectTrack> tracks,
) async {
  for (final track in tracks) {
    await session.loadTrack(track.id, _source(track));
  }
}

MixSessionController _session(
  String projectId,
  List<ProjectTrack> tracks,
  FakeTrackPlayerFactory factory,
) {
  return MixSessionController(
    project: _project(projectId, tracks),
    tracks: tracks,
    playerFactory: factory,
  );
}

MixProject _project(String projectId, List<ProjectTrack> tracks) {
  final now = DateTime.utc(2026, 1, 1);
  return MixProject(
    id: ProjectId.parse(projectId),
    title: 'Project $projectId',
    trackIds: tracks.map((track) => track.id),
    createdAt: now,
    updatedAt: now,
    lastOpenedAt: now,
  );
}

List<ProjectTrack> _tracks(String projectId, int count) {
  final now = DateTime.utc(2026, 1, 1);
  return List<ProjectTrack>.generate(
    count,
    (index) => ProjectTrack(
      id: ProjectTrackId.parse('$projectId-track-$index'),
      projectId: ProjectId.parse(projectId),
      mediaAssetId: MediaAssetId.parse('$projectId-asset-$index'),
      title: 'Track $index',
      order: index,
      createdAt: now,
      updatedAt: now,
    ),
  );
}

PlayableSource _source(ProjectTrack track) {
  return LocalPlayableSource(
    assetId: track.mediaAssetId,
    locator: '/managed/${track.mediaAssetId.value}.wav',
  );
}
