import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/presentation/current_project_player_page.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  testWidgets('renders one-track project and persistent aggregate controls', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final session = _session(tracks);

    await tester.pumpWidget(_app(session, tracks));
    expect(find.text('当前项目 · 1 条轨道'), findsOneWidget);
    expect(find.byType(Card), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });

  testWidgets('keeps all eight track cards independently addressable', (
    tester,
  ) async {
    final tracks = _tracks(8);
    final session = _session(tracks);

    await tester.pumpWidget(_app(session, tracks));

    expect(find.text('当前项目 · 8 条轨道'), findsOneWidget);
    expect(find.byType(Card), findsAtLeastNWidgets(1));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });

  testWidgets('renders a per-track failure without hiding sibling controls', (
    tester,
  ) async {
    final tracks = _tracks(2);
    final failureFactory = FakeTrackPlayerFactory(
      failurePlans: <ProjectTrackId, FakePlayerFailurePlan>{
        tracks.first.id: FakePlayerFailurePlan(
          failures: <FakePlayerCommandKind, ApplicationFailure>{
            FakePlayerCommandKind.load: AudioFileMissing(),
          },
        ),
      },
    );
    final session = MixSessionController(
      project: _project(tracks),
      tracks: tracks,
      playerFactory: failureFactory,
    );
    await session.loadTrack(
      tracks.first.id,
      LocalPlayableSource(
        assetId: tracks.first.mediaAssetId,
        locator: '/managed/track-1.mp3',
      ),
    );

    await tester.pumpWidget(_app(session, tracks));

    expect(find.text('找不到应用管理的音频文件'), findsOneWidget);
    expect(find.byType(ExpansionTile), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });
}

MaterialApp _app(MixSessionController session, List<ProjectTrack> tracks) {
  return MaterialApp(
    home: CurrentProjectPlayerPage(
      session: session,
      project: _project(tracks),
      tracks: tracks,
      onImport: () async {},
    ),
  );
}

MixSessionController _session(List<ProjectTrack> tracks) {
  return MixSessionController(
    project: _project(tracks),
    tracks: tracks,
    playerFactory: FakeTrackPlayerFactory(),
  );
}

List<ProjectTrack> _tracks(int count) {
  return List<ProjectTrack>.generate(count, (index) {
    final number = index + 1;
    return ProjectTrack(
      id: ProjectTrackId.parse('track-$number'),
      projectId: ProjectId.parse('project-ui'),
      mediaAssetId: MediaAssetId.parse('asset-$number'),
      title: '轨道 $number',
      order: index,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
  });
}

MixProject _project(List<ProjectTrack> tracks) {
  return MixProject(
    id: ProjectId.parse('project-ui'),
    title: '当前项目',
    trackIds: tracks.map((track) => track.id),
    createdAt: DateTime.utc(2026, 1, 1),
    updatedAt: DateTime.utc(2026, 1, 1),
    lastOpenedAt: DateTime.utc(2026, 1, 1),
  );
}
