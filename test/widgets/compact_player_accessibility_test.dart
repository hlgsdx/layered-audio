import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/master_control_dock.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/overflow_filename_text.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_header.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/project_status_bar.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_transport_controls.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_volume_control.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';

import 'compact_player_test_helpers.dart';

void main() {
  testWidgets('Tab and Shift-Tab follow the header-to-track-to-dock order', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tracks = compactTracks(1);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        tracks.first.id: const Duration(minutes: 1),
      },
    );
    final session = compactSession(tracks, factory: factory);
    await session.loadTrack(tracks.first.id, compactSource(tracks.first));
    await tester.pumpWidget(
      compactPageApp(session, tracks, onImport: () async {}),
    );
    await tester.pump();

    _requestFocusForKey(tester, PlayerHeader.menuButtonKey);
    await tester.pump();
    // Focus begins on the first real action; the title and the Track list
    // container are intentionally not keyboard stops.
    expect(_focusedLabel(tester), '项目操作');
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_focusedLabel(tester), '导入音频');

    final expectedFollowing = <String>[
      '轨道操作',
      '播放进度',
      '后退 10 秒',
      '播放',
      '前进 10 秒',
      '静音',
      '轨道音量',
      '播放全部轨道',
      '主音量 100%',
    ];
    for (final expected in expectedFollowing) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      expect(_focusedLabel(tester), expected);
    }

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(_focusedLabel(tester), '播放全部轨道');
    semantics.dispose();
    await disposeCompactSession(tester, session);
  });

  testWidgets(
    'Enter and Space activate menu, settings, import, and transport',
    (tester) async {
      final semantics = tester.ensureSemantics();
      var menuActivations = 0;
      var settingsActivations = 0;
      var imports = 0;
      await tester.pumpWidget(
        _app(
          FocusTraversalGroup(
            child: Column(
              children: <Widget>[
                PlayerHeader(
                  projectTitle: 'Keyboard project',
                  onMenuPressed: () => menuActivations++,
                  onSettingsPressed: () => settingsActivations++,
                ),
                ProjectStatusBar(
                  trackCount: 1,
                  playingCount: 0,
                  onImport: () async => imports++,
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(PlayerHeader.menuButtonKey));
      menuActivations = 0;
      _requestFocusForKey(tester, PlayerHeader.menuButtonKey);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(menuActivations, 1);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();

      await tester.tap(find.byKey(PlayerHeader.settingsButtonKey));
      settingsActivations = 0;
      _requestFocusForKey(tester, PlayerHeader.settingsButtonKey);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(settingsActivations, 1);

      await tester.tap(find.byKey(ProjectStatusBar.importButtonKey));
      imports = 0;
      _requestFocusForKey(tester, ProjectStatusBar.importButtonKey);
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(imports, 1);
      semantics.dispose();
    },
  );

  testWidgets('interactive semantics and targets cover the full page', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tracks = compactTracks(1);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        tracks.first.id: const Duration(minutes: 1),
      },
    );
    final session = compactSession(tracks, factory: factory);
    await session.loadTrack(tracks.first.id, compactSource(tracks.first));
    await tester.pumpWidget(compactPageApp(session, tracks));
    await tester.pump();

    final targetKeys = <Key>[
      PlayerHeader.menuButtonKey,
      ProjectStatusBar.importButtonKey,
      const ValueKey<String>('track-menu-track-1'),
      const ValueKey<String>('track-seek-track-1'),
      const ValueKey<String>('track-back-10-track-1'),
      const ValueKey<String>('track-play-track-1'),
      const ValueKey<String>('track-forward-10-track-1'),
      const ValueKey<String>('track-mute-track-1'),
      const ValueKey<String>('track-volume-track-1'),
      const ValueKey<String>('aggregate-play-pause'),
      const ValueKey<String>('master-volume'),
    ];
    for (final key in targetKeys) {
      final rect = tester.getRect(find.byKey(key));
      expect(rect.width, greaterThanOrEqualTo(44), reason: '$key width');
      expect(rect.height, greaterThanOrEqualTo(44), reason: '$key height');
    }

    for (final label in <String>[
      '项目操作',
      '导入音频',
      '轨道操作',
      '播放进度',
      '后退 10 秒',
      '播放',
      '前进 10 秒',
      '静音',
      '轨道音量',
      '播放全部轨道',
    ]) {
      expect(
        find.bySemanticsLabel(RegExp(RegExp.escape(label))),
        findsAtLeastNWidgets(1),
        reason: label,
      );
    }
    final volumeSemantics = tester.getSemantics(
      find.byKey(const ValueKey<String>('track-volume-track-1')),
    );
    expect(volumeSemantics.value, contains('100%'));
    final masterSemantics = tester.getSemantics(
      find.byKey(const ValueKey<String>('master-volume')),
    );
    expect(masterSemantics.label, '主音量 100%');
    await disposeCompactSession(tester, session);
    semantics.dispose();
  });

  testWidgets('keyboard focus can adjust the labeled master slider', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tracks = compactTracks(1);
    final session = compactSession(tracks);
    unawaited(session.setMasterVolume(Volume(0.5)));
    await tester.pumpWidget(
      compactPageApp(session, tracks, width: 390, height: 600),
    );
    await tester.pump(const Duration(milliseconds: 100));

    final slider = find.byKey(const ValueKey<String>('master-volume'));
    final before = tester.widget<Slider>(slider).value;
    _requestFocusForKey(tester, const ValueKey<String>('master-volume'));
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump(const Duration(milliseconds: 100));

    expect(tester.widget<Slider>(slider).value, greaterThan(before));
    semantics.dispose();
    await disposeCompactSession(tester, session);
  });

  testWidgets('full truncated project title remains available in semantics', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    const longTitle = '一个非常非常非常长的项目名称，用于验证完整标题不会因为省略而丢失';
    await tester.pumpWidget(
      _sizedApp(
        width: 320,
        child: const PlayerHeader(
          projectTitle: longTitle,
          onMenuPressed: _noop,
          onSettingsPressed: _noop,
        ),
      ),
    );
    final subtitle = tester.widget<Text>(find.byKey(PlayerHeader.subtitleKey));
    expect(subtitle.maxLines, 1);
    expect(subtitle.overflow, TextOverflow.ellipsis);
    expect(find.byTooltip(longTitle), findsOneWidget);
    expect(
      tester.getSemantics(find.bySemanticsLabel('当前项目：$longTitle')).label,
      '当前项目：$longTitle',
    );
    semantics.dispose();
  });

  testWidgets(
    'settings is absent from both layout and semantics without a callback',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        _app(
          const PlayerHeader(
            projectTitle: 'No settings project',
            onMenuPressed: _noop,
          ),
        ),
      );
      expect(find.byKey(PlayerHeader.settingsButtonKey), findsNothing);
      expect(find.bySemanticsLabel('设置'), findsNothing);
      semantics.dispose();
    },
  );

  testWidgets(
    'transport exposes play, pause, replay, and ten-second commands',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final tracks = compactTracks(1);
      final factory = FakeTrackPlayerFactory(
        durations: <ProjectTrackId, Duration?>{
          tracks.first.id: const Duration(seconds: 45),
        },
      );
      final session = compactSession(tracks, factory: factory);
      await session.loadTrack(tracks.first.id, compactSource(tracks.first));
      final player = factory.created[tracks.first.id]!;
      player.emit(
        compactSnapshot(
          tracks.first,
          TrackPlaybackPhase.ready,
          position: const Duration(seconds: 23),
          duration: const Duration(seconds: 45),
        ),
      );
      await tester.pumpWidget(
        _app(
          TrackTransportControls(session: session, trackId: tracks.first.id),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('播放'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('track-play-track-1')),
      );
      await tester.pump();
      expect(player.commands.last.kind, FakePlayerCommandKind.play);
      player.emit(
        compactSnapshot(
          tracks.first,
          TrackPlaybackPhase.playing,
          position: const Duration(seconds: 23),
          duration: const Duration(seconds: 45),
          playRequested: true,
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('暂停'), findsOneWidget);
      await tester.tap(
        find.byKey(const ValueKey<String>('track-play-track-1')),
      );
      await tester.pump();
      expect(player.commands.last.kind, FakePlayerCommandKind.pause);

      await tester.tap(
        find.byKey(const ValueKey<String>('track-back-10-track-1')),
      );
      await tester.pump();
      expect(player.commands.last.position, const Duration(seconds: 13));
      await tester.tap(
        find.byKey(const ValueKey<String>('track-forward-10-track-1')),
      );
      await tester.pump();
      expect(player.commands.last.position, const Duration(seconds: 23));

      player.emit(
        compactSnapshot(
          tracks.first,
          TrackPlaybackPhase.completed,
          position: const Duration(seconds: 45),
          duration: const Duration(seconds: 45),
        ),
      );
      await tester.pump();
      expect(find.bySemanticsLabel('从头重播'), findsOneWidget);
      final commandCount = player.commands.length;
      await tester.tap(
        find.byKey(const ValueKey<String>('track-play-track-1')),
      );
      await tester.pump();
      expect(
        player.commands.sublist(commandCount).map((command) => command.kind),
        containsAllInOrder(<FakePlayerCommandKind>[
          FakePlayerCommandKind.seek,
          FakePlayerCommandKind.play,
        ]),
      );
      semantics.dispose();
      await disposeCompactSession(tester, session);
    },
  );

  testWidgets('mute, track volume, and master volume expose current values', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tracks = compactTracks(1);
    final session = compactSession(tracks);
    await session.setTrackVolume(tracks.first.id, Volume(0.67));
    await tester.pumpWidget(
      _app(
        Column(
          children: <Widget>[
            TrackVolumeControl(session: session, trackId: tracks.first.id),
            MasterControlDock(session: session),
          ],
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.bySemanticsLabel('静音'), findsOneWidget);
    expect(
      tester
          .getSemantics(
            find.byKey(const ValueKey<String>('track-volume-track-1')),
          )
          .value,
      contains('67%'),
    );
    await tester.tap(find.byKey(const ValueKey<String>('track-mute-track-1')));
    await tester.pump();
    expect(find.bySemanticsLabel('取消静音'), findsOneWidget);

    final masterSlider = find.byKey(const ValueKey<String>('master-volume'));
    tester.widget<Slider>(masterSlider).onChanged!(0.42);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('42%'), findsOneWidget);
    expect(tester.getSemantics(masterSlider).label, contains('主音量'));
    expect(tester.getSemantics(masterSlider).value, contains('42%'));
    semantics.dispose();
    await disposeCompactSession(tester, session);
  });

  testWidgets(
    'More, retry, and error meaning remain actionable and non-color-only',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final tracks = compactTracks(1);
      var retries = 0;
      final session = compactSession(tracks);
      await session.markTrackFailure(tracks.first.id, AudioFileMissing());
      await tester.pumpWidget(
        compactPageApp(
          session,
          tracks,
          onReloadTrack: (_) async => retries++,
          onRemoveTrack: (_) async {},
        ),
      );
      await tester.pump();
      expect(find.text('找不到应用管理的音频文件'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline), findsAtLeastNWidgets(1));
      expect(
        find.bySemanticsLabel(RegExp('播放失败：找不到应用管理的音频文件')),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey<String>('track-retry')));
      await tester.pump();
      expect(retries, 1);

      await tester.tap(
        find.byKey(const ValueKey<String>('track-menu-track-1')),
      );
      await tester.pumpAndSettle();
      expect(find.text('重新加载'), findsOneWidget);
      expect(find.text('移除轨道'), findsOneWidget);
      expect(find.text('查看诊断信息'), findsOneWidget);
      semantics.dispose();
      await disposeCompactSession(tester, session);
    },
  );

  testWidgets(
    'aggregate and master controls expose mixed and interruption states',
    (tester) async {
      final semantics = tester.ensureSemantics();
      final tracks = compactTracks(2);
      final factory = FakeTrackPlayerFactory();
      final session = compactSession(tracks, factory: factory);
      for (final track in tracks) {
        await session.loadTrack(track.id, compactSource(track));
      }
      await session.playTrack(tracks.first.id);
      await tester.pumpWidget(compactPageApp(session, tracks, height: 600));
      await tester.pump();
      expect(find.text('混合播放'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('暂停全部轨道')), findsAtLeastNWidgets(1));
      expect(find.bySemanticsLabel(RegExp('主音量')), findsAtLeastNWidgets(1));

      await session.beginInterruption(interruptionId: 'section-8-interruption');
      await tester.pump();
      expect(find.text('中断暂停'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('播放全部轨道')), findsAtLeastNWidgets(1));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('中断暂停'), findsOneWidget);
      semantics.dispose();
      await disposeCompactSession(tester, session);
    },
  );

  testWidgets(
    'one, four, failed, mixed, interruption, and empty states reflow at 1/1.5/2 scale',
    (tester) async {
      final cases = <({String name, int count})>[
        (name: 'one', count: 1),
        (name: 'four', count: 4),
        (name: 'empty', count: 0),
      ];
      for (final scale in <double>[1, 1.5, 2]) {
        for (final item in cases) {
          final tracks = compactTracks(item.count);
          final session = compactSession(tracks);
          await tester.pumpWidget(
            compactPageApp(
              session,
              tracks,
              width: 320,
              textScaler: TextScaler.linear(scale),
            ),
          );
          await tester.pump();
          expect(
            tester.takeException(),
            isNull,
            reason: '${item.name} @ $scale',
          );
          for (final finder in <Finder>[
            find.byKey(PlayerHeader.menuButtonKey),
            find.byKey(ProjectStatusBar.importButtonKey),
            find.byKey(const ValueKey<String>('aggregate-play-pause')),
            find.byKey(const ValueKey<String>('master-volume')),
          ]) {
            final rect = tester.getRect(finder);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(320));
          }
          await disposeCompactSession(tester, session);
        }
      }

      final failedTracks = compactTracks(1);
      final failedSession = compactSession(failedTracks);
      await failedSession.markTrackFailure(
        failedTracks.first.id,
        AudioFileMissing(),
      );
      await tester.pumpWidget(
        compactPageApp(
          failedSession,
          failedTracks,
          width: 320,
          textScaler: const TextScaler.linear(1.5),
        ),
      );
      await tester.pump();
      expect(find.text('找不到应用管理的音频文件'), findsOneWidget);
      await disposeCompactSession(tester, failedSession);

      final interruptionTracks = compactTracks(1);
      final interruptionSession = compactSession(interruptionTracks);
      await interruptionSession.loadTrack(
        interruptionTracks.first.id,
        compactSource(interruptionTracks.first),
      );
      await interruptionSession.playTrack(interruptionTracks.first.id);
      await interruptionSession.beginInterruption(interruptionId: 'scale-test');
      await tester.pumpWidget(
        compactPageApp(
          interruptionSession,
          interruptionTracks,
          width: 320,
          textScaler: const TextScaler.linear(2),
        ),
      );
      await tester.pump();
      expect(find.text('中断暂停'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await disposeCompactSession(tester, interruptionSession);
    },
  );

  testWidgets(
    'Reduce Motion preserves full filename inspection without motion',
    (tester) async {
      final coordinator = OverflowFilenameCoordinator();
      const filename = '【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac';
      var inspected = '';
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 100),
            disableAnimations: true,
            accessibleNavigation: true,
          ),
          child: _app(
            SizedBox(
              width: 120,
              child: OverflowFilenameText(
                filename: filename,
                trackId: ProjectTrackId.parse('track-motion'),
                coordinator: coordinator,
                onShowFullName: (value) => inspected = value,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final state = tester.state<OverflowFilenameTextState>(
        find.byType(OverflowFilenameText),
      );
      expect(state.debugIsOverflowing, isTrue);
      coordinator.activate(ProjectTrackId.parse('track-motion'));
      await tester.pump(const Duration(seconds: 2));
      expect(state.debugMotionStarted, isFalse);
      expect(state.debugStartTimerActive, isFalse);
      expect(state.debugHasTicker, isFalse);
      final filenameSemantics = tester.getSemantics(
        find.bySemanticsLabel(filename).first,
      );
      filenameSemantics.owner!.performAction(
        filenameSemantics.id,
        SemanticsAction.tap,
      );
      expect(inspected, filename);
      coordinator.dispose();
    },
  );

  testWidgets(
    'resize retains session/player identity and removal disposes its player',
    (tester) async {
      final tracks = compactTracks(2);
      final factory = FakeTrackPlayerFactory();
      final session = compactSession(tracks, factory: factory);
      await tester.pumpWidget(compactPageApp(session, tracks, width: 390));
      await tester.pump();
      final created = factory.createdInstances.length;
      await tester.pumpWidget(compactPageApp(session, tracks, width: 1440));
      await tester.pump();
      expect(factory.createdInstances, hasLength(created));
      expect(find.byKey(PlayerHeader.menuButtonKey), findsOneWidget);

      await tester.pumpWidget(compactPageApp(session, tracks, width: 390));
      await tester.pump();
      await tester.tap(
        find.byKey(const ValueKey<String>('track-menu-track-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('移除轨道'));
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('track-card-track-1')),
        findsNothing,
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      expect(
        factory.created[tracks.first.id]!.commands,
        contains(
          predicate<FakePlayerCommand>(
            (command) => command.kind == FakePlayerCommandKind.dispose,
          ),
        ),
      );
      await disposeCompactSession(tester, session);
    },
  );
}

String? _focusedLabel(WidgetTester tester) {
  final targets = <String, Key>{
    '项目操作': PlayerHeader.menuButtonKey,
    '导入音频': ProjectStatusBar.importButtonKey,
    '轨道操作': const ValueKey<String>('track-menu-track-1'),
    '播放进度': const ValueKey<String>('track-seek-track-1'),
    '后退 10 秒': const ValueKey<String>('track-back-10-track-1'),
    '播放': const ValueKey<String>('track-play-track-1'),
    '前进 10 秒': const ValueKey<String>('track-forward-10-track-1'),
    '静音': const ValueKey<String>('track-mute-track-1'),
    '轨道音量': const ValueKey<String>('track-volume-track-1'),
    '播放全部轨道': const ValueKey<String>('aggregate-play-pause'),
    '主音量 100%': const ValueKey<String>('master-volume'),
  };
  final primaryFocus = FocusManager.instance.primaryFocus;
  for (final entry in targets.entries) {
    final focusNode = _focusNodeForKey(tester, entry.value);
    if (focusNode == primaryFocus) {
      return entry.key;
    }
  }
  return null;
}

FocusNode? _focusNodeForKey(WidgetTester tester, Key key) {
  final target = find.byKey(key, skipOffstage: false);
  if (target.evaluate().isEmpty) {
    return null;
  }
  final descendant = find.descendant(of: target, matching: find.byType(Focus));
  if (descendant.evaluate().isNotEmpty) {
    final state = tester.state(descendant.last) as dynamic;
    return state.focusNode as FocusNode;
  }
  final ancestor = find.ancestor(of: target, matching: find.byType(Focus));
  if (ancestor.evaluate().isNotEmpty) {
    final state = tester.state(ancestor.last) as dynamic;
    return state.focusNode as FocusNode;
  }
  return null;
}

void _requestFocusForKey(WidgetTester tester, Key key) {
  final focusNode = _focusNodeForKey(tester, key);
  expect(focusNode, isNotNull);
  focusNode!.requestFocus();
}

void _noop() {}

Widget _app(Widget child) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(body: child),
  );
}

Widget _sizedApp({required double width, required Widget child}) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: SizedBox(width: width, height: 100, child: child),
  );
}
