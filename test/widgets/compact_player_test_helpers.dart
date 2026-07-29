import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';
import 'package:layered_audio/features/mix_session/presentation/current_project_player_page.dart';

List<ProjectTrack> compactTracks(
  int count, {
  String projectId = 'project-section-8',
}) {
  return List<ProjectTrack>.generate(count, (index) {
    final number = index + 1;
    return ProjectTrack(
      id: ProjectTrackId.parse('track-$number'),
      projectId: ProjectId.parse(projectId),
      mediaAssetId: MediaAssetId.parse('asset-$number'),
      title: 'Track $number',
      order: index,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
  });
}

MixProject compactProject(
  List<ProjectTrack> tracks, {
  String title = 'Section 8 project',
}) {
  final now = DateTime.utc(2026, 1, 1);
  return MixProject(
    id: tracks.isEmpty
        ? ProjectId.parse('project-section-8')
        : tracks.first.projectId,
    title: title,
    trackIds: tracks.map((track) => track.id),
    createdAt: now,
    updatedAt: now,
    lastOpenedAt: now,
  );
}

Map<MediaAssetId, MediaAsset> compactAssets(
  List<ProjectTrack> tracks, {
  String Function(ProjectTrack track)? nameFor,
}) {
  return <MediaAssetId, MediaAsset>{
    for (final track in tracks)
      track.mediaAssetId: MediaAsset(
        id: track.mediaAssetId,
        managedLocator: '/managed/${track.id.value}.wav',
        originalName: nameFor?.call(track) ?? '${track.id.value}_audio.wav',
        extension: 'wav',
        byteSize: 1,
        importedAt: DateTime.utc(2026, 1, 1),
      ),
  };
}

MixSessionController compactSession(
  List<ProjectTrack> tracks, {
  FakeTrackPlayerFactory? factory,
  String projectTitle = 'Section 8 project',
  Duration masterVolumeUpdateWindow = Duration.zero,
}) {
  return MixSessionController(
    project: compactProject(tracks, title: projectTitle),
    tracks: tracks,
    playerFactory: factory ?? FakeTrackPlayerFactory(),
    masterVolumeUpdateWindow: masterVolumeUpdateWindow,
  );
}

LocalPlayableSource compactSource(ProjectTrack track) {
  return LocalPlayableSource(
    assetId: track.mediaAssetId,
    locator: '/managed/${track.id.value}.wav',
  );
}

TrackPlaybackSnapshot compactSnapshot(
  ProjectTrack track,
  TrackPlaybackPhase phase, {
  Duration position = Duration.zero,
  Duration? duration,
  bool playRequested = false,
  ApplicationFailure? failure,
}) {
  return TrackPlaybackSnapshot(
    trackId: track.id,
    phase: phase,
    position: position,
    duration: duration,
    playRequested: playRequested,
    failure: failure,
  );
}

MaterialApp compactPageApp(
  MixSessionController session,
  List<ProjectTrack> tracks, {
  String? projectTitle,
  Map<MediaAssetId, MediaAsset>? assets,
  Future<void> Function()? onImport,
  Future<void> Function(ProjectTrack track)? onRemoveTrack,
  Future<void> Function(ProjectTrack track)? onReloadTrack,
  Future<void> Function(ProjectTrack track)? onKeepTrackPaused,
  Future<void> Function(List<ProjectTrack> tracks)? onReorderTracks,
  Future<void> Function(String title)? onRenameProject,
  Future<void> Function()? onCleanupUnusedMedia,
  void Function(String region)? onBuildRegion,
  double width = 390,
  double height = 900,
  TextScaler textScaler = TextScaler.noScaling,
  bool disableAnimations = false,
  bool accessibleNavigation = false,
}) {
  final page = CurrentProjectPlayerPage(
    session: session,
    project: compactProject(tracks, title: projectTitle ?? 'Section 8 project'),
    tracks: tracks,
    assets: assets ?? compactAssets(tracks),
    onImport: onImport,
    onRemoveTrack: onRemoveTrack,
    onReloadTrack: onReloadTrack,
    onKeepTrackPaused: onKeepTrackPaused,
    onReorderTracks: onReorderTracks,
    onRenameProject: onRenameProject,
    onCleanupUnusedMedia: onCleanupUnusedMedia,
    onBuildRegion: onBuildRegion,
  );
  return MaterialApp(
    theme: AppTheme.dark(),
    home: OverflowBox(
      alignment: Alignment.topLeft,
      minWidth: width,
      maxWidth: width,
      minHeight: height,
      maxHeight: height,
      child: SizedBox(
        width: width,
        height: height,
        child: MediaQuery(
          data: MediaQueryData(
            size: Size(width, height),
            textScaler: textScaler,
            disableAnimations: disableAnimations,
            accessibleNavigation: accessibleNavigation,
          ),
          child: page,
        ),
      ),
    ),
  );
}

Future<void> disposeCompactSession(
  WidgetTester tester,
  MixSessionController session,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.runAsync(
    () => session.dispose().timeout(const Duration(seconds: 1)),
  );
}

final class BuildCountProbe extends StatelessWidget {
  const BuildCountProbe({required this.name, required this.counts, super.key});

  final String name;
  final Map<String, int> counts;

  @override
  Widget build(BuildContext context) {
    counts[name] = (counts[name] ?? 0) + 1;
    return SizedBox(key: ValueKey<String>(name), child: Text(name));
  }
}
