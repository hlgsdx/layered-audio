import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/track_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  // 控制器测试只使用 fake player，覆盖 completed/replay、seek 和资源生命周期。
  test(
    'loads a track without auto-playing and restores a safe position',
    () async {
      final factory = FakeTrackPlayerFactory(
        durations: <ProjectTrackId, Duration?>{
          ProjectTrackId.parse('track-a'): const Duration(seconds: 10),
        },
      );
      final controller = TrackController(
        track: _track(savedPosition: const Duration(seconds: 12)),
        playerFactory: factory,
      );

      await controller.load(_source());

      expect(controller.state.snapshot.phase, TrackPlaybackPhase.ready);
      expect(controller.state.snapshot.position, const Duration(seconds: 10));
      expect(controller.state.snapshot.playRequested, isFalse);
      await controller.dispose();
    },
  );

  test('completed replay seeks zero before play', () async {
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        ProjectTrackId.parse('track-a'): const Duration(seconds: 10),
      },
    );
    final controller = TrackController(track: _track(), playerFactory: factory);
    await controller.load(_source());
    factory.createdInstances.single.emit(
      TrackPlaybackSnapshot(
        trackId: ProjectTrackId.parse('track-a'),
        phase: TrackPlaybackPhase.completed,
        position: const Duration(seconds: 10),
        duration: const Duration(seconds: 10),
      ),
    );

    await controller.play();
    final commands = factory.createdInstances.single.commands
        .map((command) => command.kind)
        .toList(growable: false);
    expect(
      commands,
      containsAllInOrder([
        FakePlayerCommandKind.seek,
        FakePlayerCommandKind.play,
      ]),
    );
    expect(controller.state.snapshot.phase, TrackPlaybackPhase.playing);
    await controller.dispose();
  });

  test('failed seek exposes structured failure and does not play', () async {
    final factory = FakeTrackPlayerFactory(
      failurePlans: <ProjectTrackId, FakePlayerFailurePlan>{
        ProjectTrackId.parse('track-a'): FakePlayerFailurePlan(
          failures: <FakePlayerCommandKind, ApplicationFailure>{
            FakePlayerCommandKind.seek: AudioSeekFailed(),
          },
        ),
      },
    );
    final controller = TrackController(track: _track(), playerFactory: factory);
    await controller.load(_source());
    await controller.seek(const Duration(seconds: 2));

    expect(controller.state.snapshot.phase, TrackPlaybackPhase.failed);
    expect(controller.state.snapshot.failure, isA<AudioSeekFailed>());
    expect(
      factory.createdInstances.single.commands.map((command) => command.kind),
      isNot(contains(FakePlayerCommandKind.play)),
    );
    await controller.dispose();
  });

  test('reload disposes the old player exactly once', () async {
    final factory = FakeTrackPlayerFactory();
    final controller = TrackController(track: _track(), playerFactory: factory);
    await controller.load(_source());
    final oldPlayer = factory.createdInstances.single;

    await controller.reload(_source());

    expect(factory.createdInstances, hasLength(2));
    expect(
      oldPlayer.commands.where(
        (command) => command.kind == FakePlayerCommandKind.dispose,
      ),
      hasLength(1),
    );
    await controller.dispose();
    await controller.dispose();
    expect(
      factory.createdInstances.last.commands.where(
        (command) => command.kind == FakePlayerCommandKind.dispose,
      ),
      hasLength(1),
    );
  });
}

ProjectTrack _track({Duration savedPosition = Duration.zero}) {
  final now = DateTime.utc(2026, 1, 1);
  return ProjectTrack(
    id: ProjectTrackId.parse('track-a'),
    projectId: ProjectId.parse('project-a'),
    mediaAssetId: MediaAssetId.parse('asset-a'),
    title: 'Track A',
    order: 0,
    savedPosition: savedPosition,
    createdAt: now,
    updatedAt: now,
  );
}

PlayableSource _source() {
  return LocalPlayableSource(
    assetId: MediaAssetId.parse('asset-a'),
    locator: '/managed/asset-a.mp3',
  );
}
