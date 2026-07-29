import 'package:drift_flutter/drift_flutter.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;

/// Web 只提供实验性当前会话数据库，不把它当作原生托管媒体能力证据。
db.AppDatabase createDefaultDatabase() {
  return db.AppDatabase(
    driftDatabase(
      name: 'layered_audio',
      web: DriftWebOptions(
        sqlite3Wasm: Uri.parse('sqlite3.wasm'),
        driftWorker: Uri.parse('drift_worker.dart.js'),
      ),
    ),
  );
}
