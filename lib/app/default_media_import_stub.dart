import 'package:layered_audio/app/media_importer.dart';
import 'package:layered_audio/features/media_library/infrastructure/persistence/project_store.dart';

/// Web 和未覆盖平台不承诺原生托管复制，页面必须提前显示能力限制。
const bool webManagedMediaImportSupported = false;

Future<AppMediaImporter?> createDefaultMediaImporter(ProjectStore store) async {
  return null;
}
