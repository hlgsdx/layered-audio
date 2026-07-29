import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:layered_audio/app/bootstrap.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/background_media/infrastructure/fakes/fake_system_media_session.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  test('bootstrap creates the localized default project and runtime', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    final bootstrap = AppBootstrap(
      database: database,
      playerFactory: FakeTrackPlayerFactory(),
      audioSessionCoordinator: null,
    );

    final runtime = await bootstrap.initialize();

    expect(runtime.project.title, '叠声');
    expect(runtime.tracks, isEmpty);
    expect(runtime.session.state.projectId, runtime.project.id);

    await runtime.dispose();
    await bootstrap.dispose();
  });

  test('bootstrap restores persisted tracks without auto-playing', () async {
    final database = db.AppDatabase(NativeDatabase.memory());
    final store = ProjectStore(database);
    final current = await store.ensureCurrentProject(defaultTitle: '叠声');
    final asset = MediaAsset(
      id: MediaAssetId.parse('asset-bootstrap'),
      managedLocator: '/managed/bootstrap.mp3',
      originalName: 'bootstrap.mp3',
      extension: 'mp3',
      byteSize: 128,
      importedAt: DateTime.utc(2026, 1, 1),
    );
    await store.insertMediaAsset(asset);
    await store.addTrack(projectId: current.project.id, mediaAssetId: asset.id);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        ProjectTrackId.parse('track-0'): const Duration(seconds: 30),
      },
    );
    final bootstrap = AppBootstrap(
      database: database,
      projectStore: store,
      playerFactory: factory,
      audioSessionCoordinator: null,
    );

    final runtime = await bootstrap.initialize();

    expect(runtime.tracks, hasLength(1));
    expect(
      runtime.session.state.trackStates.values.single.snapshot.phase,
      TrackPlaybackPhase.ready,
    );
    expect(runtime.session.state.playingCount, 0);

    await runtime.session.setMasterVolume(Volume(0.4));
    expect(runtime.checkpoint.pendingCount, greaterThanOrEqualTo(1));
    await runtime.session.setTrackVolume(runtime.tracks.single.id, Volume(0.6));

    factory.createdInstances.single.emit(
      TrackPlaybackSnapshot(
        trackId: runtime.tracks.single.id,
        phase: TrackPlaybackPhase.playing,
        playRequested: true,
        position: const Duration(seconds: 2),
        duration: const Duration(seconds: 30),
      ),
    );

    await runtime.dispose();
    final reopened = await store.openProject(runtime.project.id);
    expect(reopened.project.masterVolume, Volume(0.4));
    expect(reopened.tracks.single.savedPosition, const Duration(seconds: 2));
    expect(reopened.tracks.single.volume, Volume(0.6));
    await bootstrap.dispose();
  });

  test(
    'background media initialization failure keeps foreground playback',
    () async {
      final database = db.AppDatabase(NativeDatabase.memory());
      final failure = BackgroundMediaSessionInitializationFailed(
        platform: 'ios',
        operation: 'initialize',
      );
      final media = FakeSystemMediaSession(
        failurePlan: FakeSystemMediaSessionFailurePlan(
          failures: <FakeSystemMediaSessionOperation, ApplicationFailure>{
            FakeSystemMediaSessionOperation.initialize: failure,
          },
        ),
      );
      final bootstrap = AppBootstrap(
        database: database,
        playerFactory: FakeTrackPlayerFactory(),
        audioSessionCoordinator: null,
        systemMediaSession: media,
        capabilities: PlatformCapabilities.iosImplementedButUnverified,
        platform: 'ios',
      );

      final runtime = await bootstrap.initialize();

      expect(runtime.backgroundMediaCoordinator, isNull);
      expect(runtime.backgroundMediaFailure, same(failure));
      expect(
        runtime.session.state.capabilities.backgroundPlaybackAvailability,
        BackgroundPlaybackAvailability.unavailable,
      );
      expect(runtime.session.state.playingCount, 0);

      await runtime.dispose();
      await bootstrap.dispose();
      expect(media.disposeCount, 1);
    },
  );

  test(
    'successful background binding outlives lifecycle foreground changes',
    () async {
      final database = db.AppDatabase(NativeDatabase.memory());
      final media = FakeSystemMediaSession();
      final bootstrap = AppBootstrap(
        database: database,
        playerFactory: FakeTrackPlayerFactory(),
        audioSessionCoordinator: null,
        systemMediaSession: media,
        capabilities: PlatformCapabilities.iosImplementedButUnverified,
        platform: 'ios',
      );

      final runtime = await bootstrap.initialize();
      expect(runtime.backgroundMediaCoordinator, isNotNull);
      expect(media.bindingGenerations, [1]);

      await runtime.handleLifecycleState(AppLifecycleState.inactive);
      await runtime.handleLifecycleState(AppLifecycleState.resumed);
      expect(runtime.session.state.playingCount, 0);
      expect(media.isDisposed, isFalse);

      await runtime.dispose();
      await bootstrap.dispose();
      expect(media.disposeCount, 1);
    },
  );
}
