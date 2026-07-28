export 'default_database_stub.dart'
    if (dart.library.io) 'default_database_native.dart'
    if (dart.library.js_interop) 'default_database_web.dart';
