import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_input_spike.dart';

void main() {
  testWidgets(
    'reads total count, playing count and exact original filename from existing inputs',
    (tester) async {
      final tracks = _tracks(4);
      final factory = FakeTrackPlayerFactory();
      final session = _session(tracks, factory);
      for (final track in tracks) {
        await session.loadTrack(
          track.id,
          LocalPlayableSource(
            assetId: track.mediaAssetId,
            locator: '/managed/${track.id.value}.wav',
          ),
        );
      }
      for (final track in tracks.take(3)) {
        factory.created[track.id]!.emit(
          TrackPlaybackSnapshot(
            trackId: track.id,
            phase: TrackPlaybackPhase.playing,
            playRequested: true,
          ),
        );
      }

      final assets = <MediaAssetId, MediaAsset>{
        for (final entry in _filenames.entries)
          tracks[entry.key].mediaAssetId: MediaAsset(
            id: tracks[entry.key].mediaAssetId,
            managedLocator: '/managed/${tracks[entry.key].id.value}.audio',
            originalName: entry.value,
            extension: entry.value.split('.').last,
            byteSize: 1,
            importedAt: DateTime.utc(2026, 1, 1),
          ),
      };

      await tester.pumpWidget(
        MaterialApp(
          home: PlayerInputSpike(
            tracks: tracks,
            sessionState: session.state,
            assets: assets,
          ),
        ),
      );

      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('input-spike-total-count')),
            )
            .data,
        '4',
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('input-spike-playing-count')),
            )
            .data,
        '3',
      );
      for (final filename in _filenames.values) {
        expect(find.text(filename), findsOneWidget);
      }
      expect(find.text('RJ123456 本編 耳かき'), findsNothing);
      expect(find.text('wav'), findsNothing);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => session.dispose().timeout(const Duration(seconds: 1)),
      );
    },
  );

  testWidgets(
    'changing the real collection changes total count without a projection',
    (tester) async {
      final firstTracks = _tracks(1);
      final secondTracks = _tracks(2);
      final session = _session(firstTracks, FakeTrackPlayerFactory());
      final assets = <MediaAssetId, MediaAsset>{
        firstTracks.single.mediaAssetId: _asset(firstTracks.single, 'one.wav'),
        secondTracks[1].mediaAssetId: _asset(secondTracks[1], 'two.wav'),
      };

      await tester.pumpWidget(
        MaterialApp(
          home: PlayerInputSpike(
            tracks: firstTracks,
            sessionState: session.state,
            assets: assets,
          ),
        ),
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('input-spike-total-count')),
            )
            .data,
        '1',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: PlayerInputSpike(
            tracks: secondTracks,
            sessionState: session.state,
            assets: assets,
          ),
        ),
      );
      expect(
        tester
            .widget<Text>(
              find.byKey(const ValueKey<String>('input-spike-total-count')),
            )
            .data,
        '2',
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => session.dispose().timeout(const Duration(seconds: 1)),
      );
    },
  );
}

const _filenames = <int, String>{
  0: 'track_01_low_pulse.wav',
  1: 'RJ123456_本編_耳かき_右耳_高音質版.wav',
  2: '【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac',
  3: 'voice_track_(final)_v2_48kHz_24bit.wav',
};

List<ProjectTrack> _tracks(int count) {
  return List<ProjectTrack>.generate(
    count,
    (index) => ProjectTrack(
      id: ProjectTrackId.parse('input-track-${index + 1}'),
      projectId: ProjectId.parse('input-project'),
      mediaAssetId: MediaAssetId.parse('input-asset-${index + 1}'),
      title: 'Fixture title ${index + 1}',
      order: index,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
  );
}

MixSessionController _session(
  List<ProjectTrack> tracks,
  FakeTrackPlayerFactory factory,
) {
  return MixSessionController(
    project: MixProject(
      id: ProjectId.parse('input-project'),
      title: 'Input spike',
      trackIds: tracks.map((track) => track.id),
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      lastOpenedAt: DateTime.utc(2026, 1, 1),
    ),
    tracks: tracks,
    playerFactory: factory,
  );
}

MediaAsset _asset(ProjectTrack track, String filename) {
  return MediaAsset(
    id: track.mediaAssetId,
    managedLocator: '/managed/${track.id.value}.audio',
    originalName: filename,
    extension: filename.split('.').last,
    byteSize: 1,
    importedAt: DateTime.utc(2026, 1, 1),
  );
}
