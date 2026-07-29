import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/app/theme/app_colors.dart';
import 'package:layered_audio/app/theme/app_theme.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_card.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/track_number_badge.dart';

void main() {
  testWidgets('uses a compact custom dark surface and exact filename slot', (
    tester,
  ) async {
    const filename = 'voice_track_(final)_v2_48kHz_24bit.wav';
    await tester.pumpWidget(
      _app(
        TrackCard(
          trackId: 'track-a',
          order: 0,
          originalFilename: filename,
          visualState: TrackCardVisualState.normal,
          filename: const Text(filename),
          progress: const Text('progress slot'),
          transport: const Text('transport slot'),
          volume: const Text('volume slot'),
        ),
      ),
    );

    expect(find.text(filename), findsOneWidget);
    expect(find.text('WAV'), findsNothing);
    expect(find.byType(Card), findsNothing);
    expect(
      find.byKey(const ValueKey<String>('track-card-track-a')),
      findsOneWidget,
    );
    expect(find.text('progress slot'), findsOneWidget);
    expect(find.text('transport slot'), findsOneWidget);
    expect(find.text('volume slot'), findsOneWidget);

    final decorated = tester.widget<DecoratedBox>(
      find.byKey(const ValueKey<String>('track-card-track-a')),
    );
    final decoration = decorated.decoration as BoxDecoration;
    expect(decoration.color, AppColors.surfaceElevated);
    expect(decoration.border, isNotNull);
  });

  testWidgets('cycles badge palette and exposes failure beyond color', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _app(
        const Row(
          children: <Widget>[
            TrackNumberBadge(order: 0),
            TrackNumberBadge(order: 1),
            TrackNumberBadge(order: 2),
            TrackNumberBadge(order: 3),
            TrackNumberBadge(order: 4, state: TrackCardVisualState.failed),
            TrackNumberBadge(order: 5, state: TrackCardVisualState.disabled),
          ],
        ),
      ),
    );

    for (var index = 1; index <= 6; index++) {
      expect(
        find.byKey(ValueKey<String>('track-number-badge-$index')),
        findsOneWidget,
      );
    }
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(
      tester
          .getSemantics(
            find.byKey(const ValueKey<String>('track-number-badge-5')),
          )
          .label,
      contains('播放失败'),
    );
    semantics.dispose();
  });

  testWidgets('retains all supplied secondary actions in the bounded menu', (
    tester,
  ) async {
    final invoked = <String>[];
    await tester.pumpWidget(
      _app(
        TrackCard(
          trackId: 'track-b',
          order: 1,
          originalFilename: 'track_01_low_pulse.wav',
          visualState: TrackCardVisualState.playing,
          filename: const Text('track_01_low_pulse.wav'),
          onReload: () => invoked.add('reload'),
          onRemove: () => invoked.add('remove'),
          onKeepPaused: () => invoked.add('keep-paused'),
          onShowDiagnostics: () => invoked.add('diagnostics'),
          onReorder: () => invoked.add('reorder'),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey<String>('track-menu-track-b')));
    await tester.pumpAndSettle();
    for (final action in <String>[
      '重新加载',
      '中断后保持暂停',
      '查看诊断信息',
      '重新排序',
      '移除轨道',
    ]) {
      expect(find.text(action), findsOneWidget);
    }

    await tester.tap(find.text('查看诊断信息'));
    await tester.pump();
    expect(invoked, <String>['diagnostics']);
  });

  testWidgets('reports stable card-region rebuild names only when supplied', (
    tester,
  ) async {
    final regions = <String>[];
    await tester.pumpWidget(
      _app(
        TrackCard(
          trackId: 'track-region',
          order: 0,
          originalFilename: 'track.wav',
          visualState: TrackCardVisualState.normal,
          filename: const Text('track.wav'),
          onBuildRegion: regions.add,
        ),
      ),
    );

    expect(
      regions,
      containsAll(<String>[
        'card:track-region',
        'header:track-region',
        'badge:track-region',
        'more:track-region',
      ]),
    );
  });
}

Widget _app(Widget child) {
  return MaterialApp(
    theme: AppTheme.dark(),
    home: Scaffold(body: Center(child: child)),
  );
}
