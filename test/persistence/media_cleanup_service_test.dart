import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/application/media_cleanup_service.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/managed_media_store.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';

void main() {
  late Directory mediaDirectory;
  late db.AppDatabase database;
  late ProjectStore projectStore;
  late MediaCleanupService cleanup;
  late ProjectId projectId;

  setUp(() async {
    mediaDirectory = await Directory.systemTemp.createTemp(
      'layered-audio-cleanup-',
    );
    database = db.AppDatabase(NativeDatabase.memory());
    projectStore = ProjectStore(database);
    projectId = (await projectStore.ensureCurrentProject()).project.id;
    cleanup = MediaCleanupService(
      projectStore: projectStore,
      mediaStore: ManagedMediaStore(root: mediaDirectory),
    );
  });

  tearDown(() async {
    await database.close();
    await mediaDirectory.delete(recursive: true);
  });

  test(
    'cleanup requires confirmation and deletes only confirmed unused media',
    () async {
      final file = File(p.join(mediaDirectory.path, 'unused.mp3'));
      await file.writeAsBytes(<int>[1, 2, 3]);
      final asset = await projectStore.insertMediaAsset(
        _asset('cleanup-unused', file.path, 3),
      );

      final candidates = await cleanup.findCandidates();
      expect(candidates.assets.map((item) => item.id), contains(asset.id));
      expect(candidates.totalBytes, 3);

      final notConfirmed = await cleanup.cleanConfirmed(
        assetIds: <MediaAssetId>[asset.id],
        confirmed: false,
      );
      expect(notConfirmed.items, isEmpty);
      expect(await file.exists(), isTrue);

      final confirmed = await cleanup.cleanConfirmed(
        assetIds: <MediaAssetId>[asset.id],
        confirmed: true,
      );
      expect(confirmed.cleanedCount, 1);
      expect(await file.exists(), isFalse);
      expect(await database.select(database.mediaAssets).get(), isEmpty);
    },
  );

  test(
    'candidate query includes references from every stored project',
    () async {
      final file = File(p.join(mediaDirectory.path, 'shared.mp3'));
      await file.writeAsBytes(<int>[1]);
      final asset = await projectStore.insertMediaAsset(
        _asset('cleanup-shared', file.path, 1),
      );
      final otherProject = await projectStore.createProject(title: 'Other');
      await projectStore.addTrack(
        projectId: otherProject.id,
        mediaAssetId: asset.id,
      );

      final candidates = await cleanup.findCandidates();

      expect(
        candidates.assets.map((item) => item.id),
        isNot(contains(asset.id)),
      );
      expect(await file.exists(), isTrue);
    },
  );

  test(
    'cleanup rechecks references before deleting a stale candidate',
    () async {
      final file = File(p.join(mediaDirectory.path, 'race.mp3'));
      await file.writeAsBytes(<int>[1]);
      final asset = await projectStore.insertMediaAsset(
        _asset('cleanup-race', file.path, 1),
      );
      final candidates = await cleanup.findCandidates();
      expect(candidates.assets.map((item) => item.id), contains(asset.id));

      await projectStore.addTrack(projectId: projectId, mediaAssetId: asset.id);
      final result = await cleanup.cleanConfirmed(
        assetIds: <MediaAssetId>[asset.id],
        confirmed: true,
      );

      expect(result.items.single.skipped, isTrue);
      expect(await file.exists(), isTrue);
      expect(await database.select(database.mediaAssets).get(), hasLength(1));
    },
  );
}

MediaAsset _asset(String id, String locator, int byteSize) {
  return MediaAsset(
    id: MediaAssetId.parse(id),
    managedLocator: locator,
    originalName: '$id.mp3',
    extension: 'mp3',
    byteSize: byteSize,
    importedAt: DateTime.utc(2026, 1, 1),
  );
}
