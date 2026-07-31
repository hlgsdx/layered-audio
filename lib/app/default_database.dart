// 按编译目标选择数据库实现；调用方只依赖统一的创建函数。
export 'default_database_stub.dart'
    if (dart.library.io) 'default_database_native.dart'
    if (dart.library.js_interop) 'default_database_web.dart';
