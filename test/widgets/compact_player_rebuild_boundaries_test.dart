import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/fakes/fake_track_player.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/player_shell.dart';

import 'compact_player_test_helpers.dart';

void main() {
  testWidgets('position ticks rebuild only the matching progress region', (
    tester,
  ) async {
    final tracks = compactTracks(2);
    final factory = FakeTrackPlayerFactory(
      durations: <ProjectTrackId, Duration?>{
        tracks[0].id: const Duration(seconds: 60),
        tracks[1].id: const Duration(seconds: 60),
      },
    );
    final session = compactSession(tracks, factory: factory);
    for (final track in tracks) {
      await session.loadTrack(track.id, compactSource(track));
    }
    final builds = <String, int>{};
    await tester.pumpWidget(
      compactPageApp(
        session,
        tracks,
        onBuildRegion: (region) {
          builds[region] = (builds[region] ?? 0) + 1;
        },
      ),
    );
    await tester.pump();
    final pageBuilds = builds['page'];
    final statusBuilds = builds['status'];
    final firstStaticBuilds = builds['track-static:track-1'];
    final secondStaticBuilds = builds['track-static:track-2'];

    factory.created[tracks[0].id]!.emit(
      compactSnapshot(
        tracks[0],
        TrackPlaybackPhase.ready,
        position: const Duration(seconds: 17),
        duration: const Duration(seconds: 60),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));

    expect(
      tester
          .widget<Slider>(
            find.byKey(const ValueKey<String>('track-seek-track-1')),
          )
          .value,
      17000,
    );
    expect(
      tester
          .widget<Slider>(
            find.byKey(const ValueKey<String>('track-seek-track-2')),
          )
          .value,
      0,
    );
    expect(builds['page'], pageBuilds);
    expect(builds['status'], statusBuilds);
    expect(builds['track-static:track-1'], firstStaticBuilds);
    expect(builds['track-static:track-2'], secondStaticBuilds);

    await disposeCompactSession(tester, session);
  });

  testWidgets(
    'master volume updates dock/status without rebuilding page or cards',
    (tester) async {
      final tracks = compactTracks(4);
      final session = compactSession(tracks);
      final builds = <String, int>{};
      await tester.pumpWidget(
        compactPageApp(
          session,
          tracks,
          onBuildRegion: (region) {
            builds[region] = (builds[region] ?? 0) + 1;
          },
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      final pageBuilds = builds['page'];
      final staticBuilds = <String, int>{
        for (final track in tracks)
          track.id.value: builds['track-static:${track.id.value}'] ?? 0,
      };
      final statusBuilds = builds['status'];

      tester
          .widget<Slider>(find.byKey(const ValueKey<String>('master-volume')))
          .onChanged!(0.42);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('42%'), findsOneWidget);
      expect(builds['page'], pageBuilds);
      expect(builds['status'], statusBuilds);
      for (final track in tracks) {
        expect(
          builds['track-static:${track.id.value}'],
          staticBuilds[track.id.value],
        );
      }
      await disposeCompactSession(tester, session);
    },
  );

  testWidgets(
    'removal releases the removed card and its presentation resources',
    (tester) async {
      final tracks = compactTracks(2);
      final factory = FakeTrackPlayerFactory();
      final session = compactSession(tracks, factory: factory);
      await tester.pumpWidget(
        compactPageApp(
          session,
          tracks,
          assets: compactAssets(
            tracks,
            nameFor: (track) =>
                '${track.id.value}_with_a_filename_long_enough_to_overflow.wav',
          ),
        ),
      );
      await tester.pump();

      await tester.tap(
        find.byKey(const ValueKey<String>('track-menu-track-1')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('移除轨道'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump();
      expect(
        find.byKey(const ValueKey<String>('track-card-track-1')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey<String>('track-card-track-2')),
        findsOneWidget,
      );
      expect(
        factory.created[tracks.first.id]!.commands,
        contains(
          predicate<FakePlayerCommand>(
            (command) => command.kind == FakePlayerCommandKind.dispose,
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      await disposeCompactSession(tester, session);
    },
  );

  testWidgets('test-only shell probes prove slot rebuild boundaries', (
    tester,
  ) async {
    final counts = <String, int>{};
    final signal = ValueNotifier<int>(0);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueListenableBuilder<int>(
          valueListenable: signal,
          child: PlayerShell(
            header: BuildCountProbe(name: 'header', counts: counts),
            statusBar: BuildCountProbe(name: 'status', counts: counts),
            trackList: BuildCountProbe(name: 'tracks', counts: counts),
            masterControlDock: BuildCountProbe(name: 'dock', counts: counts),
          ),
          builder: (context, value, child) => child!,
        ),
      ),
    );
    await tester.pump();
    expect(counts, <String, int>{
      'header': 1,
      'status': 1,
      'tracks': 1,
      'dock': 1,
    });
    signal.value = 1;
    await tester.pump();
    expect(counts, <String, int>{
      'header': 1,
      'status': 1,
      'tracks': 1,
      'dock': 1,
    });
    signal.dispose();
  });
}
