import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';
import 'package:layered_audio/features/mix_session/infrastructure/track_player_compatibility_harness.dart';

void main() {
  group('TrackPlayerCompatibilityHarness', () {
    test('validates and preserves the one/four/eight fixture mapping', () {
      final manifest = CompatibilityFixtureManifest.fromJson(_manifestJson());

      expect(manifest.filesFor(1), <String>['one.wav']);
      expect(manifest.filesFor(4), <String>[
        'one.wav',
        'two.m4a',
        'three.mp3',
        'four.flac',
      ]);
      expect(manifest.filesFor(8), <String>[
        'one.wav',
        'two.m4a',
        'three.mp3',
        'four.flac',
        'five.wav',
        'six.mp3',
        'one.wav',
        'two.m4a',
      ]);
    });

    test('parses known and missing per-file duration metadata', () {
      final manifest = CompatibilityFixtureManifest.fromJson(_manifestJson());
      final manifestWithoutDuration = CompatibilityFixtureManifest.fromJson(
        _manifestJson(durationSeconds: null),
      );

      expect(manifest.durationFor('one.wav'), const Duration(seconds: 45));
      expect(manifestWithoutDuration.durationFor('one.wav'), isNull);
    });

    test(
      'waits for a declared asynchronous duration and reports duration_ms',
      () async {
        final fixtureDirectory = await _fixtureDirectory();
        addTearDown(() => fixtureDirectory.delete(recursive: true));
        final factory = _HarnessFactory(
          asyncDurationFor: <String>{'compat-1-1'},
        );
        final harness = TrackPlayerCompatibilityHarness(
          playerFactory: factory,
          fixtureManifest: CompatibilityFixtureManifest.fromJson(
            _manifestJson(),
          ),
          fixtureDirectory: fixtureDirectory,
          operationTimeout: const Duration(milliseconds: 100),
        );

        final result = await harness.runScenario(1);

        final load = result.players.single.operations.singleWhere(
          (operation) => operation.name == 'load',
        );
        expect(load.status, 'success');
        expect(
          (load.toJson()['snapshot']! as Map<String, Object?>)['duration_ms'],
          45000,
        );
      },
    );

    test('does not wait for duration when fixture metadata omits it', () async {
      final fixtureDirectory = await _fixtureDirectory();
      addTearDown(() => fixtureDirectory.delete(recursive: true));
      final factory = _HarnessFactory(noDurationFor: <String>{'compat-1-1'});
      final harness = TrackPlayerCompatibilityHarness(
        playerFactory: factory,
        fixtureManifest: CompatibilityFixtureManifest.fromJson(
          _manifestJson(durationSeconds: null),
        ),
        fixtureDirectory: fixtureDirectory,
        operationTimeout: const Duration(milliseconds: 100),
      );

      final result = await harness.runScenario(1);

      expect(result.status, CompatibilityHarnessStatus.success);
      expect(
        result.players.single.operations
            .singleWhere((operation) => operation.name == 'load')
            .snapshot
            ?.duration,
        isNull,
      );
    });

    test('fails load when observed duration exceeds codec tolerance', () async {
      final fixtureDirectory = await _fixtureDirectory();
      addTearDown(() => fixtureDirectory.delete(recursive: true));
      final factory = _HarnessFactory(
        reportedDurations: <String, Duration>{
          'compat-1-1': const Duration(seconds: 44),
        },
      );
      final harness = TrackPlayerCompatibilityHarness(
        playerFactory: factory,
        fixtureManifest: CompatibilityFixtureManifest.fromJson(_manifestJson()),
        fixtureDirectory: fixtureDirectory,
        operationTimeout: const Duration(milliseconds: 100),
      );

      final result = await harness.runScenario(1);

      final load = result.players.single.operations.singleWhere(
        (operation) => operation.name == 'load',
      );
      expect(load.status, 'failed');
      expect(load.error?.category, CompatibilityHarnessStatus.harnessError);
      expect(
        load.error?.message,
        contains(
          '${TrackPlayerCompatibilityHarness.durationTolerance.inMilliseconds} ms',
        ),
      );
    });

    test(
      'runs all operations for eight players and disposes every instance',
      () async {
        final fixtureDirectory = await _fixtureDirectory();
        addTearDown(() => fixtureDirectory.delete(recursive: true));
        final factory = _HarnessFactory();
        final harness = TrackPlayerCompatibilityHarness(
          playerFactory: factory,
          fixtureManifest: CompatibilityFixtureManifest.fromJson(
            _manifestJson(),
          ),
          fixtureDirectory: fixtureDirectory,
          operationTimeout: const Duration(milliseconds: 100),
        );

        final report = await harness.runAll();

        expect(report.status, CompatibilityHarnessStatus.success);
        expect(report.scenarios.map((scenario) => scenario.playerCount), <int>[
          1,
          4,
          8,
        ]);
        expect(factory.players, hasLength(13));
        expect(factory.players.every((player) => player.disposed), isTrue);
        for (final player in factory.players) {
          expect(
            player.commands,
            containsAll(<String>[
              'load',
              'play',
              'pause',
              'seek',
              'setVolume',
              'stop',
              'dispose',
            ]),
          );
          expect(
            player.commands.where((command) => command == 'load'),
            hasLength(2),
          );
        }
      },
    );

    test(
      'times out one player but keeps sibling operations and cleanup isolated',
      () async {
        final fixtureDirectory = await _fixtureDirectory();
        addTearDown(() => fixtureDirectory.delete(recursive: true));
        final factory = _HarnessFactory(hangOnPlayFor: <String>{'compat-4-2'});
        final harness = TrackPlayerCompatibilityHarness(
          playerFactory: factory,
          fixtureManifest: CompatibilityFixtureManifest.fromJson(
            _manifestJson(),
          ),
          fixtureDirectory: fixtureDirectory,
          operationTimeout: const Duration(milliseconds: 20),
        );

        final result = await harness.runScenario(4);

        expect(result.status, CompatibilityHarnessStatus.timeout);
        expect(result.players, hasLength(4));
        expect(result.players.every((player) => player.cleanedUp), isTrue);
        expect(factory.players[0].commands, contains('stop'));
        expect(factory.players[2].commands, contains('dispose'));
        final timedOut = result.players.singleWhere(
          (player) => player.trackId == 'compat-4-2',
        );
        expect(
          timedOut.operations
              .singleWhere((operation) => operation.name == 'play')
              .error
              ?.category,
          CompatibilityHarnessStatus.timeout,
        );
      },
    );

    test('reports a codec error without preventing sibling cleanup', () async {
      final fixtureDirectory = await _fixtureDirectory();
      addTearDown(() => fixtureDirectory.delete(recursive: true));
      final factory = _HarnessFactory(failLoadFor: <String>{'compat-1-1'});
      final harness = TrackPlayerCompatibilityHarness(
        playerFactory: factory,
        fixtureManifest: CompatibilityFixtureManifest.fromJson(_manifestJson()),
        fixtureDirectory: fixtureDirectory,
        operationTimeout: const Duration(milliseconds: 100),
      );

      final result = await harness.runScenario(1);

      expect(result.status, CompatibilityHarnessStatus.codecUnsupported);
      expect(result.players.single.cleanedUp, isTrue);
      expect(
        result.players.single.operations
            .singleWhere((operation) => operation.name == 'load')
            .error
            ?.category,
        CompatibilityHarnessStatus.codecUnsupported,
      );
    });
  });
}

Map<String, dynamic> _manifestJson({double? durationSeconds = 45.0}) =>
    <String, dynamic>{
      'schema_version': 2,
      'files': <Map<String, dynamic>>[
        for (final file in <String>[
          'one.wav',
          'two.m4a',
          'three.mp3',
          'four.flac',
          'five.wav',
          'six.mp3',
        ])
          <String, dynamic>{'file': file, 'duration_seconds': ?durationSeconds},
      ],
      'player_scenarios': <String, dynamic>{
        '1': <String>['one.wav'],
        '4': <String>['one.wav', 'two.m4a', 'three.mp3', 'four.flac'],
        '8': <String>[
          'one.wav',
          'two.m4a',
          'three.mp3',
          'four.flac',
          'five.wav',
          'six.mp3',
          'one.wav',
          'two.m4a',
        ],
      },
    };

Future<Directory> _fixtureDirectory() async {
  final directory = await Directory.systemTemp.createTemp(
    'compatibility-fixtures-',
  );
  for (final file in <String>[
    'one.wav',
    'two.m4a',
    'three.mp3',
    'four.flac',
    'five.wav',
    'six.mp3',
  ]) {
    await File('${directory.path}/$file').writeAsString('fixture');
  }
  return directory;
}

final class _HarnessFactory implements TrackPlayerFactory {
  _HarnessFactory({
    this.hangOnPlayFor = const <String>{},
    this.failLoadFor = const <String>{},
    this.asyncDurationFor = const <String>{},
    this.noDurationFor = const <String>{},
    this.reportedDurations = const <String, Duration>{},
  });

  final Set<String> hangOnPlayFor;
  final Set<String> failLoadFor;
  final Set<String> asyncDurationFor;
  final Set<String> noDurationFor;
  final Map<String, Duration> reportedDurations;
  final List<_HarnessPlayer> players = <_HarnessPlayer>[];

  @override
  TrackPlayer create(ProjectTrackId trackId) {
    final player = _HarnessPlayer(
      trackId,
      hangOnPlay: hangOnPlayFor.contains(trackId.value),
      failLoad: failLoadFor.contains(trackId.value),
      asyncDuration: asyncDurationFor.contains(trackId.value),
      omitDuration: noDurationFor.contains(trackId.value),
      reportedDuration:
          reportedDurations[trackId.value] ?? const Duration(seconds: 45),
    );
    players.add(player);
    return player;
  }
}

final class _HarnessPlayer implements TrackPlayer {
  _HarnessPlayer(
    this.trackId, {
    required this.hangOnPlay,
    required this.failLoad,
    required this.asyncDuration,
    required this.omitDuration,
    required this.reportedDuration,
  }) : _snapshot = TrackPlaybackSnapshot.idle(trackId);

  final ProjectTrackId trackId;
  final bool hangOnPlay;
  final bool failLoad;
  final bool asyncDuration;
  final bool omitDuration;
  final Duration reportedDuration;
  final StreamController<TrackPlaybackSnapshot> _controller =
      StreamController<TrackPlaybackSnapshot>.broadcast(sync: true);
  final List<String> commands = <String>[];
  TrackPlaybackSnapshot _snapshot;
  bool disposed = false;

  @override
  Stream<TrackPlaybackSnapshot> get snapshots => _controller.stream;

  @override
  Future<void> load(
    PlayableSource source, {
    Duration initialPosition = Duration.zero,
  }) async {
    commands.add('load');
    if (failLoad) {
      throw UnsupportedError('codec unsupported for ${source.locator}');
    }
    _emit(
      _snapshot.copyWith(phase: TrackPlaybackPhase.loading, duration: null),
    );
    _emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.ready,
        duration: asyncDuration || omitDuration ? null : reportedDuration,
        position: initialPosition,
      ),
    );
    if (asyncDuration) {
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 1), () {
          _emit(_snapshot.copyWith(duration: reportedDuration));
        }),
      );
    }
  }

  @override
  Future<void> play() async {
    commands.add('play');
    if (hangOnPlay) {
      await Completer<void>().future;
    }
    _emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.playing,
        playRequested: true,
        position: const Duration(milliseconds: 100),
      ),
    );
  }

  @override
  Future<void> pause() async {
    commands.add('pause');
    _emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.paused,
        playRequested: false,
      ),
    );
  }

  @override
  Future<void> stop() async {
    commands.add('stop');
    _emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.stopped,
        position: Duration.zero,
        playRequested: false,
      ),
    );
  }

  @override
  Future<void> seek(Duration position) async {
    commands.add('seek');
    _emit(
      _snapshot.copyWith(
        phase: TrackPlaybackPhase.paused,
        position: position,
        playRequested: false,
      ),
    );
  }

  @override
  Future<void> setVolume(double value) async {
    commands.add('setVolume');
    _emit(_snapshot.copyWith(effectiveVolume: value));
  }

  @override
  Future<void> dispose() async {
    if (disposed) {
      return;
    }
    commands.add('dispose');
    disposed = true;
    await _controller.close();
  }

  void _emit(TrackPlaybackSnapshot snapshot) {
    _snapshot = snapshot;
    if (!_controller.isClosed) {
      _controller.add(snapshot);
    }
  }
}
