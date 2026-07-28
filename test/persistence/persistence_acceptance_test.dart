import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;
import 'package:layered_audio/features/media_library/infrastructure/persistence/checkpoint_coordinator.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  test('project switch flushes the final runtime checkpoint', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    final store = ProjectStore(database);
    final first = await store.ensureCurrentProject();
    final asset = await store.insertMediaAsset(_asset('asset-switch'));
    final track = await store.addTrack(
      projectId: first.project.id,
      mediaAssetId: asset.id,
    );
    final second = await store.createProject(title: 'Second project');
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        track.id: const Duration(seconds: 30),
      },
    );
    final session = MixSessionController(
      project: first.project,
      tracks: [track],
      playerFactory: factory,
    );
    final clock = FakeClock(DateTime.utc(2026, 1, 1));
    final coordinator = CheckpointCoordinator(
      clock: clock,
      sink: StoreCheckpointSink(store, first.project.id),
    );

    // 项目切换前从会话快照采集最终值，再用语义事件触发同步 checkpoint。
    await session.loadTrack(track.id, _source(asset));
    await session.playTrack(track.id);
    factory.createdInstances.single.emit(
      TrackPlaybackSnapshot(
        trackId: track.id,
        phase: TrackPlaybackPhase.playing,
        playRequested: true,
        position: const Duration(seconds: 7),
        duration: const Duration(seconds: 30),
        effectiveVolume: 0.75,
      ),
    );
    final runtimeState = session.state.trackStates[track.id]!;
    coordinator.record(
      track.id,
      TrackCheckpoint(
        position: runtimeState.snapshot.position,
        volume: runtimeState.trackVolume,
        muted: runtimeState.muted,
        completed: runtimeState.snapshot.phase == TrackPlaybackPhase.completed,
      ),
    );
    await coordinator.onSemanticEvent();

    // 生命周期顺序要求最终 checkpoint 已经完成后，才释放旧项目运行时并打开新项目。
    await session.dispose();
    await coordinator.dispose();
    final switched = await store.openProject(second.id);
    expect(switched.project.id, second.id);

    final reopenedFirst = await store.openProject(first.project.id);
    expect(
      reopenedFirst.tracks.single.savedPosition,
      const Duration(seconds: 7),
    );
    expect(reopenedFirst.tracks.single.completed, isFalse);

    await database.close();
  });

  test(
    'checkpoint failure does not prevent session runtime disposal',
    () async {
      final tracks = [
        _track('track-dispose-a', 'asset-dispose-a'),
        _track('track-dispose-b', 'asset-dispose-b'),
      ];
      final factory = FakeTrackPlayerFactory();
      final session = MixSessionController(
        project: _project(tracks),
        tracks: tracks,
        playerFactory: factory,
      );
      final coordinator = CheckpointCoordinator(
        clock: FakeClock(),
        sink: AlwaysFailingCheckpointSink(),
      );

      for (final track in tracks) {
        await session.loadTrack(track.id, _sourceForTrack(track));
      }
      await session.playAll();

      // 持久化边界失败应留在 checkpoint 层，不能阻塞播放器和会话资源的释放。
      coordinator.record(
        tracks.first.id,
        _checkpoint(const Duration(seconds: 2)),
      );
      await expectLater(coordinator.flush(), throwsA(isA<DatabaseFailure>()));
      await session.dispose();
      await coordinator.dispose();

      for (final player in factory.createdInstances) {
        expect(
          player.commands.where(
            (command) => command.kind == FakePlayerCommandKind.dispose,
          ),
          hasLength(1),
        );
      }
    },
  );

  test(
    'checkpoint survives closing and reopening the native database',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'layered-audio-restart-',
      );
      final databaseFile = File('${directory.path}/layered_audio.sqlite');
      db.AppDatabase? database;
      db.AppDatabase? restartedDatabase;
      try {
        database = db.AppDatabase(NativeDatabase(databaseFile));
        final store = ProjectStore(database);
        final project = await store.ensureCurrentProject();
        final asset = await store.insertMediaAsset(_asset('asset-restart'));
        final track = await store.addTrack(
          projectId: project.project.id,
          mediaAssetId: asset.id,
        );
        await store.persistCheckpoint(
          project.project.id,
          <ProjectTrackId, TrackCheckpoint>{
            track.id: TrackCheckpoint(
              position: const Duration(seconds: 12),
              volume: Volume(0.35),
              muted: true,
              completed: false,
            ),
          },
        );
        await database.close();
        database = null;

        // 重新创建数据库连接后，关键项目、轨道和控制字段应完整恢复。
        restartedDatabase = db.AppDatabase(NativeDatabase(databaseFile));
        final restarted = await ProjectStore(
          restartedDatabase,
        ).openProject(project.project.id);
        expect(restarted.project.id, project.project.id);
        expect(
          restarted.tracks.single.savedPosition,
          const Duration(seconds: 12),
        );
        expect(restarted.tracks.single.volume, Volume(0.35));
        expect(restarted.tracks.single.muted, isTrue);
        expect(restarted.tracks.single.completed, isFalse);
      } finally {
        await database?.close();
        await restartedDatabase?.close();
        await directory.delete(recursive: true);
      }
    },
  );
}

final class StoreCheckpointSink implements CheckpointSink {
  StoreCheckpointSink(this.store, this.projectId);

  final ProjectStore store;
  final ProjectId projectId;

  @override
  Future<void> persist(Map<ProjectTrackId, TrackCheckpoint> checkpoints) {
    return store.persistCheckpoint(projectId, checkpoints);
  }
}

final class AlwaysFailingCheckpointSink implements CheckpointSink {
  @override
  Future<void> persist(Map<ProjectTrackId, TrackCheckpoint> checkpoints) {
    throw StateError('injected persistence failure');
  }
}

TrackCheckpoint _checkpoint(Duration position) {
  return TrackCheckpoint(
    position: position,
    volume: Volume.full,
    muted: false,
    completed: false,
  );
}

MediaAsset _asset(String id) {
  return MediaAsset(
    id: MediaAssetId.parse(id),
    managedLocator: '/managed/$id.mp3',
    originalName: '$id.mp3',
    extension: 'mp3',
    byteSize: 64,
    importedAt: DateTime.utc(2026, 1, 1),
  );
}

ProjectTrack _track(String trackId, String assetId) {
  return ProjectTrack(
    id: ProjectTrackId.parse(trackId),
    projectId: ProjectId.parse('project-runtime'),
    mediaAssetId: MediaAssetId.parse(assetId),
    title: trackId,
    order: 0,
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
  );
}

MixProject _project(List<ProjectTrack> tracks) {
  return MixProject(
    id: ProjectId.parse('project-runtime'),
    title: 'Runtime project',
    trackIds: tracks.map((track) => track.id),
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    lastOpenedAt: DateTime.utc(2026, 1, 1),
  );
}

PlayableSource _source(MediaAsset asset) {
  return LocalPlayableSource(assetId: asset.id, locator: asset.managedLocator);
}

PlayableSource _sourceForTrack(ProjectTrack track) {
  return LocalPlayableSource(
    assetId: track.mediaAssetId,
    locator: '/managed/${track.mediaAssetId.value}.mp3',
  );
}
