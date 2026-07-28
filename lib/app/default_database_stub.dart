import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;

/// 未覆盖的平台保留编译边界，实际应用启动会在能力层报告不可用。
db.AppDatabase createDefaultDatabase() {
  throw UnsupportedError('Default database is not available on this platform');
}
