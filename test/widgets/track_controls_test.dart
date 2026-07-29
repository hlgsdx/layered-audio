import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_progress_control.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_transport_controls.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_volume_control.dart';

void main() {
  testWidgets('keeps seek preview local and commits exactly once on release', (
    tester,
  ) async {
    final setup = _Setup.withDuration(const Duration(minutes: 1));
    await setup.session.loadTrack(setup.track.id, _source(setup.track));
    await tester.pumpWidget(
      _app(
        TrackProgressControl(session: setup.session, trackId: setup.track.id),
      ),
    );

    final slider = tester.widget<Slider>(
      find.byKey(const ValueKey<String>('track-seek-track-1')),
    );
    slider.onChanged!(30000);
    await tester.pump();
    expect(
      tester
          .widget<Slider>(
            find.byKey(const ValueKey<String>('track-seek-track-1')),
          )
          .value,
      30000,
    );

    slider.onChangeEnd!(30000);
    await tester.pump();
    expect(
      setup.player.commands.where(
        (command) => command.kind == FakePlayerCommandKind.seek,
      ),
      hasLength(1),
    );
    expect(setup.player.commands.last.position, const Duration(seconds: 30));
    await _dispose(tester, setup.session);
  });

  testWidgets(
    'uses an honest unknown-duration progress treatment and disables skip',
    (tester) async {
      final setup = _Setup.withoutDuration();
      await setup.session.loadTrack(setup.track.id, _source(setup.track));
      await tester.pumpWidget(
        _app(
          Column(
            children: <Widget>[
              TrackProgressControl(
                session: setup.session,
                trackId: setup.track.id,
              ),
              TrackTransportControls(
                session: setup.session,
                trackId: setup.track.id,
              ),
            ],
          ),
        ),
      );

      expect(
        find.byKey(const ValueKey<String>('track-seek-unavailable')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey<String>('track-seek-track-1')),
        findsNothing,
      );
      expect(
        tester
            .widget<IconButton>(
              find.descendant(
                of: find.byKey(const ValueKey<String>('track-back-10-track-1')),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<IconButton>(
              find.descendant(
                of: find.byKey(
                  const ValueKey<String>('track-forward-10-track-1'),
                ),
                matching: find.byType(IconButton),
              ),
            )
            .onPressed,
        isNull,
      );
      await _dispose(tester, setup.session);
    },
  );

  testWidgets(
    'uses ten-second skips with matching semantics, clamps, and keeps replay',
    (tester) async {
      final setup = _Setup.withDuration(const Duration(seconds: 45));
      await setup.session.loadTrack(setup.track.id, _source(setup.track));
      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.ready,
          position: const Duration(seconds: 23),
          duration: const Duration(seconds: 45),
        ),
      );
      await tester.pumpWidget(
        _app(
          TrackTransportControls(
            session: setup.session,
            trackId: setup.track.id,
          ),
        ),
      );
      await tester.pump();

      expect(find.bySemanticsLabel('后退 10 秒'), findsOneWidget);
      expect(find.bySemanticsLabel('前进 10 秒'), findsOneWidget);
      expect(find.byTooltip('后退 10 秒'), findsOneWidget);
      expect(find.byTooltip('前进 10 秒'), findsOneWidget);
      expect(
        tester
            .widget<Icon>(
              find.descendant(
                of: find.byKey(const ValueKey<String>('track-back-10-track-1')),
                matching: find.byType(Icon),
              ),
            )
            .icon,
        Icons.replay_10,
      );
      expect(
        tester
            .widget<Icon>(
              find.descendant(
                of: find.byKey(
                  const ValueKey<String>('track-forward-10-track-1'),
                ),
                matching: find.byType(Icon),
              ),
            )
            .icon,
        Icons.forward_10,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('track-back-10-track-1')),
      );
      await tester.pump();
      expect(setup.player.commands.last.position, const Duration(seconds: 13));

      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.ready,
          position: const Duration(seconds: 4),
          duration: const Duration(seconds: 45),
        ),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('track-back-10-track-1')),
      );
      await tester.pump();
      expect(setup.player.commands.last.position, Duration.zero);

      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.ready,
          position: const Duration(seconds: 39),
          duration: const Duration(seconds: 45),
        ),
      );
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('track-forward-10-track-1')),
      );
      await tester.pump();
      expect(setup.player.commands.last.position, const Duration(seconds: 45));

      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.completed,
          position: const Duration(seconds: 45),
          duration: const Duration(seconds: 45),
        ),
      );
      await tester.pump();
      final beforeReplay = setup.player.commands.length;
      await tester.tap(
        find.byKey(const ValueKey<String>('track-play-track-1')),
      );
      await tester.pump();
      expect(
        setup.player.commands
            .sublist(beforeReplay)
            .map((command) => command.kind),
        containsAllInOrder(<FakePlayerCommandKind>[
          FakePlayerCommandKind.seek,
          FakePlayerCommandKind.play,
        ]),
      );
      await _dispose(tester, setup.session);
    },
  );

  testWidgets('ten-second skip affects only its own track', (tester) async {
    final setup = _TwoTrackSetup.withDuration(const Duration(seconds: 45));
    await setup.session.loadTrack(setup.first.id, _source(setup.first));
    await setup.session.loadTrack(setup.second.id, _source(setup.second));
    setup.firstPlayer.emit(
      TrackPlaybackSnapshot(
        trackId: setup.first.id,
        phase: TrackPlaybackPhase.ready,
        position: const Duration(seconds: 23),
        duration: const Duration(seconds: 45),
      ),
    );
    setup.secondPlayer.emit(
      TrackPlaybackSnapshot(
        trackId: setup.second.id,
        phase: TrackPlaybackPhase.ready,
        position: const Duration(seconds: 31),
        duration: const Duration(seconds: 45),
      ),
    );
    await tester.pumpWidget(
      _app(
        Column(
          children: <Widget>[
            TrackTransportControls(
              session: setup.session,
              trackId: setup.first.id,
            ),
            TrackTransportControls(
              session: setup.session,
              trackId: setup.second.id,
            ),
          ],
        ),
      ),
    );
    await tester.pump();

    final secondCommandCount = setup.secondPlayer.commands.length;
    await tester.tap(
      find.byKey(const ValueKey<String>('track-forward-10-track-1')),
    );
    await tester.pump();

    expect(
      setup.firstPlayer.commands.last.position,
      const Duration(seconds: 33),
    );
    expect(setup.secondPlayer.commands, hasLength(secondCommandCount));
    await _dispose(tester, setup.session);
  });

  testWidgets(
    'uses saved track volume and mute state without effective-volume display',
    (tester) async {
      final setup = _Setup.withDuration(const Duration(minutes: 1));
      await setup.session.setTrackVolume(setup.track.id, Volume(0.67));
      await tester.pumpWidget(
        _app(
          TrackVolumeControl(session: setup.session, trackId: setup.track.id),
        ),
      );
      await tester.pump();

      expect(find.text('67%'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('track-mute-track-1')),
      );
      await tester.pump();
      expect(setup.session.trackState(setup.track.id).muted, isTrue);
      expect(find.text('67%'), findsOneWidget);
      await _dispose(tester, setup.session);
    },
  );

  testWidgets(
    'shows loading, buffering and error treatment without normal ready text',
    (tester) async {
      final setup = _Setup.withDuration(const Duration(minutes: 1));
      await tester.pumpWidget(
        _app(
          TrackTransportControls(
            session: setup.session,
            trackId: setup.track.id,
            onRetry: () async {},
          ),
        ),
      );
      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.loading,
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('加载中'), findsOneWidget);

      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.buffering,
          playRequested: true,
          duration: const Duration(minutes: 1),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('缓冲中'), findsOneWidget);

      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.failed,
          failure: AudioFileMissing(),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('找不到应用管理的音频文件'), findsOneWidget);
      expect(find.text('重试'), findsOneWidget);

      setup.player.emit(
        TrackPlaybackSnapshot(
          trackId: setup.track.id,
          phase: TrackPlaybackPhase.ready,
          duration: const Duration(minutes: 1),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.text('就绪'), findsNothing);
      await _dispose(tester, setup.session);
    },
  );

  testWidgets(
    'samples each region and isolates sibling/effective-volume ticks',
    (tester) async {
      final setup = _TwoTrackSetup.withDuration(const Duration(minutes: 1));
      for (final track in <ProjectTrack>[setup.first, setup.second]) {
        await setup.session.loadTrack(track.id, _source(track));
      }
      final builds = <String, int>{};
      void onBuildRegion(String region) {
        builds.update(region, (count) => count + 1, ifAbsent: () => 1);
      }

      await tester.pumpWidget(
        _app(
          Column(
            children: <Widget>[
              TrackProgressControl(
                session: setup.session,
                trackId: setup.first.id,
                onBuildRegion: onBuildRegion,
              ),
              TrackProgressControl(
                session: setup.session,
                trackId: setup.second.id,
                onBuildRegion: onBuildRegion,
              ),
              TrackTransportControls(
                session: setup.session,
                trackId: setup.first.id,
                onBuildRegion: onBuildRegion,
              ),
              TrackTransportControls(
                session: setup.session,
                trackId: setup.second.id,
                onBuildRegion: onBuildRegion,
              ),
              TrackVolumeControl(
                session: setup.session,
                trackId: setup.first.id,
                onBuildRegion: onBuildRegion,
              ),
              TrackVolumeControl(
                session: setup.session,
                trackId: setup.second.id,
                onBuildRegion: onBuildRegion,
              ),
            ],
          ),
        ),
      );
      final before = Map<String, int>.of(builds);

      setup.firstPlayer.emit(
        TrackPlaybackSnapshot(
          trackId: setup.first.id,
          phase: TrackPlaybackPhase.ready,
          position: const Duration(seconds: 4),
          duration: const Duration(minutes: 1),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(
        builds['progress:track-1'],
        greaterThan(before['progress:track-1']!),
      );
      expect(builds['progress:track-2'], before['progress:track-2']);
      expect(builds['transport:track-1'], before['transport:track-1']);
      expect(builds['volume:track-1'], before['volume:track-1']);
      expect(builds['transport:track-2'], before['transport:track-2']);
      expect(builds['volume:track-2'], before['volume:track-2']);

      final afterPosition = Map<String, int>.of(builds);
      final masterUpdate = setup.session.setMasterVolume(Volume(0.5));
      await tester.pump(const Duration(milliseconds: 250));
      await masterUpdate;
      expect(builds, afterPosition);

      final volumeUpdate = setup.session.setTrackVolume(
        setup.first.id,
        Volume(0.4),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await volumeUpdate;
      expect(
        builds['volume:track-1'],
        greaterThan(afterPosition['volume:track-1']!),
      );
      expect(builds['volume:track-2'], afterPosition['volume:track-2']);
      expect(builds['progress:track-1'], afterPosition['progress:track-1']);
      expect(builds['transport:track-1'], afterPosition['transport:track-1']);
      await _dispose(tester, setup.session);
    },
  );

  testWidgets('cancels sampled callbacks when a control is removed', (
    tester,
  ) async {
    final setup = _Setup.withDuration(const Duration(minutes: 1));
    await setup.session.loadTrack(setup.track.id, _source(setup.track));
    var builds = 0;
    await tester.pumpWidget(
      _app(
        TrackProgressControl(
          session: setup.session,
          trackId: setup.track.id,
          onBuildRegion: (_) => builds++,
        ),
      ),
    );
    final beforeDispose = builds;
    await tester.pumpWidget(const SizedBox.shrink());
    setup.player.emit(
      TrackPlaybackSnapshot(
        trackId: setup.track.id,
        phase: TrackPlaybackPhase.ready,
        position: const Duration(seconds: 10),
        duration: const Duration(minutes: 1),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(builds, beforeDispose);
    await _dispose(tester, setup.session);
  });

  testWidgets('accepts the configurable cadence range and rejects outliers', (
    tester,
  ) async {
    final setup = _Setup.withDuration(const Duration(minutes: 1));
    expect(
      () => TrackProgressControl(
        session: setup.session,
        trackId: setup.track.id,
        samplePeriod: const Duration(milliseconds: 199),
      ),
      throwsAssertionError,
    );
    expect(
      () => TrackTransportControls(
        session: setup.session,
        trackId: setup.track.id,
        samplePeriod: const Duration(milliseconds: 501),
      ),
      throwsAssertionError,
    );
    await tester.pumpWidget(
      _app(
        TrackVolumeControl(
          session: setup.session,
          trackId: setup.track.id,
          samplePeriod: const Duration(milliseconds: 200),
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await _dispose(tester, setup.session);
  });
}

Widget _app(Widget child) => MaterialApp(
  theme: AppTheme.dark(),
  home: Scaffold(body: Center(child: child)),
);

final class _Setup {
  _Setup._(this.session, this.track, this.player);

  final MixSessionController session;
  final ProjectTrack track;
  final FakeTrackPlayer player;

  factory _Setup.withDuration(Duration duration) => _create(duration);

  factory _Setup.withoutDuration() => _create(null);

  static _Setup _create(Duration? duration) {
    final track = ProjectTrack(
      id: ProjectTrackId.parse('track-1'),
      projectId: ProjectId.parse('project-controls'),
      mediaAssetId: MediaAssetId.parse('asset-1'),
      title: 'Track',
      order: 0,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{track.id: duration},
    );
    final session = MixSessionController(
      project: MixProject(
        id: track.projectId,
        title: 'Controls',
        trackIds: <ProjectTrackId>[track.id],
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
        lastOpenedAt: DateTime.utc(2026, 1, 1),
      ),
      tracks: <ProjectTrack>[track],
      playerFactory: factory,
    );
    return _Setup._(session, track, factory.created[track.id]!);
  }
}

final class _TwoTrackSetup {
  _TwoTrackSetup._(
    this.session,
    this.first,
    this.second,
    this.firstPlayer,
    this.secondPlayer,
  );

  final MixSessionController session;
  final ProjectTrack first;
  final ProjectTrack second;
  final FakeTrackPlayer firstPlayer;
  final FakeTrackPlayer secondPlayer;

  factory _TwoTrackSetup.withDuration(Duration duration) {
    final projectId = ProjectId.parse('project-controls');
    final first = _track(
      id: 'track-1',
      projectId: projectId,
      assetId: 'asset-1',
      order: 0,
    );
    final second = _track(
      id: 'track-2',
      projectId: projectId,
      assetId: 'asset-2',
      order: 1,
    );
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        first.id: duration,
        second.id: duration,
      },
    );
    final session = MixSessionController(
      project: MixProject(
        id: projectId,
        title: 'Controls',
        trackIds: <ProjectTrackId>[first.id, second.id],
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
        lastOpenedAt: DateTime.utc(2026, 1, 1),
      ),
      tracks: <ProjectTrack>[first, second],
      playerFactory: factory,
    );
    return _TwoTrackSetup._(
      session,
      first,
      second,
      factory.created[first.id]!,
      factory.created[second.id]!,
    );
  }
}

ProjectTrack _track({
  required String id,
  required ProjectId projectId,
  required String assetId,
  required int order,
}) => ProjectTrack(
  id: ProjectTrackId.parse(id),
  projectId: projectId,
  mediaAssetId: MediaAssetId.parse(assetId),
  title: 'Track $order',
  order: order,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 1),
);

PlayableSource _source(ProjectTrack track) => LocalPlayableSource(
  assetId: track.mediaAssetId,
  locator: '/managed/${track.id.value}.mp3',
);

Future<void> _dispose(WidgetTester tester, MixSessionController session) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.runAsync(
    () => session.dispose().timeout(const Duration(seconds: 1)),
  );
}
