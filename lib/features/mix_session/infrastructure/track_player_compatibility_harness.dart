import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/mix_session/domain/player_contracts.dart';

/// Machine-readable result categories emitted by the disposable backend harness.
enum CompatibilityHarnessStatus {
  success,
  partialFailure,
  platformUnavailable,
  codecUnsupported,
  timeout,
  harnessError,
}

extension CompatibilityHarnessStatusWireName on CompatibilityHarnessStatus {
  String get wireName => switch (this) {
    CompatibilityHarnessStatus.success => 'success',
    CompatibilityHarnessStatus.partialFailure => 'partial_failure',
    CompatibilityHarnessStatus.platformUnavailable => 'platform_unavailable',
    CompatibilityHarnessStatus.codecUnsupported => 'codec_unsupported',
    CompatibilityHarnessStatus.timeout => 'timeout',
    CompatibilityHarnessStatus.harnessError => 'harness_error',
  };
}

/// Validated fixture-to-player mappings loaded from `manifest.json`.
final class CompatibilityFixtureManifest {
  CompatibilityFixtureManifest._(this._scenarios, this._durations);

  factory CompatibilityFixtureManifest.fromJson(Map<String, dynamic> json) {
    if (json['schema_version'] != 2) {
      throw const FormatException('fixture manifest schema_version must be 2');
    }
    final files = json['files'];
    final durations = <String, Duration?>{};
    if (files is List<dynamic>) {
      for (final entry in files) {
        if (entry is! Map<String, dynamic> || entry['file'] is! String) {
          continue;
        }
        final fileName = entry['file'] as String;
        final rawDurationSeconds = entry['duration_seconds'];
        if (rawDurationSeconds == null) {
          durations[fileName] = null;
          continue;
        }
        if (rawDurationSeconds is! num ||
            !rawDurationSeconds.isFinite ||
            rawDurationSeconds <= 0) {
          throw FormatException(
            'fixture $fileName has invalid duration_seconds',
          );
        }
        durations[fileName] = Duration(
          microseconds: (rawDurationSeconds * Duration.microsecondsPerSecond)
              .round(),
        );
      }
    }
    final fileNames = durations.keys.toSet();
    final rawScenarios = json['player_scenarios'];
    if (rawScenarios is! Map<String, dynamic>) {
      throw const FormatException('fixture manifest has no player_scenarios');
    }
    final scenarios = <int, List<String>>{};
    for (final count in const <int>[1, 4, 8]) {
      final rawFiles = rawScenarios['$count'];
      if (rawFiles is! List<dynamic> || rawFiles.length != count) {
        throw FormatException(
          'fixture mapping $count must contain $count files',
        );
      }
      final mapping = <String>[];
      for (final rawFile in rawFiles) {
        if (rawFile is! String || rawFile.trim().isEmpty) {
          throw FormatException(
            'fixture mapping $count contains a non-file value',
          );
        }
        if (!fileNames.contains(rawFile)) {
          throw FormatException(
            'fixture mapping references unknown file $rawFile',
          );
        }
        mapping.add(rawFile);
      }
      scenarios[count] = List<String>.unmodifiable(mapping);
    }
    return CompatibilityFixtureManifest._(
      scenarios,
      Map<String, Duration?>.unmodifiable(durations),
    );
  }

  static Future<CompatibilityFixtureManifest> load(File file) async {
    final json = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
    return CompatibilityFixtureManifest.fromJson(json);
  }

  final Map<int, List<String>> _scenarios;
  final Map<String, Duration?> _durations;

  List<String> filesFor(int playerCount) {
    final files = _scenarios[playerCount];
    if (files == null) {
      throw ArgumentError.value(
        playerCount,
        'playerCount',
        'only 1, 4, and 8 are supported',
      );
    }
    return files;
  }

  /// Returns the declared duration for [fileName], or `null` when omitted.
  Duration? durationFor(String fileName) {
    if (!_durations.containsKey(fileName)) {
      throw ArgumentError.value(
        fileName,
        'fileName',
        'fixture is not declared in the manifest',
      );
    }
    return _durations[fileName];
  }

  List<File> resolveFiles(Directory root, int playerCount) {
    final rootPath = p.normalize(root.absolute.path);
    return filesFor(playerCount)
        .map((relativePath) {
          final candidate = p.normalize(p.join(rootPath, relativePath));
          final relative = p.relative(candidate, from: rootPath);
          if (p.isAbsolute(relative) ||
              relative == '..' ||
              relative.startsWith('..${p.separator}')) {
            throw FormatException(
              'fixture mapping escapes fixture directory: $relativePath',
            );
          }
          return File(candidate);
        })
        .toList(growable: false);
  }
}

final class CompatibilityHarnessError {
  const CompatibilityHarnessError({
    required this.category,
    required this.type,
    required this.message,
  });

  final CompatibilityHarnessStatus category;
  final String type;
  final String message;

  Map<String, Object?> toJson() => <String, Object?>{
    'category': category.wireName,
    'type': type,
    'message': message,
  };
}

final class CompatibilityOperationResult {
  const CompatibilityOperationResult({
    required this.name,
    required this.status,
    required this.elapsedMilliseconds,
    this.snapshot,
    this.error,
  });

  final String name;
  final String status;
  final double elapsedMilliseconds;
  final TrackPlaybackSnapshot? snapshot;
  final CompatibilityHarnessError? error;

  Map<String, Object?> toJson() => <String, Object?>{
    'operation': name,
    'status': status,
    'elapsed_ms': elapsedMilliseconds,
    if (snapshot != null) 'snapshot': _snapshotJson(snapshot!),
    if (error != null) 'error': error!.toJson(),
  };
}

final class CompatibilityPlayerResult {
  const CompatibilityPlayerResult({
    required this.trackId,
    required this.fixture,
    required this.operations,
    required this.cleanedUp,
  });

  final String trackId;
  final String fixture;
  final List<CompatibilityOperationResult> operations;
  final bool cleanedUp;

  bool get hasFailure =>
      operations.any((operation) => operation.status == 'failed');

  Map<String, Object?> toJson() => <String, Object?>{
    'track_id': trackId,
    'fixture': fixture,
    'cleaned_up': cleanedUp,
    'operations': operations.map((operation) => operation.toJson()).toList(),
  };
}

final class CompatibilityScenarioResult {
  const CompatibilityScenarioResult({
    required this.playerCount,
    required this.status,
    required this.players,
  });

  final int playerCount;
  final CompatibilityHarnessStatus status;
  final List<CompatibilityPlayerResult> players;

  Map<String, Object?> toJson() => <String, Object?>{
    'player_count': playerCount,
    'status': status.wireName,
    'players': players.map((player) => player.toJson()).toList(),
  };
}

final class CompatibilityHarnessReport {
  const CompatibilityHarnessReport({
    required this.status,
    required this.backend,
    required this.platform,
    required this.scenarios,
  });

  final CompatibilityHarnessStatus status;
  final String backend;
  final String platform;
  final List<CompatibilityScenarioResult> scenarios;

  Map<String, Object?> toJson() => <String, Object?>{
    'schema_version': 1,
    'harness': 'track_player_compatibility',
    'backend': backend,
    'platform': platform,
    'status': status.wireName,
    'scenarios': scenarios.map((scenario) => scenario.toJson()).toList(),
  };
}

/// Runs the same application contract against independently created players.
///
/// This class deliberately knows only `TrackPlayer` and related application
/// contracts.  A concrete backend is supplied by the Flutter runner boundary.
final class TrackPlayerCompatibilityHarness {
  TrackPlayerCompatibilityHarness({
    required this.playerFactory,
    required this.fixtureManifest,
    required this.fixtureDirectory,
    this.operationTimeout = const Duration(seconds: 8),
    this.backendName = 'unknown',
    this.platformName = 'unknown',
  }) : assert(operationTimeout > Duration.zero);

  final TrackPlayerFactory playerFactory;
  final CompatibilityFixtureManifest fixtureManifest;
  final Directory fixtureDirectory;
  final Duration operationTimeout;
  final String backendName;
  final String platformName;

  /// Allows for container time-base rounding and codec encoder padding.
  static const Duration durationTolerance = Duration(milliseconds: 250);

  Future<CompatibilityHarnessReport> runAll() async {
    final scenarios = <CompatibilityScenarioResult>[];
    for (final playerCount in const <int>[1, 4, 8]) {
      scenarios.add(await runScenario(playerCount));
    }
    return CompatibilityHarnessReport(
      status: _overallStatus(scenarios),
      backend: backendName,
      platform: platformName,
      scenarios: List<CompatibilityScenarioResult>.unmodifiable(scenarios),
    );
  }

  Future<CompatibilityScenarioResult> runScenario(int playerCount) async {
    final fixtureNames = fixtureManifest.filesFor(playerCount);
    final fixtures = fixtureManifest.resolveFiles(
      fixtureDirectory,
      playerCount,
    );
    for (final fixture in fixtures) {
      if (!fixture.existsSync()) {
        throw FileSystemException('fixture is missing', fixture.path);
      }
    }
    final players = await Future.wait(<Future<CompatibilityPlayerResult>>[
      for (var index = 0; index < fixtures.length; index++)
        _runPlayer(
          playerCount: playerCount,
          index: index,
          fixture: fixtures[index],
          expectedDuration: fixtureManifest.durationFor(fixtureNames[index]),
        ),
    ]);
    final status = _scenarioStatus(players);
    return CompatibilityScenarioResult(
      playerCount: playerCount,
      status: status,
      players: List<CompatibilityPlayerResult>.unmodifiable(players),
    );
  }

  Future<CompatibilityPlayerResult> _runPlayer({
    required int playerCount,
    required int index,
    required File fixture,
    required Duration? expectedDuration,
  }) async {
    final trackId = ProjectTrackId('compat-$playerCount-${index + 1}');
    final operations = <CompatibilityOperationResult>[];
    TrackPlayer? player;
    StreamSubscription<TrackPlaybackSnapshot>? subscription;
    var latest = TrackPlaybackSnapshot.idle(trackId);
    var cleanedUp = false;

    final createWatch = Stopwatch()..start();
    try {
      player = playerFactory.create(trackId);
      subscription = player.snapshots.listen((snapshot) => latest = snapshot);
      operations.add(
        CompatibilityOperationResult(
          name: 'create',
          status: 'success',
          elapsedMilliseconds: createWatch.elapsedMicroseconds / 1000,
          snapshot: latest,
        ),
      );
    } catch (error, stackTrace) {
      operations.add(
        _failedOperation('create', createWatch, error, stackTrace),
      );
    }

    try {
      if (player == null) {
        for (final operation in const <String>[
          'load',
          'play',
          'pause',
          'seek',
          'setVolume',
          'stop',
        ]) {
          operations.add(_skippedOperation(operation, latest));
        }
      } else {
        final activePlayer = player;
        final source = PlayableSource(locator: fixture.absolute.path);
        Future<void> loadAndVerifyDuration() async {
          await activePlayer.load(source);
          await _waitForSnapshot(
            activePlayer,
            () =>
                latest.phase == TrackPlaybackPhase.ready ||
                latest.phase == TrackPlaybackPhase.paused,
            () => latest,
          );
          if (expectedDuration == null) {
            return;
          }
          await _waitForSnapshot(
            activePlayer,
            () => _hasFiniteDuration(latest),
            () => latest,
          );
          final observedDuration = latest.duration!;
          if ((observedDuration - expectedDuration).abs() > durationTolerance) {
            throw StateError(
              'fixture ${fixture.path} duration '
              '${observedDuration.inMilliseconds} ms differs from '
              'manifest ${expectedDuration.inMilliseconds} ms by more '
              'than ${durationTolerance.inMilliseconds} ms',
            );
          }
        }

        final load = await _operation(
          name: 'load',
          player: activePlayer,
          latest: () => latest,
          action: loadAndVerifyDuration,
        );
        operations.add(load);
        if (load.status == 'success') {
          operations.add(
            await _operation(
              name: 'play',
              player: activePlayer,
              latest: () => latest,
              action: () async {
                await activePlayer.play();
                await _waitForSnapshot(
                  activePlayer,
                  () =>
                      latest.countsAsPlaying && latest.position > Duration.zero,
                  () => latest,
                );
              },
            ),
          );
          operations.add(
            await _operation(
              name: 'pause',
              player: activePlayer,
              latest: () => latest,
              action: () async {
                await activePlayer.pause();
                await _waitForSnapshot(
                  activePlayer,
                  () =>
                      !latest.countsAsPlaying &&
                      latest.phase != TrackPlaybackPhase.loading,
                  () => latest,
                );
              },
            ),
          );
          operations.add(
            await _operation(
              name: 'seek',
              player: activePlayer,
              latest: () => latest,
              action: () async {
                final target = const Duration(seconds: 1);
                await activePlayer.seek(target);
                await _waitForSnapshot(
                  activePlayer,
                  () =>
                      (latest.position - target).abs() <=
                      const Duration(milliseconds: 250),
                  () => latest,
                );
              },
            ),
          );
          operations.add(
            await _operation(
              name: 'setVolume',
              player: activePlayer,
              latest: () => latest,
              action: () async {
                await activePlayer.setVolume(0.35);
                await _waitForSnapshot(
                  activePlayer,
                  () => (latest.effectiveVolume - 0.35).abs() < 0.01,
                  () => latest,
                );
              },
            ),
          );
          operations.add(
            await _operation(
              name: 'stop',
              player: activePlayer,
              latest: () => latest,
              action: () async {
                await activePlayer.stop();
                await _waitForSnapshot(
                  activePlayer,
                  () =>
                      latest.phase == TrackPlaybackPhase.stopped &&
                      latest.position == Duration.zero,
                  () => latest,
                );
              },
            ),
          );
          operations.add(
            await _operation(
              name: 'reload',
              player: activePlayer,
              latest: () => latest,
              action: loadAndVerifyDuration,
            ),
          );
        } else {
          for (final operation in const <String>[
            'play',
            'pause',
            'seek',
            'setVolume',
            'stop',
            'reload',
          ]) {
            operations.add(_skippedOperation(operation, latest));
          }
        }
      }
    } catch (error, stackTrace) {
      operations.add(
        _failedOperation('harness', Stopwatch()..start(), error, stackTrace),
      );
    } finally {
      if (subscription != null) {
        try {
          await subscription.cancel().timeout(operationTimeout);
        } catch (error, stackTrace) {
          operations.add(
            _failedOperation(
              'cancel_subscription',
              Stopwatch()..start(),
              error,
              stackTrace,
            ),
          );
        }
      }
      if (player != null) {
        final disposeWatch = Stopwatch()..start();
        try {
          await player.dispose().timeout(operationTimeout);
          cleanedUp = true;
          operations.add(
            CompatibilityOperationResult(
              name: 'dispose',
              status: 'success',
              elapsedMilliseconds: disposeWatch.elapsedMicroseconds / 1000,
              snapshot: latest,
            ),
          );
        } catch (error, stackTrace) {
          operations.add(
            _failedOperation('dispose', disposeWatch, error, stackTrace),
          );
        }
      } else {
        operations.add(_skippedOperation('dispose', latest));
      }
    }

    return CompatibilityPlayerResult(
      trackId: trackId.value,
      fixture: fixture.path,
      operations: List<CompatibilityOperationResult>.unmodifiable(operations),
      cleanedUp: cleanedUp,
    );
  }

  Future<CompatibilityOperationResult> _operation({
    required String name,
    required TrackPlayer player,
    required TrackPlaybackSnapshot Function() latest,
    required Future<void> Function() action,
  }) async {
    final watch = Stopwatch()..start();
    try {
      await action().timeout(operationTimeout);
      return CompatibilityOperationResult(
        name: name,
        status: 'success',
        elapsedMilliseconds: watch.elapsedMicroseconds / 1000,
        snapshot: latest(),
      );
    } catch (error, stackTrace) {
      return _failedOperation(
        name,
        watch,
        error,
        stackTrace,
        snapshot: latest(),
      );
    }
  }

  Future<void> _waitForSnapshot(
    TrackPlayer player,
    bool Function() predicate,
    TrackPlaybackSnapshot Function() latest,
  ) async {
    if (predicate()) {
      return;
    }
    await player.snapshots
        .firstWhere((_) => predicate())
        .timeout(operationTimeout);
    if (!predicate()) {
      throw StateError(
        'snapshot wait completed without the expected state: ${latest().phase.name}',
      );
    }
  }

  bool _hasFiniteDuration(TrackPlaybackSnapshot snapshot) {
    final duration = snapshot.duration;
    return duration != null && duration > Duration.zero;
  }

  CompatibilityOperationResult _failedOperation(
    String name,
    Stopwatch watch,
    Object error,
    StackTrace stackTrace, {
    TrackPlaybackSnapshot? snapshot,
  }) {
    return CompatibilityOperationResult(
      name: name,
      status: 'failed',
      elapsedMilliseconds: watch.elapsedMicroseconds / 1000,
      snapshot: snapshot,
      error: CompatibilityHarnessError(
        category: _classify(error),
        type: error.runtimeType.toString(),
        message: '$error\n${stackTrace.toString().split('\n').first}',
      ),
    );
  }

  CompatibilityOperationResult _skippedOperation(
    String name,
    TrackPlaybackSnapshot snapshot,
  ) => CompatibilityOperationResult(
    name: name,
    status: 'skipped',
    elapsedMilliseconds: 0,
    snapshot: snapshot,
  );

  CompatibilityHarnessStatus _classify(Object error) {
    if (error is TimeoutException) {
      return CompatibilityHarnessStatus.timeout;
    }
    final text = error.toString().toLowerCase();
    if (text.contains('missingplugin') ||
        text.contains('plugin not found') ||
        text.contains('platform channel')) {
      return CompatibilityHarnessStatus.platformUnavailable;
    }
    if (text.contains('unsupported') ||
        text.contains('codec') ||
        text.contains('format')) {
      return CompatibilityHarnessStatus.codecUnsupported;
    }
    return CompatibilityHarnessStatus.harnessError;
  }

  CompatibilityHarnessStatus _scenarioStatus(
    List<CompatibilityPlayerResult> players,
  ) {
    final failures = players
        .expand((player) => player.operations)
        .where((operation) => operation.error != null)
        .map((operation) => operation.error!.category)
        .toList();
    if (failures.isEmpty && players.every((player) => player.cleanedUp)) {
      return CompatibilityHarnessStatus.success;
    }
    if (failures.isNotEmpty &&
        failures.every(
          (status) => status == CompatibilityHarnessStatus.platformUnavailable,
        )) {
      return CompatibilityHarnessStatus.platformUnavailable;
    }
    if (failures.isNotEmpty &&
        failures.every(
          (status) => status == CompatibilityHarnessStatus.codecUnsupported,
        )) {
      return CompatibilityHarnessStatus.codecUnsupported;
    }
    if (failures.contains(CompatibilityHarnessStatus.timeout)) {
      return CompatibilityHarnessStatus.timeout;
    }
    return CompatibilityHarnessStatus.partialFailure;
  }

  CompatibilityHarnessStatus _overallStatus(
    List<CompatibilityScenarioResult> scenarios,
  ) {
    final statuses = scenarios.map((scenario) => scenario.status).toList();
    if (statuses.every(
      (status) => status == CompatibilityHarnessStatus.success,
    )) {
      return CompatibilityHarnessStatus.success;
    }
    if (statuses.every(
      (status) => status == CompatibilityHarnessStatus.platformUnavailable,
    )) {
      return CompatibilityHarnessStatus.platformUnavailable;
    }
    if (statuses.every(
      (status) => status == CompatibilityHarnessStatus.codecUnsupported,
    )) {
      return CompatibilityHarnessStatus.codecUnsupported;
    }
    if (statuses.contains(CompatibilityHarnessStatus.timeout)) {
      return CompatibilityHarnessStatus.timeout;
    }
    return CompatibilityHarnessStatus.partialFailure;
  }
}

Map<String, Object?> _snapshotJson(TrackPlaybackSnapshot snapshot) =>
    <String, Object?>{
      'phase': snapshot.phase.name,
      'play_requested': snapshot.playRequested,
      'playing': snapshot.countsAsPlaying,
      'position_ms': snapshot.position.inMilliseconds,
      'duration_ms': snapshot.duration?.inMilliseconds,
      'effective_volume': snapshot.effectiveVolume,
      if (snapshot.failure != null)
        'failure': <String, Object?>{
          'code': snapshot.failure!.code.name,
          'message': snapshot.failure!.userMessage,
          'diagnostic_metadata': snapshot.failure!.diagnosticMetadata,
        },
    };
