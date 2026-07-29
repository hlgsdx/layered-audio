import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/master_control_dock.dart';

void main() {
  test('renders every existing aggregate state without new resume logic', () {
    expect(masterPlaybackStateLabel(MasterPlaybackState.idle), '待机');
    expect(masterPlaybackStateLabel(MasterPlaybackState.playing), '同步播放');
    expect(masterPlaybackStateLabel(MasterPlaybackState.mixed), '混合播放');
    expect(
      masterPlaybackStateLabel(MasterPlaybackState.pausedByMaster),
      '主控暂停',
    );
    expect(
      masterPlaybackStateLabel(MasterPlaybackState.pausedByInterruption),
      '中断暂停',
    );
    expect(masterPlaybackStateLabel(MasterPlaybackState.degraded), '部分失败');
    expect(masterPlaybackStateLabel(MasterPlaybackState.stopped), '已停止');
  });

  testWidgets('renders aggregate controls from the existing session state', (
    tester,
  ) async {
    final tracks = <ProjectTrack>[_track(0), _track(1)];
    final factory = FakeTrackPlayerFactory();
    final session = _session(
      tracks,
      factory,
      masterVolumeUpdateWindow: Duration.zero,
    );
    await tester.pumpWidget(_app(MasterControlDock(session: session)));
    expect(find.text('0 / 2'), findsOneWidget);
    expect(find.text('待机'), findsOneWidget);
    expect(find.byKey(const ValueKey<String>('aggregate-stop')), findsNothing);

    expect(
      find.byKey(const ValueKey<String>('master-volume-percentage')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });

  testWidgets('exposes aggregate and master-volume state semantics', (
    tester,
  ) async {
    final session = _session(<ProjectTrack>[
      _track(0),
      _track(1),
    ], FakeTrackPlayerFactory());
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(_app(MasterControlDock(session: session)));

    final aggregate = tester.getSemantics(find.bySemanticsLabel('播放全部轨道'));
    expect(aggregate.flagsCollection.isButton, isTrue);
    expect(aggregate.flagsCollection.isEnabled, isNotNull);
    expect(find.bySemanticsLabel('播放全部轨道'), findsOneWidget);
    expect(find.text('待机'), findsOneWidget);
    expect(find.text('0 / 2'), findsOneWidget);

    expect(find.bySemanticsLabel(RegExp('主音量')), findsAtLeastNWidgets(1));
    expect(find.text('100%'), findsOneWidget);
    expect(
      tester.getSize(
        find.byKey(const ValueKey<String>('aggregate-play-pause')),
      ),
      Size(48, 48),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
    semantics.dispose();
  });

  testWidgets('dock rebuild instrumentation ignores track-only changes', (
    tester,
  ) async {
    final track = _track(0);
    final session = _session(
      <ProjectTrack>[track],
      FakeTrackPlayerFactory(),
      masterVolumeUpdateWindow: Duration.zero,
    );
    final regions = <String>[];
    await tester.pumpWidget(
      _app(MasterControlDock(session: session, onBuildRegion: regions.add)),
    );
    expect(regions, <String>['dock']);

    await session.setTrackVolume(track.id, Volume(0.4));
    await tester.pump();
    expect(regions, <String>['dock']);

    await tester.runAsync(() async {
      await session.setMasterVolume(Volume(0.6));
    });
    await tester.pump();
    expect(regions, <String>['dock', 'dock']);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });

  testWidgets(
    'keeps stop in optional secondary overflow and avoids global transport',
    (tester) async {
      final session = _session(<ProjectTrack>[
        _track(0),
      ], FakeTrackPlayerFactory());
      await tester.pumpWidget(
        _app(MasterControlDock(session: session, showStopAction: true)),
      );

      expect(find.byIcon(Icons.skip_previous), findsNothing);
      expect(find.byIcon(Icons.skip_next), findsNothing);
      expect(find.byType(Slider), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('aggregate-secondary-actions')),
      );
      await tester.pump();
      expect(find.text('停止全部轨道'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => session.dispose().timeout(const Duration(seconds: 1)),
      );
    },
  );

  testWidgets(
    'keeps every dock control in one horizontal row at narrow, large-text, and wide constraints',
    (tester) async {
      final session = _session(<ProjectTrack>[
        _track(0),
      ], FakeTrackPlayerFactory());
      for (final configuration in <({double width, TextScaler textScaler})>[
        (width: 320, textScaler: const TextScaler.linear(2)),
        (width: 375, textScaler: TextScaler.noScaling),
        (width: 390, textScaler: TextScaler.noScaling),
        (width: 768, textScaler: TextScaler.noScaling),
        (width: 834, textScaler: TextScaler.noScaling),
        (width: 1440, textScaler: TextScaler.noScaling),
      ]) {
        await tester.pumpWidget(
          _app(
            MasterControlDock(session: session),
            width: configuration.width,
            textScaler: configuration.textScaler,
          ),
        );
        await tester.pump();
        final dock = tester.getRect(
          find.byKey(const ValueKey<String>('master-control-dock')),
        );
        expect(dock.width, lessThanOrEqualTo(configuration.width));
        expect(
          find.byKey(const ValueKey<String>('aggregate-play-pause')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('master-volume')),
          findsOneWidget,
        );
        final row = tester.getRect(
          find.byKey(const ValueKey<String>('master-control-row')),
        );
        final primary = tester.getRect(
          find.byKey(const ValueKey<String>('aggregate-play-pause')),
        );
        final volume = tester.getRect(
          find.byKey(const ValueKey<String>('master-volume')),
        );
        final percentage = tester.getRect(
          find.byKey(const ValueKey<String>('master-volume-percentage')),
        );
        expect(primary.center.dy, closeTo(volume.center.dy, 1));
        expect(volume.center.dy, closeTo(percentage.center.dy, 1));
        expect(row.width, lessThanOrEqualTo(configuration.width));
        expect(tester.takeException(), isNull);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => session.dispose().timeout(const Duration(seconds: 1)),
      );
    },
  );
}

Widget _app(
  Widget child, {
  double width = 390,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: MediaQuery(
      data: MediaQueryData(size: Size(width, 700), textScaler: textScaler),
      child: Scaffold(
        body: Center(
          child: SizedBox(width: width, child: child),
        ),
      ),
    ),
  );
}

MixSessionController _session(
  List<ProjectTrack> tracks,
  FakeTrackPlayerFactory factory, {
  Duration masterVolumeUpdateWindow = const Duration(milliseconds: 75),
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
