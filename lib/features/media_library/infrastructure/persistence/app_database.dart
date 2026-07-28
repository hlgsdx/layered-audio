import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// 项目表：只保存项目级持久化字段，不保存播放器或 UI 状态。
class Projects extends Table {
  TextColumn get id => text()();

  TextColumn get title => text()();

  RealColumn get masterVolume => real().withDefault(const Constant(1.0))();

  DateTimeColumn get createdAt => dateTime()();

  DateTimeColumn get updatedAt => dateTime()();

  DateTimeColumn get lastOpenedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 媒体资产表：允许多个项目轨道引用同一托管文件。
class MediaAssets extends Table {
  TextColumn get id => text()();

  TextColumn get managedLocator => text()();

  TextColumn get originalName => text()();

  TextColumn get extension => text()();

  TextColumn get mimeType => text().nullable()();

  IntColumn get byteSize => integer()();

  DateTimeColumn get originalModifiedAt => dateTime().nullable()();

  DateTimeColumn get importedAt => dateTime()();

  IntColumn get knownDurationMillis => integer().nullable()();

  TextColumn get cleanupState =>
      text().withDefault(const Constant('available'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 项目轨道表：外键不级联删除媒体资产，顺序和控制字段属于关联本身。
class ProjectTracks extends Table {
  TextColumn get id => text()();

  TextColumn get projectId => text().references(Projects, #id)();

  TextColumn get mediaAssetId => text().references(MediaAssets, #id)();

  TextColumn get title => text()();

  IntColumn get trackOrder => integer()();

  RealColumn get trackVolume => real().withDefault(const Constant(1.0))();

  BoolColumn get muted => boolean().withDefault(const Constant(false))();

  IntColumn get savedPositionMillis =>
      integer().withDefault(const Constant(0))();

  BoolColumn get completed => boolean().withDefault(const Constant(false))();

  DateTimeColumn get createdAt => dateTime()();

  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {projectId, trackOrder},
  ];
}

/// Schema 元数据表：为迁移审计保留应用版本和迁移时间。
class SchemaMetadata extends Table {
  IntColumn get schemaVersion => integer()();

  TextColumn get applicationVersion => text()();

  DateTimeColumn get migratedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {schemaVersion};
}

/// Drift v1 数据库入口，后续 repository 只通过 typed queries 访问它。
@DriftDatabase(tables: [Projects, MediaAssets, ProjectTracks, SchemaMetadata])
class AppDatabase extends _$AppDatabase {
  /// 使用 Drift executor 创建数据库实例；测试可注入内存 executor。
  AppDatabase(super.e);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator migrator) async {
      await migrator.createAll();
      await into(schemaMetadata).insert(
        SchemaMetadataCompanion.insert(
          schemaVersion: const Value(1),
          applicationVersion: '0.1.0',
          migratedAt: DateTime.now().toUtc(),
        ),
      );
    },
  );
}
