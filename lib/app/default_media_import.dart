// 按编译目标选择本地或 Web 会话导入实现，隔离平台专属依赖。
export 'default_media_import_stub.dart'
    if (dart.library.io) 'default_media_import_native.dart'
    if (dart.library.js_interop) 'default_media_import_web.dart';
