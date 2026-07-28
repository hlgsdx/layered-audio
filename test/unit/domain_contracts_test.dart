import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart'
    hide effectiveVolume;
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  // 这些测试覆盖无真实音频设备时仍必须成立的纯领域不变量。
  group('typed domain values', () {
    test('clamps finite volume and rejects non-finite values', () {
      expect(Volume(2.0).value, 1.0);
      expect(Volume(-1.0).value, 0.0);
      expect(() => Volume(double.nan), throwsArgumentError);
    });

    test('keeps media assets separate from project tracks', () {
      final assetId = MediaAssetId.parse('asset-a');
      final projectId = ProjectId.parse('project-a');
      final asset = MediaAsset(
        id: assetId,
        managedLocator: '/managed/a.mp3',
        originalName: 'a.mp3',
        extension: 'mp3',
        byteSize: 10,
        importedAt: DateTime.utc(2026),
      );
      final first = ProjectTrack(
        id: ProjectTrackId.parse('track-a'),
        projectId: projectId,
        mediaAssetId: asset.id,
        title: 'A',
        order: 0,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
      final second = ProjectTrack(
        id: ProjectTrackId.parse('track-b'),
        projectId: projectId,
        mediaAssetId: asset.id,
        title: 'B',
        order: 1,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
        volume: Volume(0.5),
      );

      expect(first.mediaAssetId, second.mediaAssetId);
      expect(first.id, isNot(second.id));
      expect(first.volume.value, 1.0);
    });
  });

  group('session state', () {
    test('keeps aggregate and interruption plans distinct', () {
      final first = ProjectTrackId.parse('track-a');
      final second = ProjectTrackId.parse('track-b');
      final aggregate = AggregateResumePlan(
        trackIds: [first, second],
        epoch: 1,
      );
      final interruption = InterruptionResumePlan(
        trackIds: [first, second],
        interruptionId: 'interrupt-1',
        epoch: 2,
      ).keepPaused(second);

      expect(aggregate.trackIds, containsAll([first, second]));
      expect(interruption.eligibleTrackIds, contains(first));
      expect(interruption.eligibleTrackIds, hasLength(1));
      expect(aggregate.epoch, isNot(interruption.epoch));
    });

    test('counts playing and requested buffering only', () {
      final snapshots = [
        TrackPlaybackSnapshot(
          trackId: ProjectTrackId.parse('track-a'),
          phase: TrackPlaybackPhase.playing,
          playRequested: true,
          position: Duration.zero,
        ),
        TrackPlaybackSnapshot(
          trackId: ProjectTrackId.parse('track-b'),
          phase: TrackPlaybackPhase.buffering,
          playRequested: true,
          position: Duration.zero,
        ),
        TrackPlaybackSnapshot(
          trackId: ProjectTrackId.parse('track-c'),
          phase: TrackPlaybackPhase.buffering,
          playRequested: false,
          position: Duration.zero,
        ),
      ];

      expect(playingCount(snapshots), 2);
      expect(
        deriveMasterPlaybackState(
          snapshots: snapshots,
          transportMode: AggregateTransportMode.playing,
        ),
        MasterPlaybackState.mixed,
      );
    });

    test('composes master, track and mute volume', () {
      expect(
        effectiveVolume(master: Volume(0.8), track: Volume(0.65), muted: false),
        closeTo(0.52, 0.0001),
      );
      expect(
        effectiveVolume(master: Volume(0.8), track: Volume(0.65), muted: true),
        0.0,
      );
    });
  });

  group('fake player', () {
    test('supports independent players without an eight-track cap', () async {
      final factory = FakeTrackPlayerFactory();
      final players = [
        for (var index = 0; index < 8; index++)
          factory.create(ProjectTrackId.parse('track-$index')),
      ];
      final source = LocalPlayableSource(
        assetId: MediaAssetId.parse('asset-a'),
        locator: '/managed/a.mp3',
      );

      for (final player in players) {
        await player.load(source);
      }
      await players.first.play();

      expect(factory.created, hasLength(8));
      expect(players.first.snapshot.phase, TrackPlaybackPhase.playing);
      expect(players[1].snapshot.phase, TrackPlaybackPhase.ready);

      for (final player in players) {
        await player.dispose();
      }
    });
  });
}
