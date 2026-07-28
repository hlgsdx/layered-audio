import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:layered_audio/core/errors/application_failure.dart';
import 'package:layered_audio/core/ids/validated_ids.dart';
import 'package:layered_audio/features/media_library/domain/media_models.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;
import 'package:layered_audio/features/media_library/infrastructure/persistence/checkpoint_coordinator.dart';
import 'package:layered_audio/features/mix_session/domain/value_objects.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';

void main() {
  // 这些测试使用内存 SQLite 验证关系、事务和多项目行为，不需要真实音频设备。
  late db.AppDatabase database;
  late ProjectStore store;

  setUp(() {
    database = db.AppDatabase(NativeDatabase.memory());
    store = ProjectStore(database);
  });

  tearDown(() async {
    await database.close();
  });

  test('first launch creates an empty default project', () async {
    final current = await store.ensureCurrentProject();

    expect(current.project.title, 'Layered Audio');
    expect(current.tracks, isEmpty);
    expect(current.project.trackIds, isEmpty);
  });

  test('shared assets survive track removal and can be reused', () async {
    final first = await store.ensureCurrentProject();
    final asset = await store.insertMediaAsset(_asset('asset-shared'));
    final firstTrack = await store.addTrack(
      projectId: first.project.id,
      mediaAssetId: asset.id,
    );
    final secondProject = await store.createProject(title: 'Second');
    final secondTrack = await store.addTrack(
      projectId: secondProject.id,
      mediaAssetId: asset.id,
    );

    expect(firstTrack.mediaAssetId, secondTrack.mediaAssetId);
    await store.removeTrack(firstTrack.id);

    final reopened = await store.openProject(secondProject.id);
    expect(reopened.tracks.single.id, secondTrack.id);
    expect(reopened.assets, contains(asset.id));
    expect(await store.findUnusedAssets(), isEmpty);

    await store.removeTrack(secondTrack.id);
    expect((await store.findUnusedAssets()).single.id, asset.id);

    // 最后一个轨道移除后，媒体资产记录和托管定位仍然保留，等待显式清理。
    final retainedRows = await database.select(database.mediaAssets).get();
    expect(retainedRows, hasLength(1));
    expect(retainedRows.single.id, asset.id.value);
    expect(retainedRows.single.managedLocator, asset.managedLocator);
  });

  test('rename and reorder are persisted atomically', () async {
    final project = await store.ensureCurrentProject();
    final assetA = await store.insertMediaAsset(_asset('asset-a'));
    final assetB = await store.insertMediaAsset(_asset('asset-b'));
    final trackA = await store.addTrack(
      projectId: project.project.id,
      mediaAssetId: assetA.id,
    );
    final trackB = await store.addTrack(
      projectId: project.project.id,
      mediaAssetId: assetB.id,
    );

    await store.renameProject(project.project.id, 'Renamed');
    await store.reorderTracks(project.project.id, [trackB.id, trackA.id]);
    final reopened = await store.openProject(project.project.id);

    expect(reopened.project.title, 'Renamed');
    expect(reopened.tracks.map((track) => track.id), [trackB.id, trackA.id]);
  });

  test('invalid reorder rolls back and preserves the previous order', () async {
    final project = await store.ensureCurrentProject();
    final assetA = await store.insertMediaAsset(_asset('asset-rollback-a'));
    final assetB = await store.insertMediaAsset(_asset('asset-rollback-b'));
    final trackA = await store.addTrack(
      projectId: project.project.id,
      mediaAssetId: assetA.id,
    );
    final trackB = await store.addTrack(
      projectId: project.project.id,
      mediaAssetId: assetB.id,
    );

    await expectLater(
      store.reorderTracks(project.project.id, [trackA.id]),
      throwsA(isA<DatabaseFailure>()),
    );
    var reopened = await store.openProject(project.project.id);
    expect(reopened.tracks.map((track) => track.id), [trackA.id, trackB.id]);

    await expectLater(
      store.reorderTracks(project.project.id, [trackB.id, trackB.id]),
      throwsA(isA<DatabaseFailure>()),
    );
    reopened = await store.openProject(project.project.id);
    expect(reopened.tracks.map((track) => track.id), [trackA.id, trackB.id]);
  });

  test('missing foreign keys become structured database failures', () async {
    final project = await store.ensureCurrentProject();

    await expectLater(
      store.addTrack(
        projectId: project.project.id,
        mediaAssetId: MediaAssetId.parse('missing-asset'),
      ),
      throwsA(isA<DatabaseFailure>()),
    );
  });

  test(
    'checkpoint round-trips position, controls and completion marker',
    () async {
      final project = await store.ensureCurrentProject();
      final asset = await store.insertMediaAsset(_asset('asset-checkpoint'));
      final track = await store.addTrack(
        projectId: project.project.id,
        mediaAssetId: asset.id,
      );

      await store.persistCheckpoint(
        project.project.id,
        <ProjectTrackId, TrackCheckpoint>{
          track.id: TrackCheckpoint(
            position: Duration(seconds: 9),
            volume: Volume(0.4),
            muted: true,
            completed: true,
          ),
        },
      );
      final reopened = await store.openProject(project.project.id);

      expect(reopened.tracks.single.savedPosition, const Duration(seconds: 9));
      expect(reopened.tracks.single.volume, Volume(0.4));
      expect(reopened.tracks.single.muted, isTrue);
      expect(reopened.tracks.single.completed, isTrue);
    },
  );
}

MediaAsset _asset(String id) {
  final now = DateTime.utc(2026, 1, 1);
  return MediaAsset(
    id: MediaAssetId.parse(id),
    managedLocator: '/managed/$id.mp3',
    originalName: '$id.mp3',
    extension: 'mp3',
    byteSize: 32,
    importedAt: now,
  );
}
