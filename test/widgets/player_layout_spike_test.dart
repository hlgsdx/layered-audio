import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/mix_session/application/mix_session_controller.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_layout_spike.dart';

void main() {
  testWidgets(
    'uses one stretched hierarchy at narrow, mobile, tablet and desktop widths',
    (tester) async {
      final factory = FakeTrackPlayerFactory();
      final session = _session(factory);
      final layoutKey = GlobalKey<PlayerLayoutSpikeState>();

      const widths = <double>[320, 375, 390, 768, 834, 1440];
      double? narrowProgressWidth;
      double? wideProgressWidth;
      for (final width in widths) {
        await tester.pumpWidget(
          _layoutApp(
            width: width,
            height: 900,
            layoutKey: layoutKey,
            session: session,
          ),
        );
        await tester.pump();

        expect(
          find.byKey(const ValueKey<String>('layout-spike-scaffold')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-safe-area')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-player-column')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-player-header')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-project-status')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-track-list')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-master-dock')),
          findsOneWidget,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-sidebar')),
          findsNothing,
        );
        expect(
          find.byKey(const ValueKey<String>('layout-spike-split-view')),
          findsNothing,
        );

        final listRect = tester.getRect(
          find.byKey(const ValueKey<String>('layout-spike-track-list')),
        );
        final dockRect = tester.getRect(
          find.byKey(const ValueKey<String>('layout-spike-master-dock')),
        );
        expect(listRect.bottom, lessThanOrEqualTo(dockRect.top));

        final progressRect = tester.getRect(
          find.byKey(const ValueKey<String>('layout-spike-progress-1')),
        );
        final volumeRect = tester.getRect(
          find.byKey(const ValueKey<String>('layout-spike-volume-1')),
        );
        expect(progressRect.width, greaterThan(0));
        expect(volumeRect.width, greaterThan(0));
        if (width == 320) {
          narrowProgressWidth = progressRect.width;
        }
        if (width == 1440) {
          wideProgressWidth = progressRect.width;
          expect(progressRect.width, greaterThan(1000));
          expect(volumeRect.width, greaterThan(1000));
        }
      }
      expect(wideProgressWidth, greaterThan(narrowProgressWidth!));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => session.dispose().timeout(const Duration(seconds: 1)),
      );
    },
  );

  testWidgets('keeps essential controls usable at 320px with enlarged text', (
    tester,
  ) async {
    final session = _session(FakeTrackPlayerFactory());
    final layoutKey = GlobalKey<PlayerLayoutSpikeState>();

    await tester.pumpWidget(
      _layoutApp(
        width: 320,
        height: 1100,
        textScaler: TextScaler.linear(2.0),
        layoutKey: layoutKey,
        session: session,
      ),
    );
    await tester.pump();

    final progress = tester.getRect(
      find.byKey(const ValueKey<String>('layout-spike-progress-1')),
    );
    final volume = tester.getRect(
      find.byKey(const ValueKey<String>('layout-spike-volume-1')),
    );
    final dock = tester.getRect(
      find.byKey(const ValueKey<String>('layout-spike-master-dock')),
    );
    final list = tester.getRect(
      find.byKey(const ValueKey<String>('layout-spike-track-list')),
    );
    expect(progress.left, greaterThanOrEqualTo(0));
    expect(progress.right, lessThanOrEqualTo(320));
    expect(volume.left, greaterThanOrEqualTo(0));
    expect(volume.right, lessThanOrEqualTo(320));
    expect(list.bottom, lessThanOrEqualTo(dock.top));
    expect(dock.left, greaterThanOrEqualTo(0));
    expect(dock.right, lessThanOrEqualTo(320));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(
      () => session.dispose().timeout(const Duration(seconds: 1)),
    );
  });

  testWidgets(
    'resize preserves the injected session identity and slider state',
    (tester) async {
      final factory = FakeTrackPlayerFactory();
      final session = _session(factory);
      final layoutKey = GlobalKey<PlayerLayoutSpikeState>();

      await tester.pumpWidget(
        _layoutApp(
          width: 390,
          height: 844,
          layoutKey: layoutKey,
          session: session,
        ),
      );
      await tester.pump();

      final sessionIdentity = layoutKey.currentState!.debugSessionIdentity;
      final playerCount = factory.createdInstances.length;
      await tester.drag(
        find.byKey(const ValueKey<String>('layout-spike-master-volume')),
        const Offset(40, 0),
      );
      await tester.pump();
      final volume = layoutKey.currentState!.debugMasterVolume;

      await tester.pumpWidget(
        _layoutApp(
          width: 1440,
          height: 900,
          layoutKey: layoutKey,
          session: session,
        ),
      );
      await tester.pump();
      expect(layoutKey.currentState!.debugSessionIdentity, sessionIdentity);
      expect(factory.createdInstances, hasLength(playerCount));
      expect(layoutKey.currentState!.debugMasterVolume, closeTo(volume, 0.001));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(
        () => session.dispose().timeout(const Duration(seconds: 1)),
      );
    },
  );
}

Widget _layoutApp({
  required double width,
  required double height,
  required GlobalKey<PlayerLayoutSpikeState> layoutKey,
  required MixSessionController session,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  return MaterialApp(
    home: Scaffold(
      body: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: width,
        maxWidth: width,
        minHeight: 600,
        maxHeight: 600,
        child: SizedBox(
          width: width,
          height: 600,
          child: MediaQuery(
            data: MediaQueryData(
              size: Size(width, 600),
              textScaler: textScaler,
            ),
            child: PlayerLayoutSpike(
              key: layoutKey,
              sessionIdentity: session,
              trackCount: 4,
              playingCount: 3,
              constraintSize: Size(width, 600),
            ),
          ),
        ),
      ),
    ),
  );
}

MixSessionController _session(FakeTrackPlayerFactory factory) {
  final tracks = List<ProjectTrack>.generate(
    4,
    (index) => ProjectTrack(
      id: ProjectTrackId.parse('layout-track-${index + 1}'),
      projectId: ProjectId.parse('layout-project'),
      mediaAssetId: MediaAssetId.parse('layout-asset-${index + 1}'),
      title: 'Layout track ${index + 1}',
      order: index,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    ),
  );
  return MixSessionController(
    project: MixProject(
      id: ProjectId.parse('layout-project'),
      title: 'Layout spike',
      trackIds: tracks.map((track) => track.id),
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
      lastOpenedAt: DateTime.utc(2026, 1, 1),
    ),
    tracks: tracks,
    playerFactory: factory,
  );
}
