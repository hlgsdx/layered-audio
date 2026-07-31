import 'package:drift/drift.dart';

part 'app_database.g.dart';

/// 项目表：只保存项目级持久化字段，不保存播放器或界面状态。
class Projects extends Table {
  /// 与 [ProjectId] 对应的稳定项目身份。
  TextColumn get id => text()();

  /// 项目展示标题。
  TextColumn get title => text()();

  /// 归一化到 0 到 1 的项目主音量。
  RealColumn get masterVolume => real().withDefault(const Constant(1.0))();

  /// 项目创建时间。
  DateTimeColumn get createdAt => dateTime()();

  /// 项目元数据最后修改时间。
  DateTimeColumn get updatedAt => dateTime()();

  /// 用于恢复最近打开项目的时间戳。
  DateTimeColumn get lastOpenedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 媒体资产表：允许多个项目轨道引用同一托管文件。
class MediaAssets extends Table {
  /// 与 [MediaAssetId] 对应的媒体资产身份。
  TextColumn get id => text()();

  /// 应用托管文件 locator；数据库只保存引用，不保存文件内容。
  TextColumn get managedLocator => text()();

  /// 导入时保留的原始文件名。
  TextColumn get originalName => text()();

  /// 托管文件扩展名。
  TextColumn get extension => text()();

  /// 可选 MIME 类型提示。
  TextColumn get mimeType => text().nullable()();

  /// 复制完成后记录的文件字节数。
  IntColumn get byteSize => integer()();

  /// 来源文件修改时间，可为空。
  DateTimeColumn get originalModifiedAt => dateTime().nullable()();

  /// 资产导入时间。
  DateTimeColumn get importedAt => dateTime()();

  /// 后端已知时长的毫秒缓存。
  IntColumn get knownDurationMillis => integer().nullable()();

  /// 孤儿清理状态，避免删除文件和删除数据库行之间丢失恢复信息。
  TextColumn get cleanupState =>
      text().withDefault(const Constant('available'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// 项目轨道表：外键不级联删除媒体资产，顺序和控制字段属于关联本身。
class ProjectTracks extends Table {
  /// 与 [ProjectTrackId] 对应的轨道身份。
  TextColumn get id => text()();

  /// 所属项目外键。
  TextColumn get projectId => text().references(Projects, #id)();

  /// 被引用媒体资产外键。
  TextColumn get mediaAssetId => text().references(MediaAssets, #id)();

  /// 轨道展示标题。
  TextColumn get title => text()();

  /// 项目内连续的排序值。
  IntColumn get trackOrder => integer()();

  /// 不受静音覆盖的轨道保存音量。
  RealColumn get trackVolume => real().withDefault(const Constant(1.0))();

  /// 轨道静音标记。
  BoolColumn get muted => boolean().withDefault(const Constant(false))();

  /// 最近一次检查点播放位置的毫秒值。
  IntColumn get savedPositionMillis =>
      integer().withDefault(const Constant(0))();

  /// 是否已经自然播放到媒体末尾。
  BoolColumn get completed => boolean().withDefault(const Constant(false))();

  /// 轨道创建时间。
  DateTimeColumn get createdAt => dateTime()();

  /// 轨道字段最后修改时间。
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {projectId, trackOrder},
  ];
}

/// 数据库模式元数据表：为迁移审计保留应用版本和迁移时间。
class SchemaMetadata extends Table {
  /// 已应用的数据库结构版本。
  IntColumn get schemaVersion => integer()();

  /// 写入该版本时的应用版本字符串。
  TextColumn get applicationVersion => text()();

  /// 迁移完成时间。
  DateTimeColumn get migratedAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {schemaVersion};
}

/// Drift v1 数据库入口，后续持久化服务只通过类型化查询访问它。
@DriftDatabase(tables: [Projects, MediaAssets, ProjectTracks, SchemaMetadata])
class AppDatabase extends _$AppDatabase {
  /// 使用 Drift executor 创建数据库实例；测试可注入内存 executor。
  AppDatabase(super.e);

  /// 当前生成文件对应的 Drift schema 版本。
  @override
  int get schemaVersion => 1;

  /// 首次创建时建立所有表，并写入迁移审计记录。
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
