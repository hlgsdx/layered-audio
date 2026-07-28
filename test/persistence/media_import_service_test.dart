import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/local_file_picker.dart';
import 'package:layered_audio/features/media_library/application/media_import_service.dart';
import 'package:layered_audio/features/media_library/infrastructure/managed_media_store.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';

void main() {
  late Directory mediaDirectory;
  late db.AppDatabase database;
  late ProjectStore projectStore;
  late ProjectId projectId;

  setUp(() async {
    mediaDirectory = await Directory.systemTemp.createTemp(
      'layered-audio-import-',
    );
    database = db.AppDatabase(NativeDatabase.memory());
    projectStore = ProjectStore(database);
    projectId = (await projectStore.ensureCurrentProject()).project.id;
  });

  tearDown(() async {
    await database.close();
    await mediaDirectory.delete(recursive: true);
  });

  test(
    'imports multiple candidates into managed storage without full-file reads',
    () async {
      final picker = FakeLocalFilePicker(<ImportCandidate>[
        FakeImportCandidate('forest.MP3', List<int>.filled(13, 1)),
        FakeImportCandidate('rain.flac', List<int>.filled(9, 2)),
      ]);
      final store = ManagedMediaStore(root: mediaDirectory, chunkSize: 4);
      final progress = <ImportProgress>[];
      final service = MediaImportService(
        picker: picker,
        mediaStore: store,
        projectStore: projectStore,
      );

      final result = await service.importIntoProject(
        projectId: projectId,
        onProgress: progress.add,
      );
      final current = await projectStore.openProject(projectId);

      expect(result.selectionFailure, isNull);
      expect(result.items.where((item) => item.succeeded), hasLength(2));
      expect(current.tracks, hasLength(2));
      expect(progress.last.completedBytes, 9);
      expect(
        progress.map((item) => item.totalBytes),
        containsAll(<int>[13, 9]),
      );
      for (final item in result.items) {
        final asset = item.asset!;
        expect(asset.managedLocator, startsWith(mediaDirectory.path));
        expect(File(asset.managedLocator).existsSync(), isTrue);
        expect(p.extension(asset.managedLocator), '.${asset.extension}');
      }
      expect(
        (await mediaDirectory.list().toList()).whereType<File>().where(
          (file) => file.path.endsWith('.part'),
        ),
        isEmpty,
      );
    },
  );

  test('preserves format hints for every MVP import extension', () async {
    final candidates = <FakeImportCandidate>[
      FakeImportCandidate('voice.MP3', List<int>.filled(4, 1)),
      FakeImportCandidate('voice.m4a', List<int>.filled(5, 2)),
      FakeImportCandidate('voice.aac', List<int>.filled(6, 3)),
      FakeImportCandidate('voice.wav', List<int>.filled(7, 4)),
      FakeImportCandidate('voice.flac', List<int>.filled(8, 5)),
    ];
    final result = await MediaImportService(
      picker: FakeLocalFilePicker(candidates),
      mediaStore: ManagedMediaStore(root: mediaDirectory),
      projectStore: projectStore,
    ).importIntoProject(projectId: projectId);

    expect(
      result.items,
      everyElement(
        predicate<ImportItemResult>((item) {
          return item.succeeded;
        }),
      ),
    );
    expect(result.items.map((item) => item.asset!.mimeType), <String>[
      'audio/mpeg',
      'audio/mp4',
      'audio/aac',
      'audio/wav',
      'audio/flac',
    ]);
    expect(result.items.map((item) => item.asset!.extension), <String>[
      'mp3',
      'm4a',
      'aac',
      'wav',
      'flac',
    ]);
  });

  test('empty or truncated streams never create a playable asset', () async {
    final result = await MediaImportService(
      picker: FakeLocalFilePicker(<ImportCandidate>[
        FakeImportCandidate('empty.wav', const <int>[]),
        FakeImportCandidate('truncated.flac', const <int>[], declaredLength: 8),
      ]),
      mediaStore: ManagedMediaStore(root: mediaDirectory),
      projectStore: projectStore,
    ).importIntoProject(projectId: projectId);

    expect(
      result.items.map((item) => item.failure),
      everyElement(isA<FileImportFailed>()),
    );
    expect(
      result.items.map((item) => item.failure!.diagnosticMetadata['reason']),
      everyElement('empty_file'),
    );
    expect((await projectStore.openProject(projectId)).tracks, isEmpty);
    expect(await mediaDirectory.list().toList(), isEmpty);
  });

  test('duplicate source imports create distinct managed assets', () async {
    final firstCandidate = FakeImportCandidate(
      'same.m4a',
      List<int>.filled(8, 3),
    );
    final secondCandidate = FakeImportCandidate(
      'same.m4a',
      List<int>.filled(8, 3),
    );
    final matches = <DuplicateImportMatch>[];
    final service = MediaImportService(
      picker: FakeLocalFilePicker(<ImportCandidate>[
        firstCandidate,
        secondCandidate,
      ]),
      mediaStore: ManagedMediaStore(root: mediaDirectory),
      projectStore: projectStore,
      duplicatePolicy: CallbackDuplicateImportPolicy((match) {
        matches.add(match);
        return true;
      }),
    );

    final result = await service.importIntoProject(projectId: projectId);

    expect(result.items.where((item) => item.succeeded), hasLength(2));
    expect(result.items[0].asset!.id, isNot(result.items[1].asset!.id));
    expect(result.items[0].track!.id, isNot(result.items[1].track!.id));
    expect(matches, hasLength(1));
    expect(
      matches.single.matchedFields,
      containsAll(<DuplicateMatchField>[
        DuplicateMatchField.originalName,
        DuplicateMatchField.extension,
        DuplicateMatchField.byteSize,
      ]),
    );
    expect(matches.single.fingerprintVerified, isFalse);
    expect(firstCandidate.openReadCalls, 1);
    expect(secondCandidate.openReadCalls, 1);
  });

  test(
    'unsupported and inaccessible candidates do not block later imports',
    () async {
      final service = MediaImportService(
        picker: FakeLocalFilePicker(<ImportCandidate>[
          FakeImportCandidate('notes.txt', <int>[1]),
          FailingImportCandidate('private.wav'),
          FakeImportCandidate('ok.wav', <int>[2, 3, 4]),
        ]),
        mediaStore: ManagedMediaStore(root: mediaDirectory),
        projectStore: projectStore,
      );

      final result = await service.importIntoProject(projectId: projectId);

      expect(result.items[0].failure, isA<UnsupportedAudioFormat>());
      expect(result.items[1].failure, isA<PermissionDenied>());
      expect(result.items[2].succeeded, isTrue);
      expect((await projectStore.openProject(projectId)).tracks, hasLength(1));
    },
  );

  test('maps raw permission and storage failures structurally', () async {
    final result = await MediaImportService(
      picker: FakeLocalFilePicker(<ImportCandidate>[
        RawFailingImportCandidate(
          'protected.mp3',
          FileSystemException(
            'Permission denied',
            '/protected.mp3',
            OSError('Permission denied', 13),
          ),
        ),
        RawFailingImportCandidate(
          'full.wav',
          FileSystemException(
            'No space left on device',
            '/full.wav',
            OSError('No space left on device', 28),
          ),
        ),
        FakeImportCandidate('available.flac', const <int>[1, 2]),
      ]),
      mediaStore: ManagedMediaStore(root: mediaDirectory),
      projectStore: projectStore,
    ).importIntoProject(projectId: projectId);

    expect(result.items[0].failure, isA<PermissionDenied>());
    expect(result.items[1].failure, isA<StorageUnavailable>());
    expect(result.items[2].succeeded, isTrue);
  });

  test(
    'cancelling a bounded copy leaves no playable record or temporary file',
    () async {
      final token = ImportCancellationToken();
      final service = MediaImportService(
        picker: FakeLocalFilePicker(<ImportCandidate>[
          FakeImportCandidate('long.wav', List<int>.filled(20, 4)),
        ]),
        mediaStore: ManagedMediaStore(root: mediaDirectory, chunkSize: 4),
        projectStore: projectStore,
      );

      final result = await service.importIntoProject(
        projectId: projectId,
        cancellationToken: token,
        onProgress: (progress) {
          if (progress.completedBytes >= 4) {
            token.cancel();
          }
        },
      );

      expect(result.cancelled, isTrue);
      expect(result.items.single.cancelled, isTrue);
      expect((await projectStore.openProject(projectId)).tracks, isEmpty);
      expect(await mediaDirectory.list().toList(), isEmpty);
    },
  );

  test('database failure compensates the finalized managed file', () async {
    final service = MediaImportService(
      picker: FakeLocalFilePicker(<ImportCandidate>[
        FakeImportCandidate('orphan.mp3', <int>[1, 2, 3]),
      ]),
      mediaStore: ManagedMediaStore(root: mediaDirectory),
      projectStore: projectStore,
    );

    final result = await service.importIntoProject(
      projectId: ProjectId.parse('missing-project'),
    );

    expect(result.items.single.failure, isA<DatabaseFailure>());
    expect(await mediaDirectory.list().toList(), isEmpty);
  });

  test('startup cleanup removes only incomplete import artifacts', () async {
    final validFile = File(p.join(mediaDirectory.path, 'valid.mp3'));
    final temporaryFile = File(p.join(mediaDirectory.path, 'asset.mp3.part'));
    final orphanFile = File(p.join(mediaDirectory.path, 'asset2.mp3'));
    final orphanMarker = File('${orphanFile.path}.orphan');
    await validFile.writeAsBytes(<int>[1]);
    await temporaryFile.writeAsBytes(<int>[2]);
    await orphanFile.writeAsBytes(<int>[3]);
    await orphanMarker.writeAsString(orphanFile.path);

    final report = await ManagedMediaStore(
      root: mediaDirectory,
    ).cleanupIncompleteImports();

    expect(report.removedTemporaryFiles, 1);
    expect(report.removedOrphanFiles, 1);
    expect(await validFile.exists(), isTrue);
    expect(await temporaryFile.exists(), isFalse);
    expect(await orphanFile.exists(), isFalse);
    expect(await orphanMarker.exists(), isFalse);
  });
}

final class FakeLocalFilePicker implements LocalFilePicker {
  FakeLocalFilePicker(this.candidates);

  final List<ImportCandidate> candidates;

  @override
  Future<ImportSelection> pickAudioFiles() async =>
      ImportSelection.selected(candidates);
}

final class FakeImportCandidate implements ImportCandidate {
  FakeImportCandidate(
    this.name,
    this.bytes, {
    this.mimeType,
    int? declaredLength,
  }) : declaredLength = declaredLength ?? bytes.length;

  @override
  final String name;

  final List<int> bytes;
  final int declaredLength;
  int openReadCalls = 0;

  @override
  final String? mimeType;

  @override
  Future<int> length() async => declaredLength;

  @override
  Future<DateTime?> lastModified() async => DateTime.utc(2026, 1, 1);

  @override
  Stream<List<int>> openRead() {
    openReadCalls++;
    return Stream<List<int>>.value(bytes);
  }
}

final class RawFailingImportCandidate implements ImportCandidate {
  RawFailingImportCandidate(this.name, this.failure);

  @override
  final String name;

  final Object failure;

  @override
  String? get mimeType => null;

  @override
  Future<int> length() => Future<int>.error(failure);

  @override
  Future<DateTime?> lastModified() async => null;

  @override
  Stream<List<int>> openRead() => Stream<List<int>>.error(failure);
}

final class FailingImportCandidate implements ImportCandidate {
  FailingImportCandidate(this.name);

  @override
  final String name;

  @override
  String? get mimeType => null;

  @override
  Future<int> length() => Future<int>.error(
    PermissionDenied(
      diagnosticMetadata: const <String, String>{
        'operation': 'read_candidate_length',
      },
    ),
  );

  @override
  Future<DateTime?> lastModified() async => null;

  @override
  Stream<List<int>> openRead() => const Stream<List<int>>.empty();
}
