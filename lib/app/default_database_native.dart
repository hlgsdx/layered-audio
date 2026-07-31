import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/app_database.dart'
    as db;

/// 原生平台把数据库放入应用支持目录，连接按首次访问惰性打开。
db.AppDatabase createDefaultDatabase() {
  return db.AppDatabase(
    LazyDatabase(() async {
      // 数据库文件与托管媒体共用应用支持目录，但由 Drift 自己管理连接生命周期。
      final directory = await getApplicationSupportDirectory();
      final file = File(p.join(directory.path, 'layered_audio.sqlite'));
      return NativeDatabase.createInBackground(file);
    }),
  );
}
