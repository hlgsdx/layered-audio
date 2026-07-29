import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:layered_audio/features/mix_session/infrastructure/just_audio_backend.dart';
import 'package:layered_audio/features/mix_session/infrastructure/just_audio_track_player.dart';

import 'package:layered_audio/features/mix_session/infrastructure/track_player_compatibility_harness.dart';

/// Flutter desktop/device boundary for the real just_audio compatibility run.
///
/// This target is intentionally disposable. It is not the application entry
/// point and is never used as unit-test evidence.
Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = _RunnerOptions.parse(args);
  Map<String, Object?> output;
  var exitStatus = 0;
  _PreparedFixtures? prepared;
  try {
    initializeJustAudioBackend();
    prepared = await _prepareFixtures(options);
    final harness = TrackPlayerCompatibilityHarness(
      playerFactory: const JustAudioTrackPlayerFactory(),
      fixtureManifest: prepared.manifest,
      fixtureDirectory: prepared.directory,
      operationTimeout: Duration(milliseconds: options.timeoutMilliseconds),
      backendName: 'just_audio',
      platformName:
          '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    );
    final report = await harness.runAll();
    output = report.toJson();
    if (report.status != CompatibilityHarnessStatus.success) {
      exitStatus = 2;
    }
  } catch (error, stackTrace) {
    output = <String, Object?>{
      'schema_version': 1,
      'harness': 'track_player_compatibility',
      'backend': 'just_audio',
      'platform':
          '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'status': CompatibilityHarnessStatus.harnessError.wireName,
      'error': <String, Object?>{
        'type': error.runtimeType.toString(),
        'message': '$error',
        'stack': stackTrace.toString(),
      },
    };
    exitStatus = 1;
  } finally {
    await prepared?.dispose();
  }
  final encoded = const JsonEncoder.withIndent('  ').convert(output);
  final outputFile = options.outputPath;
  if (outputFile != null) {
    await File(outputFile).writeAsString('$encoded\n');
  }
  stdout.writeln(encoded);
  exit(exitStatus);
}

final class _RunnerOptions {
  _RunnerOptions({
    required this.fixtureDirectory,
    required this.manifestPath,
    required this.outputPath,
    required this.timeoutMilliseconds,
  });

  factory _RunnerOptions.parse(List<String> args) {
    final definedOutput = const String.fromEnvironment(
      'COMPAT_OUTPUT_PATH',
      defaultValue: '',
    );
    String? outputPath = definedOutput.isEmpty ? null : definedOutput;
    var fixtureDirectory = const String.fromEnvironment(
      'COMPAT_FIXTURE_DIR',
      defaultValue: '',
    );
    var manifestPath = const String.fromEnvironment(
      'COMPAT_MANIFEST_PATH',
      defaultValue: '',
    );
    var timeoutMilliseconds = 8000;
    for (var index = 0; index < args.length; index++) {
      final arg = args[index];
      String nextValue(String name) {
        if (index + 1 >= args.length) {
          throw FormatException('$name requires a value');
        }
        index++;
        return args[index];
      }

      if (arg == '--output') {
        outputPath = nextValue(arg);
      } else if (arg == '--fixture-dir') {
        fixtureDirectory = nextValue(arg);
      } else if (arg == '--manifest') {
        manifestPath = nextValue(arg);
      } else if (arg == '--timeout-ms') {
        timeoutMilliseconds = int.parse(nextValue(arg));
      } else {
        throw FormatException('unknown runner argument: $arg');
      }
    }
    if (timeoutMilliseconds <= 0) {
      throw const FormatException('--timeout-ms must be positive');
    }
    return _RunnerOptions(
      fixtureDirectory: fixtureDirectory,
      manifestPath: manifestPath,
      outputPath: outputPath,
      timeoutMilliseconds: timeoutMilliseconds,
    );
  }

  final String fixtureDirectory;
  final String manifestPath;
  final String? outputPath;
  final int timeoutMilliseconds;
}

final class _PreparedFixtures {
  const _PreparedFixtures({
    required this.manifest,
    required this.directory,
    required this.ownsDirectory,
  });

  final CompatibilityFixtureManifest manifest;
  final Directory directory;
  final bool ownsDirectory;

  Future<void> dispose() async {
    if (ownsDirectory && directory.existsSync()) {
      await directory.delete(recursive: true);
    }
  }
}

Future<_PreparedFixtures> _prepareFixtures(_RunnerOptions options) async {
  if (options.fixtureDirectory.isNotEmpty && options.manifestPath.isNotEmpty) {
    return _PreparedFixtures(
      manifest: await CompatibilityFixtureManifest.load(
        File(options.manifestPath),
      ),
      directory: Directory(options.fixtureDirectory),
      ownsDirectory: false,
    );
  }
  final manifest = CompatibilityFixtureManifest.fromJson(
    jsonDecode(await rootBundle.loadString('test_assets/audio/manifest.json'))
        as Map<String, dynamic>,
  );
  final directory = await Directory.systemTemp.createTemp(
    'layered-audio-track-player-compatibility-',
  );
  try {
    final assetNames = <String>{
      ...manifest.filesFor(1),
      ...manifest.filesFor(4),
      ...manifest.filesFor(8),
    };
    for (final assetName in assetNames) {
      final data = await rootBundle.load('test_assets/audio/$assetName');
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      await File(
        p.join(directory.path, assetName),
      ).writeAsBytes(bytes, flush: true);
    }
    return _PreparedFixtures(
      manifest: manifest,
      directory: directory,
      ownsDirectory: true,
    );
  } catch (_) {
    await directory.delete(recursive: true);
    rethrow;
  }
}
