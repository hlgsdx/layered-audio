import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/app.dart';
import 'package:layered_audio/app/bootstrap.dart';
import 'package:layered_audio/app/media_importer.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'package:layered_audio/features/media_library/application/media_cleanup_models.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/domain/session_state.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/mix_session/presentation/current_project_player_page.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_header.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_shell.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';

void main() {
  testWidgets('renders one-track project and persistent aggregate controls', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final session = _session(tracks);

    await tester.pumpWidget(_app(session, tracks));
    expect(find.text('叠声'), findsOneWidget);
    expect(find.text('1 条轨道'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('track-card-track-1')),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey<String>('master-volume')), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });

  testWidgets(
    'uses one stretched player shell from narrow mobile through wide desktop',
    (tester) async {
      final tracks = _tracks(8);
      final session = _session(tracks);
      const widths = <double>[320, 375, 390, 768, 834, 1440];

      for (final width in widths) {
        await tester.pumpWidget(_app(session, tracks, width: width));
        await tester.pump();

        expect(find.byKey(PlayerShell.scaffoldKey), findsOneWidget);
        expect(find.byKey(PlayerShell.safeAreaKey), findsOneWidget);
        expect(find.byKey(PlayerShell.columnKey), findsOneWidget);
        expect(find.byKey(PlayerShell.trackListRegionKey), findsOneWidget);
        expect(find.byKey(PlayerHeader.settingsButtonKey), findsNothing);
        final trackList = tester.getRect(
          find.byKey(PlayerShell.trackListRegionKey),
        );
        final dock = tester.getRect(
          find.byKey(const ValueKey<String>('aggregate-play-pause')),
        );
        expect(trackList.bottom, lessThanOrEqualTo(dock.top));
        expect(dock.right, lessThanOrEqualTo(width));
      }

      await tester.pumpWidget(_app(session, tracks, width: 320));
      final lastCard = find.byKey(const ValueKey<String>('track-card-track-8'));
      final trackScrollable = find.descendant(
        of: find.byKey(PlayerShell.trackListRegionKey),
        matching: find.byType(Scrollable),
      );
      final scrollState = tester.state<ScrollableState>(trackScrollable);
      scrollState.position.jumpTo(scrollState.position.maxScrollExtent);
      await tester.pump();
      final dock = tester.getRect(
        find.byKey(const ValueKey<String>('aggregate-play-pause')),
      );
      expect(tester.getRect(lastCard).bottom, lessThan(dock.top));

      await _disposeSession(tester, session);
    },
  );

  testWidgets(
    'handles 320px empty-state shell at large text without overflow',
    (tester) async {
      final tracks = _tracks(0);
      final session = _session(tracks);

      await tester.pumpWidget(
        _app(
          session,
          tracks,
          width: 320,
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pump();

      for (final finder in <Finder>[
        find.byKey(PlayerHeader.menuButtonKey),
        find.byKey(const ValueKey<String>('import-audio')),
        find.byKey(const ValueKey<String>('aggregate-play-pause')),
        find.byKey(const ValueKey<String>('master-volume')),
      ]) {
        final rect = tester.getRect(finder);
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(320));
      }
      expect(tester.takeException(), isNull);

      await _disposeSession(tester, session);
    },
  );

  testWidgets('resize retains the session, players and local seek preview', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        tracks.single.id: const Duration(minutes: 1),
      },
    );
    final session = _session(tracks, factory: factory);
    await session.loadTrack(tracks.single.id, _source(tracks.single));

    await tester.pumpWidget(_app(session, tracks, width: 390));
    final slider = find.byKey(const ValueKey<String>('track-seek-track-1'));
    final gesture = await tester.startGesture(tester.getCenter(slider));
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();
    final preview = tester.widget<Slider>(slider).value;
    final createdPlayers = factory.createdInstances.length;

    await tester.pumpWidget(_app(session, tracks, width: 1440));
    await tester.pump();

    expect(
      identical(
        tester
            .widget<CurrentProjectPlayerPage>(
              find.byType(CurrentProjectPlayerPage),
            )
            .session,
        session,
      ),
      isTrue,
    );
    expect(factory.createdInstances, hasLength(createdPlayers));
    expect(tester.widget<Slider>(slider).value, closeTo(preview, 0.001));
    await gesture.up();
    await tester.pump();

    await _disposeSession(tester, session);
  });

  testWidgets('keeps all eight track cards independently addressable', (
    tester,
  ) async {
    final tracks = _tracks(8);
    final session = _session(tracks);

    await tester.pumpWidget(_app(session, tracks));

    expect(find.text('8 条轨道'), findsOneWidget);
    final scrollable = find.byType(Scrollable);
    for (var index = 1; index <= 8; index++) {
      final card = find.byKey(
        ValueKey<String>('track-card-track-$index'),
        skipOffstage: false,
      );
      await tester.scrollUntilVisible(card, 300, scrollable: scrollable);
      expect(card, findsOneWidget);
    }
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
    expect(find.text('部分失败'), findsOneWidget);
    expect(
      find.byKey(const ValueKey<String>('track-card-track-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('track-card-track-2')),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });

  testWidgets('renders every supported track playback phase', (tester) async {
    final tracks = _tracks(1);
    final factory = FakeTrackPlayerFactory();
    final session = _session(tracks, factory: factory);
    await tester.pumpWidget(_app(session, tracks));
    final player = factory.created[tracks.single.id]!;
    const duration = Duration(minutes: 1);
    final phases = <TrackPlaybackPhase>[
      TrackPlaybackPhase.idle,
      TrackPlaybackPhase.loading,
      TrackPlaybackPhase.ready,
      TrackPlaybackPhase.buffering,
      TrackPlaybackPhase.playing,
      TrackPlaybackPhase.paused,
      TrackPlaybackPhase.completed,
      TrackPlaybackPhase.stopped,
      TrackPlaybackPhase.failed,
    ];

    for (final phase in phases) {
      player.emit(
        _snapshot(
          tracks.single,
          phase,
          duration: duration,
          position: phase == TrackPlaybackPhase.completed
              ? duration
              : Duration.zero,
          playRequested:
              phase == TrackPlaybackPhase.buffering ||
              phase == TrackPlaybackPhase.playing,
          failure: phase == TrackPlaybackPhase.failed
              ? AudioFileMissing()
              : null,
        ),
      );
      await tester.pump();
    }

    expect(find.text('就绪'), findsNothing);
    expect(find.text('找不到应用管理的音频文件'), findsOneWidget);

    player.emit(
      _snapshot(tracks.single, TrackPlaybackPhase.ready, duration: duration),
    );
    await _disposeSession(tester, session);
  });

  testWidgets('completed track exposes from-head replay behavior', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        tracks.single.id: const Duration(minutes: 1),
      },
    );
    final session = _session(tracks, factory: factory);
    await session.loadTrack(tracks.single.id, _source(tracks.single));
    final player = factory.created[tracks.single.id]!;
    player.emit(
      _snapshot(
        tracks.single,
        TrackPlaybackPhase.completed,
        duration: const Duration(minutes: 1),
        position: const Duration(minutes: 1),
      ),
    );
    await tester.pumpWidget(_app(session, tracks));

    expect(find.byTooltip('从头重播'), findsOneWidget);
    final commandCount = player.commands.length;
    await tester.tap(find.byKey(const ValueKey<String>('track-play-track-1')));
    await tester.pump();
    final replayCommands = player.commands.sublist(commandCount);
    expect(
      replayCommands.map((command) => command.kind),
      containsAllInOrder(<FakePlayerCommandKind>[
        FakePlayerCommandKind.seek,
        FakePlayerCommandKind.play,
      ]),
    );
    expect(replayCommands.first.position, Duration.zero);

    await _disposeSession(tester, session);
  });

  testWidgets(
    'rename and key controls are accessible without visual coupling',
    (tester) async {
      final tracks = _tracks(1);
      final session = _session(tracks);
      String? renamed;
      await tester.pumpWidget(
        _app(
          session,
          tracks,
          onRenameProject: (title) async => renamed = title,
        ),
      );
      final semantics = tester.ensureSemantics();
      expect(find.bySemanticsLabel('导入音频'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('主音量')), findsAtLeastNWidgets(1));
      expect(find.bySemanticsLabel('播放'), findsAtLeastNWidgets(1));
      expect(find.bySemanticsLabel('静音'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('轨道音量')), findsOneWidget);
      expect(find.bySemanticsLabel('轨道操作'), findsOneWidget);

      await tester.tap(find.byKey(PlayerHeader.menuButtonKey));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('rename-current-project')),
      );
      await tester.pump(const Duration(milliseconds: 500));
      await tester.enterText(find.byType(TextField), '新项目名');
      await tester.tap(find.text('保存'));
      await tester.pump();
      expect(renamed, '新项目名');
      semantics.dispose();
      await _disposeSession(tester, session);
    },
  );

  testWidgets('shows interruption state and delegates per-track opt-out', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final factory = FakeTrackPlayerFactory();
    final session = _session(tracks, factory: factory);
    await session.loadTrack(tracks.single.id, _source(tracks.single));
    await session.playTrack(tracks.single.id);
    await session.beginInterruption(interruptionId: 'widget-interruption');
    ProjectTrackId? keptPaused;
    await tester.pumpWidget(
      _app(
        session,
        tracks,
        onKeepTrackPaused: (track) async => keptPaused = track.id,
      ),
    );

    expect(find.text('中断暂停'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('track-menu-track-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('中断后保持暂停'), findsOneWidget);
    await tester.tap(
      find.byKey(const ValueKey<String>('track-keepPaused-track-1')),
    );
    await tester.pump();
    expect(keptPaused, tracks.single.id);

    await _disposeSession(tester, session);
  });

  testWidgets(
    'master controls expose mixed state, count, volume and commands',
    (tester) async {
      final tracks = _tracks(2);
      final factory = FakeTrackPlayerFactory();
      final session = _session(tracks, factory: factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      await session.playTrack(tracks.first.id);
      await tester.pumpWidget(_app(session, tracks));

      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('混合播放'), findsOneWidget);
      expect(
        find.byKey(const ValueKey<String>('master-volume')),
        findsOneWidget,
      );
      expect(find.bySemanticsLabel(RegExp('主音量')), findsAtLeastNWidgets(1));
      final firstPlayer = factory.created[tracks.first.id]!;
      final pauseCount = firstPlayer.commands
          .where((command) => command.kind == FakePlayerCommandKind.pause)
          .length;
      await tester.tap(
        find.byKey(const ValueKey<String>('aggregate-play-pause')),
      );
      await tester.pump();
      expect(
        firstPlayer.commands
            .where((command) => command.kind == FakePlayerCommandKind.pause)
            .length,
        pauseCount + 1,
      );

      await tester.drag(
        find.byKey(const ValueKey<String>('master-volume')),
        const Offset(-40, 0),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(session.state.masterVolume.value, lessThan(1));

      await _disposeSession(tester, session);
    },
  );

  testWidgets('single-track aggregate play and pause delegate to the session', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final factory = FakeTrackPlayerFactory();
    final session = _session(tracks, factory: factory);
    await session.loadTrack(tracks.single.id, _source(tracks.single));
    final player = factory.created[tracks.single.id]!;
    await tester.pumpWidget(_app(session, tracks));

    await tester.tap(
      find.byKey(const ValueKey<String>('aggregate-play-pause')),
    );
    await tester.pump();
    expect(
      player.commands.any(
        (command) => command.kind == FakePlayerCommandKind.play,
      ),
      isTrue,
    );
    expect(find.text('1 / 1'), findsOneWidget);

    await tester.tap(
      find.byKey(const ValueKey<String>('aggregate-play-pause')),
    );
    await tester.pump();
    expect(
      player.commands.any(
        (command) => command.kind == FakePlayerCommandKind.pause,
      ),
      isTrue,
    );
    expect(find.text('0 / 1'), findsOneWidget);

    await _disposeSession(tester, session);
  });

  testWidgets('shows web session-only capability without durable promise', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final session = _session(tracks);
    var importCalls = 0;
    await tester.pumpWidget(
      _app(
        session,
        tracks,
        capabilities: PlatformCapabilities.webExperimental,
        onImport: () async => importCalls++,
      ),
    );

    expect(find.textContaining('Web 实验模式'), findsOneWidget);
    expect(find.textContaining('不保证重启后恢复'), findsOneWidget);
    expect(find.textContaining('持久化本地导入'), findsNothing);
    await tester.tap(find.byKey(const ValueKey<String>('import-audio')));
    await tester.pump();
    expect(importCalls, 1);

    await _disposeSession(tester, session);
  });

  testWidgets(
    'uses a three-second badge surface rather than a persistent drag handle',
    (tester) async {
      final tracks = _tracks(3);
      final session = _session(tracks);
      final reordered = <List<ProjectTrack>>[];
      await tester.pumpWidget(
        _app(
          session,
          tracks,
          onReorderTracks: (value) async => reordered.add(value),
        ),
      );

      expect(find.byIcon(Icons.drag_handle), findsNothing);
      final reorderStart = tester.getCenter(
        find.byKey(const ValueKey<String>('reorder-surface-track-1')),
      );
      final gesture = await tester.startGesture(reorderStart);
      await tester.pump(const Duration(seconds: 2, milliseconds: 900));
      expect(reordered, isEmpty);
      await tester.pump(const Duration(milliseconds: 100));
      await gesture.up();
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('long-press-reorder-feedback')),
        findsAtLeastNWidgets(1),
      );

      await _disposeSession(tester, session);
    },
  );

  testWidgets('more menu keeps accessible move-down reorder available', (
    tester,
  ) async {
    final tracks = _tracks(2);
    final session = _session(tracks);
    final reordered = <List<ProjectTrack>>[];
    await tester.pumpWidget(
      _app(
        session,
        tracks,
        onReorderTracks: (value) async => reordered.add(value),
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('track-menu-track-1')));
    await tester.pumpAndSettle();
    expect(find.text('下移轨道'), findsOneWidget);
    await tester.tap(find.text('下移轨道'));
    await tester.pump();

    expect(reordered, hasLength(1));
    expect(reordered.single.first.id, tracks[1].id);
    await _disposeSession(tester, session);
  });

  testWidgets('reload, remove and failed-track actions stay delegated', (
    tester,
  ) async {
    final tracks = _tracks(2);
    final session = _session(tracks);
    final reloaded = <ProjectTrack>[];
    final removed = <ProjectTrack>[];
    await tester.pumpWidget(
      _app(
        session,
        tracks,
        onReloadTrack: (track) async => reloaded.add(track),
        onRemoveTrack: (track) async => removed.add(track),
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('track-menu-track-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(
      find.byKey(const ValueKey<String>('track-reload-track-1')),
    );
    await tester.pump();
    expect(reloaded, contains(tracks.first));

    await tester.tap(find.byKey(const ValueKey<String>('track-menu-track-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(
      find.byKey(const ValueKey<String>('track-remove-track-1')).last,
    );
    await tester.pump();
    expect(removed, contains(tracks.first));
    expect(
      find.byKey(const ValueKey<String>('track-card-track-1')),
      findsNothing,
    );
    expect(
      find.byKey(const ValueKey<String>('track-card-track-2')),
      findsOneWidget,
    );

    await _disposeSession(tester, session);
  });

  testWidgets(
    'position updates keep static cards isolated and removal disposes',
    (tester) async {
      final tracks = _tracks(2);
      final factory = FakeTrackPlayerFactory(
        durations: <ProjectTrackId, Duration?>{
          for (final track in tracks) track.id: const Duration(minutes: 1),
        },
      );
      final session = _session(tracks, factory: factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, _source(track));
      }
      final builds = <String, int>{};
      void observe(String region) {
        builds.update(region, (count) => count + 1, ifAbsent: () => 1);
      }

      await tester.pumpWidget(_app(session, tracks, onBuildRegion: observe));
      final beforePosition = Map<String, int>.of(builds);
      final firstPlayer = factory.created[tracks.first.id]!;

      firstPlayer.emit(
        _snapshot(
          tracks.first,
          TrackPlaybackPhase.ready,
          duration: const Duration(minutes: 1),
          position: const Duration(seconds: 1),
        ),
      );
      await tester.pump();
      expect(builds['page'], beforePosition['page']);
      expect(builds['status'], beforePosition['status']);
      expect(
        builds['track-static:track-1'],
        beforePosition['track-static:track-1'],
      );
      expect(
        builds['track-static:track-2'],
        beforePosition['track-static:track-2'],
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(builds['status'], beforePosition['status']);

      firstPlayer.emit(
        _snapshot(
          tracks.first,
          TrackPlaybackPhase.playing,
          duration: const Duration(minutes: 1),
          position: const Duration(seconds: 2),
          playRequested: true,
        ),
      );
      await tester.pump();
      expect(
        builds['track-static:track-1'],
        greaterThan(beforePosition['track-static:track-1']!),
      );
      expect(
        builds['track-static:track-2'],
        beforePosition['track-static:track-2'],
      );
      final volumeUpdate = session.setMasterVolume(Volume(0.5));
      await tester.pump(const Duration(milliseconds: 100));
      await volumeUpdate;
      await tester.pump();
      expect(find.bySemanticsLabel('总进度'), findsNothing);
      expect(
        find.byKey(const ValueKey<String>('aggregate-progress')),
        findsNothing,
      );

      await tester.tap(
        find.byKey(const ValueKey<String>('track-menu-track-1')),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(
        find.byKey(const ValueKey<String>('track-remove-track-1')),
      );
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('track-card-track-1')),
        findsNothing,
      );
      final firstPlayerAfterRemove = firstPlayer.commands.length;
      final firstStaticAfterRemove = builds['track-static:track-1']!;
      firstPlayer.emit(
        _snapshot(
          tracks.first,
          TrackPlaybackPhase.playing,
          duration: const Duration(minutes: 1),
          position: const Duration(seconds: 10),
          playRequested: true,
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(builds['track-static:track-1'], firstStaticAfterRemove);
      expect(firstPlayer.commands.length, firstPlayerAfterRemove);
      expect(firstPlayer.commands.last.kind, FakePlayerCommandKind.dispose);
      expect(
        find.byKey(const ValueKey<String>('track-card-track-2')),
        findsOneWidget,
      );
      expect(factory.created[tracks[1].id]!.snapshot.trackId, tracks[1].id);

      await _disposeSession(tester, session);
    },
  );

  testWidgets('seek drag keeps local preview until drag end commits once', (
    tester,
  ) async {
    final tracks = _tracks(1);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        tracks.single.id: const Duration(minutes: 1),
      },
    );
    final session = _session(tracks, factory: factory);
    await session.loadTrack(tracks.single.id, _source(tracks.single));
    final player = factory.created[tracks.single.id]!;
    await tester.pumpWidget(_app(session, tracks));
    final sliderFinder = find.byKey(
      const ValueKey<String>('track-seek-track-1'),
    );
    final gesture = await tester.startGesture(tester.getCenter(sliderFinder));
    await gesture.moveBy(const Offset(70, 0));
    await tester.pump();
    final preview = tester.widget<Slider>(sliderFinder).value;
    player.emit(
      _snapshot(
        tracks.single,
        TrackPlaybackPhase.ready,
        duration: const Duration(minutes: 1),
        position: const Duration(seconds: 1),
      ),
    );
    await tester.pump();
    expect(tester.widget<Slider>(sliderFinder).value, closeTo(preview, 0.001));
    await gesture.up();
    await tester.pump();
    final seeks = player.commands.where(
      (command) => command.kind == FakePlayerCommandKind.seek,
    );
    expect(seeks, hasLength(1));
    expect(seeks.single.position, isNot(Duration.zero));

    await _disposeSession(tester, session);
  });

  testWidgets(
    'cleanup confirmation displays candidates and honors cancellation',
    (tester) async {
      final importer = _RecordingImporter(summary: _unusedSummary());
      final database = db.AppDatabase(NativeDatabase.memory());
      final bootstrap = AppBootstrap(
        database: database,
        playerFactory: FakeTrackPlayerFactory(),
        audioSessionCoordinator: null,
        mediaImporterFactory: (_) async => importer,
      );
      await tester.pumpWidget(LayeredAudioApp(bootstrap: bootstrap));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(PlayerHeader.menuButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('cleanup-unused-media')),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('发现 1 个未引用媒体'), findsOneWidget);
      expect(find.textContaining('128 B'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(importer.cleanCalls, 0);

      await tester.tap(find.byKey(PlayerHeader.menuButtonKey));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const ValueKey<String>('cleanup-unused-media')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('确认删除'));
      await tester.pumpAndSettle();
      expect(importer.cleanCalls, 1);
      expect(importer.lastConfirmed, isTrue);
      expect(
        importer.lastAssetIds,
        contains(importer.summary.assets.single.id),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await bootstrap.dispose();
    },
  );

  testWidgets(
    'import failure is surfaced through the existing app feedback path',
    (tester) async {
      final importer = _RecordingImporter(
        importResult: ImportBatchResult(
          items: <ImportItemResult>[
            ImportItemResult(
              fileName: 'missing.mp3',
              failure: AudioFileMissing(),
            ),
          ],
        ),
      );
      final database = db.AppDatabase(NativeDatabase.memory());
      final bootstrap = AppBootstrap(
        database: database,
        playerFactory: FakeTrackPlayerFactory(),
        audioSessionCoordinator: null,
        mediaImporterFactory: (_) async => importer,
      );
      await tester.pumpWidget(LayeredAudioApp(bootstrap: bootstrap));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey<String>('import-audio')));
      await tester.pumpAndSettle();
      expect(find.text('找不到应用管理的音频文件'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await bootstrap.dispose();
    },
  );
}

MaterialApp _app(
  MixSessionController session,
  List<ProjectTrack> tracks, {
  PlatformCapabilities capabilities = PlatformCapabilities.native,
  Map<MediaAssetId, MediaAsset> assets = const <MediaAssetId, MediaAsset>{},
  Future<void> Function(String title)? onRenameProject,
  Future<void> Function()? onImport,
  Future<void> Function(ProjectTrack track)? onRemoveTrack,
  Future<void> Function(ProjectTrack track)? onReloadTrack,
  Future<void> Function(ProjectTrack track)? onKeepTrackPaused,
  Future<void> Function(List<ProjectTrack> tracks)? onReorderTracks,
  Future<void> Function()? onCleanupUnusedMedia,
  void Function(String region)? onBuildRegion,
  double? width,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final page = CurrentProjectPlayerPage(
    session: session,
    project: _project(tracks),
    tracks: tracks,
    capabilities: capabilities,
    assets: assets.isEmpty ? _assetsFor(tracks) : assets,
    onRenameProject: onRenameProject,
    onImport: onImport ?? () async {},
    onRemoveTrack: onRemoveTrack,
    onReloadTrack: onReloadTrack,
    onKeepTrackPaused: onKeepTrackPaused,
    onReorderTracks: onReorderTracks,
    onCleanupUnusedMedia: onCleanupUnusedMedia,
    onBuildRegion: onBuildRegion,
  );
  return MaterialApp(
    theme: AppTheme.dark(),
    home: width == null
        ? page
        : _SizedViewport(width: width, textScaler: textScaler, child: page),
  );
}

final class _SizedViewport extends StatelessWidget {
  const _SizedViewport({
    required this.width,
    required this.textScaler,
    required this.child,
  });

  final double width;
  final TextScaler textScaler;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const height = 900.0;
    return OverflowBox(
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
          ),
          child: child,
        ),
      ),
    );
  }
}

MixSessionController _session(
  List<ProjectTrack> tracks, {
  FakeTrackPlayerFactory? factory,
}) {
  return MixSessionController(
    project: _project(tracks),
    tracks: tracks,
    playerFactory: factory ?? FakeTrackPlayerFactory(),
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

Map<MediaAssetId, MediaAsset> _assetsFor(List<ProjectTrack> tracks) {
  return <MediaAssetId, MediaAsset>{
    for (final track in tracks)
      track.mediaAssetId: MediaAsset(
        id: track.mediaAssetId,
        managedLocator: '/managed/${track.id.value}.wav',
        originalName: '${track.id.value}_low_pulse.wav',
        extension: 'wav',
        byteSize: 1,
        importedAt: DateTime.utc(2026, 1, 1),
      ),
  };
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

PlayableSource _source(ProjectTrack track) {
  return LocalPlayableSource(
    assetId: track.mediaAssetId,
    locator: '/managed/${track.id.value}.mp3',
  );
}

TrackPlaybackSnapshot _snapshot(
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

Future<void> _disposeSession(
  WidgetTester tester,
  MixSessionController session,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.runAsync(
    () => session.dispose().timeout(const Duration(seconds: 1)),
  );
}

UnusedMediaSummary _unusedSummary() {
  return UnusedMediaSummary(
    assets: <MediaAsset>[
      MediaAsset(
        id: MediaAssetId.parse('unused-asset'),
        managedLocator: '/managed/unused.mp3',
        originalName: 'unused.mp3',
        extension: 'mp3',
        byteSize: 128,
        importedAt: DateTime.utc(2026, 1, 1),
      ),
    ],
    totalBytes: 128,
  );
}

final class _RecordingImporter implements AppMediaImporter {
  _RecordingImporter({
    UnusedMediaSummary? summary,
    ImportBatchResult? importResult,
  }) : summary = summary ?? _unusedSummary(),
       importResult =
           importResult ?? ImportBatchResult(items: const <ImportItemResult>[]);

  final UnusedMediaSummary summary;

  final ImportBatchResult importResult;

  int cleanCalls = 0;
  bool? lastConfirmed;
  List<MediaAssetId> lastAssetIds = const <MediaAssetId>[];

  @override
  Future<ImportBatchResult> importIntoProject({
    required ProjectId projectId,
    ImportCancellationToken? cancellationToken,
    ImportProgressCallback? onProgress,
  }) async {
    return importResult;
  }

  @override
  Future<UnusedMediaSummary> findUnusedMedia() async => summary;

  @override
  Future<MediaCleanupBatchResult> cleanUnusedMedia({
    required Iterable<MediaAssetId> assetIds,
    required bool confirmed,
  }) async {
    cleanCalls++;
    lastConfirmed = confirmed;
    lastAssetIds = List<MediaAssetId>.of(assetIds);
    return MediaCleanupBatchResult(
      items: summary.assets
          .map(
            (asset) => MediaCleanupItemResult(assetId: asset.id, cleaned: true),
          )
          .toList(growable: false),
      confirmed: confirmed,
    );
  }
}
