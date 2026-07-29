import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/presentation/widgets/overflow_filename_text.dart';

void main() {
  testWidgets('measures fitting text and keeps it static without resources', (
    tester,
  ) async {
    final key = GlobalKey<OverflowFilenameTextState>();
    final coordinator = OverflowFilenameCoordinator();

    await tester.pumpWidget(
      _FilenameHost(
        width: 320,
        child: OverflowFilenameText(
          key: key,
          filename: 'track_01_low_pulse.wav',
          trackId: _trackId('track-1'),
          coordinator: coordinator,
        ),
      ),
    );
    await tester.pump();

    expect(key.currentState!.debugMeasuredWidth, greaterThan(0));
    expect(
      key.currentState!.debugMeasuredWidth,
      lessThanOrEqualTo(key.currentState!.debugAvailableWidth),
    );
    expect(key.currentState!.debugIsOverflowing, isFalse);
    expect(key.currentState!.debugStartTimerActive, isFalse);
    expect(key.currentState!.debugHasTicker, isFalse);
  });

  testWidgets(
    'uses real typography and clipped single-line space for fixtures',
    (tester) async {
      const filenames = <String>[
        'track_01_low_pulse.wav',
        'RJ123456_本編_耳かき_右耳_高音質版.wav',
        '【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac',
        'voice_track_(final)_v2_48kHz_24bit.wav',
      ];
      final coordinator = OverflowFilenameCoordinator();
      final keys = <String, GlobalKey<OverflowFilenameTextState>>{
        for (final filename in filenames)
          filename: GlobalKey<OverflowFilenameTextState>(),
      };

      await tester.pumpWidget(
        _FilenameHost(
          width: 320,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final filename in filenames)
                SizedBox(
                  height: 36,
                  child: OverflowFilenameText(
                    key: keys[filename],
                    filename: filename,
                    trackId: _trackId(filename),
                    coordinator: coordinator,
                  ),
                ),
            ],
          ),
        ),
      );
      await tester.pump();

      expect(keys[filenames[0]]!.currentState!.debugIsOverflowing, isFalse);
      for (final filename in filenames.skip(1)) {
        final state = keys[filename]!.currentState!;
        expect(state.debugIsOverflowing, isTrue, reason: filename);
        expect(state.debugMaxOffset, greaterThan(0), reason: filename);
        expect(find.text(filename), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('uses a finite viewport height in an unbounded list row', (
    tester,
  ) async {
    final key = GlobalKey<OverflowFilenameTextState>();
    final coordinator = OverflowFilenameCoordinator();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 120,
                  child: OverflowFilenameText(
                    key: key,
                    filename: 'voice_track_(final)_v2_48kHz_24bit.wav',
                    trackId: _trackId('track-1'),
                    coordinator: coordinator,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final viewport = find.descendant(
      of: find.byType(OverflowFilenameText),
      matching: find.byType(ClipRect),
    );
    expect(key.currentState!.debugIsOverflowing, isTrue);
    expect(tester.getSize(viewport).height, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'lays out complete filenames beyond the viewport and reveals their tails',
    (tester) async {
      const filenames = <String>[
        'track_01_low_pulse.wav',
        'RJ123456_本編_耳かき_右耳_高音質版.wav',
        '【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac',
        'voice_track_(final)_v2_48kHz_24bit.wav',
      ];

      for (final filename in filenames) {
        final coordinator = OverflowFilenameCoordinator();
        final key = GlobalKey<OverflowFilenameTextState>();
        await tester.pumpWidget(
          _FilenameHost(
            width: 120,
            child: OverflowFilenameText(
              key: key,
              filename: filename,
              trackId: _trackId(filename),
              coordinator: coordinator,
            ),
          ),
        );
        await tester.pump();

        final state = key.currentState!;
        expect(
          state.debugMeasuredWidth,
          greaterThan(state.debugAvailableWidth),
        );
        expect(state.debugMaxOffset, greaterThan(0));

        coordinator.activate(_trackId(filename));
        final animationMilliseconds =
            (state.debugMaxOffset / 32 * 1000).ceil() + 50;
        await tester.pump(const Duration(milliseconds: 1000));
        await tester.pump(Duration(milliseconds: animationMilliseconds));

        expect(state.debugOffset, closeTo(state.debugMaxOffset, 0.5));

        final textRect = tester.getRect(find.text(filename));
        final viewportRect = tester.getRect(
          find.descendant(
            of: find.byType(OverflowFilenameText),
            matching: find.byType(ClipRect),
          ),
        );
        // The paragraph itself is wider than the viewport. At the final
        // offset, its right edge aligns with the viewport's right edge, which
        // means the final filename segment (including its extension) is the
        // visible one rather than a translated ellipsis layout.
        expect(textRect.width, closeTo(state.debugMeasuredWidth, 0.5));
        expect(
          textRect.left,
          closeTo(viewportRect.left - state.debugMaxOffset, 0.75),
        );
        expect(textRect.right, closeTo(viewportRect.right, 0.75));
      }
    },
  );

  testWidgets(
    'delays constant-speed motion to one active filename and pauses at end',
    (tester) async {
      final coordinator = OverflowFilenameCoordinator();
      final firstKey = GlobalKey<OverflowFilenameTextState>();
      final secondKey = GlobalKey<OverflowFilenameTextState>();

      await tester.pumpWidget(
        _FilenameHost(
          width: 180,
          child: Column(
            children: [
              _filename(
                firstKey,
                'RJ123456_本編_耳かき_右耳_高音質版.wav',
                _trackId('track-1'),
                coordinator,
              ),
              _filename(
                secondKey,
                'voice_track_(final)_v2_48kHz_24bit.wav',
                _trackId('track-2'),
                coordinator,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      coordinator.activate(_trackId('track-1'));
      await tester.pump(const Duration(milliseconds: 999));
      expect(firstKey.currentState!.debugMotionStarted, isFalse);
      expect(secondKey.currentState!.debugMotionStarted, isFalse);

      await tester.pump(const Duration(milliseconds: 1));
      expect(firstKey.currentState!.debugMotionStarted, isTrue);
      expect(secondKey.currentState!.debugMotionStarted, isFalse);

      await tester.pump(const Duration(milliseconds: 500));
      final halfSecondOffset = firstKey.currentState!.debugOffset;
      expect(halfSecondOffset, closeTo(16, 2));

      final remainingMilliseconds =
          ((firstKey.currentState!.debugMaxOffset - halfSecondOffset) /
                  32 *
                  1000)
              .ceil() +
          100;
      await tester.pump(Duration(milliseconds: remainingMilliseconds));
      final endOffset = firstKey.currentState!.debugOffset;
      expect(endOffset, closeTo(firstKey.currentState!.debugMaxOffset, 0.5));
      await tester.pump(const Duration(milliseconds: 500));
      expect(firstKey.currentState!.debugOffset, closeTo(endOffset, 0.01));

      coordinator.activate(_trackId('track-2'));
      await tester.pump(const Duration(milliseconds: 1000));
      expect(firstKey.currentState!.debugMotionStarted, isFalse);
      expect(secondKey.currentState!.debugMotionStarted, isTrue);
    },
  );

  testWidgets('pauses during list scrolling and resumes after a fresh delay', (
    tester,
  ) async {
    final coordinator = OverflowFilenameCoordinator();
    final key = GlobalKey<OverflowFilenameTextState>();

    await tester.pumpWidget(
      _FilenameHost(
        width: 180,
        child: OverflowFilenameText(
          key: key,
          filename: '【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac',
          trackId: _trackId('track-1'),
          coordinator: coordinator,
        ),
      ),
    );
    await tester.pump();
    coordinator.activate(_trackId('track-1'));
    await tester.pump(const Duration(milliseconds: 1000));
    await tester.pump(const Duration(milliseconds: 200));
    final movingOffset = key.currentState!.debugOffset;
    expect(movingOffset, greaterThan(0));

    coordinator.setListScrolling(true);
    await tester.pump(const Duration(milliseconds: 500));
    expect(key.currentState!.debugOffset, closeTo(movingOffset, 0.1));
    expect(key.currentState!.debugStartTimerActive, isFalse);

    coordinator.setListScrolling(false);
    await tester.pump(const Duration(milliseconds: 999));
    expect(key.currentState!.debugOffset, closeTo(movingOffset, 0.1));
    await tester.pump(const Duration(milliseconds: 1));
    await tester.pump(const Duration(milliseconds: 250));
    expect(
      key.currentState!.debugOffset - movingOffset,
      closeTo(8, 1.5),
      reason: 'resuming after scroll keeps the 32 px/s constant speed',
    );
  });

  testWidgets('isolates animation ticks to the clipped filename region', (
    tester,
  ) async {
    final coordinator = OverflowFilenameCoordinator();
    final key = GlobalKey<OverflowFilenameTextState>();

    await tester.pumpWidget(
      _FilenameHost(
        width: 180,
        child: OverflowFilenameText(
          key: key,
          filename: 'voice_track_(final)_v2_48kHz_24bit.wav',
          trackId: _trackId('track-1'),
          coordinator: coordinator,
        ),
      ),
    );
    await tester.pump();

    coordinator.activate(_trackId('track-1'));
    await tester.pump(const Duration(milliseconds: 1000));
    final buildCountAfterControllerWiring = key.currentState!.debugBuildCount;
    final boundary = find.descendant(
      of: find.byType(OverflowFilenameText),
      matching: find.byType(RepaintBoundary),
    );
    expect(boundary, findsOneWidget);
    expect(
      find.descendant(of: boundary, matching: find.byType(ClipRect)),
      findsOneWidget,
    );

    await tester.pump(const Duration(milliseconds: 500));

    expect(key.currentState!.debugMotionStarted, isTrue);
    expect(
      key.currentState!.debugBuildCount,
      buildCountAfterControllerWiring,
      reason: 'animation ticks must not rebuild the filename container',
    );
  });

  testWidgets('honors Reduce Motion while keeping the full-name path', (
    tester,
  ) async {
    final coordinator = OverflowFilenameCoordinator();
    final key = GlobalKey<OverflowFilenameTextState>();
    String? inspected;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: _FilenameHost(
          width: 180,
          child: OverflowFilenameText(
            key: key,
            filename: 'voice_track_(final)_v2_48kHz_24bit.wav',
            trackId: _trackId('track-1'),
            coordinator: coordinator,
            onShowFullName: (filename) => inspected = filename,
          ),
        ),
      ),
    );
    await tester.pump();
    coordinator.activate(_trackId('track-1'));
    await tester.pump(const Duration(seconds: 2));

    expect(key.currentState!.debugMotionStarted, isFalse);
    expect(key.currentState!.debugHasTicker, isFalse);
    await tester.tap(find.byType(OverflowFilenameText));
    expect(inspected, 'voice_track_(final)_v2_48kHz_24bit.wav');
    expect(
      find.byTooltip('voice_track_(final)_v2_48kHz_24bit.wav'),
      findsOneWidget,
    );
  });

  testWidgets('responds to filename, text scale, constraints and disposal', (
    tester,
  ) async {
    final coordinator = OverflowFilenameCoordinator();
    final key = GlobalKey<OverflowFilenameTextState>();
    var motionStarts = 0;

    Widget buildHost({required double width, required String filename}) {
      return MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.6)),
        child: _FilenameHost(
          width: width,
          child: OverflowFilenameText(
            key: key,
            filename: filename,
            trackId: _trackId('track-1'),
            coordinator: coordinator,
            onMotionStarted: () => motionStarts++,
          ),
        ),
      );
    }

    await tester.pumpWidget(
      buildHost(width: 180, filename: 'RJ123456_本編_耳かき_右耳_高音質版.wav'),
    );
    await tester.pump();
    final largeTextWidth = key.currentState!.debugMeasuredWidth;
    coordinator.activate(_trackId('track-1'));
    await tester.pump(const Duration(milliseconds: 1000));
    expect(motionStarts, 1);

    await tester.pumpWidget(
      buildHost(width: 600, filename: 'track_01_low_pulse.wav'),
    );
    await tester.pump();
    expect(key.currentState!.debugIsOverflowing, isFalse);
    expect(key.currentState!.debugOffset, 0);
    expect(
      key.currentState!.debugMeasuredWidth,
      greaterThan(largeTextWidth / 2),
    );

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'cancels pending motion safely when active id changes or disposes',
    (tester) async {
      final coordinator = OverflowFilenameCoordinator();
      final firstKey = GlobalKey<OverflowFilenameTextState>();
      final secondKey = GlobalKey<OverflowFilenameTextState>();

      await tester.pumpWidget(
        _FilenameHost(
          width: 180,
          child: Column(
            children: [
              _filename(
                firstKey,
                '【バイノーラル】雨音と囁きによる長時間睡眠導入トラック_01.flac',
                _trackId('track-1'),
                coordinator,
              ),
              _filename(
                secondKey,
                'voice_track_(final)_v2_48kHz_24bit.wav',
                _trackId('track-2'),
                coordinator,
              ),
            ],
          ),
        ),
      );
      await tester.pump();

      coordinator.activate(_trackId('track-1'));
      await tester.pump(const Duration(milliseconds: 500));
      expect(firstKey.currentState!.debugStartTimerActive, isTrue);

      coordinator.activate(_trackId('track-2'));
      await tester.pump();
      expect(firstKey.currentState!.debugStartTimerActive, isFalse);
      expect(firstKey.currentState!.debugHasTicker, isFalse);
      expect(secondKey.currentState!.debugStartTimerActive, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 2));
      expect(coordinator.activeId, isNull);
      coordinator.activate(_trackId('track-3'));
      coordinator.setListScrolling(true);
      await tester.pump();
      expect(coordinator.activeId, _trackId('track-3'));
      expect(tester.takeException(), isNull);
    },
  );
}

Widget _filename(
  GlobalKey<OverflowFilenameTextState> key,
  String filename,
  ProjectTrackId trackId,
  OverflowFilenameCoordinator coordinator,
) {
  return SizedBox(
    height: 36,
    child: OverflowFilenameText(
      key: key,
      filename: filename,
      trackId: trackId,
      coordinator: coordinator,
    ),
  );
}

ProjectTrackId _trackId(String value) => ProjectTrackId.parse(value);

final class _FilenameHost extends StatelessWidget {
  const _FilenameHost({required this.width, required this.child});

  final double width;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: width, child: child),
        ),
      ),
    );
  }
}
